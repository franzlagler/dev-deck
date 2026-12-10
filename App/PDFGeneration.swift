import DevDeckCore
import AppKit
import CoreText
import OSLog
import WebKit

private let logger = Logger(subsystem: "com.example.devdeck", category: "Export")

/// Draws the visual export: each page is rendered with the same scaffold as preview and presentation
/// in an invisible WebView and taken over as a PDF page.
/// The PDF is deliberately not tagged and therefore not accessible (ADR 0008).
@MainActor
final class PDFGeneration: NSObject, WKNavigationDelegate {
    enum Failure: LocalizedError {
        case loading(String)
        case draw

        var errorDescription: String? {
            switch self {
            case .loading(let reason): String(localized: "A slide could not be rendered: \(reason)")
            case .draw: String(localized: "The PDF could not be created.")
            }
        }
    }

    private let webView: WKWebView
    private let mediaSchema = MediaSchema()
    private var waitOnLoading: CheckedContinuation<Void, Error>?

    private static let slidesFrame = CGRect(x: 0, y: 0, width: SlidesScaffold.width, height: SlidesScaffold.height)

    private init(media: [String: Data]) {
        mediaSchema.media = media
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.setURLSchemeHandler(mediaSchema, forURLScheme: MediaSchema.name)
        webView = WKWebView(frame: Self.slidesFrame, configuration: configuration)
        super.init()
        webView.navigationDelegate = self
    }

    static func pdf(`for` deck: Deck, options: VisualExport.Options) async throws -> Data {
        let generation = PDFGeneration(media: deck.mediaForDisplay)
        var slidePages: [(page: VisualExport.Page, pdf: CGPDFPage)] = []
        for page in VisualExport.pages(for: deck, perStep: options.pagePerStep) {
            let html = SlidesScaffold.document(for: deck.slides[page.slide], in: deck, step: page.step)
            let data = try await generation.render(html)
            guard let provider = CGDataProvider(data: data as CFData),
                  let document = CGPDFDocument(provider), let pagePDF = document.page(at: 1)
            else { throw Failure.draw }
            slidePages.append((page, pagePDF))
        }
        logger.notice("PDF: \(slidePages.count) Seiten gerendert, Notizen \(options.withNotes)")
        return try set(slidePages, deck: deck, withNotes: options.withNotes)
    }

    // MARK: Rendering

    private func render(_ html: String) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            waitOnLoading = continuation
            webView.loadHTMLString(html, baseURL: MediaSchema.basis)
        }
        let configuration = WKPDFConfiguration()
        configuration.rect = Self.slidesFrame
        return try await webView.pdf(configuration: configuration)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        waitOnLoading?.resume()
        waitOnLoading = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        waitOnLoading?.resume(throwing: Failure.loading(error.localizedDescription))
        waitOnLoading = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        waitOnLoading?.resume(throwing: Failure.loading(error.localizedDescription))
        waitOnLoading = nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        waitOnLoading?.resume(throwing: Failure.loading("WebKit-Prozess beendet"))
        waitOnLoading = nil
    }

    // MARK: Layout

    private static func set(_ pages: [(page: VisualExport.Page, pdf: CGPDFPage)], deck: Deck, withNotes: Bool) throws -> Data {
        let data = NSMutableData()
        let title = VisualExport.title(of: deck)
        var info: [CFString: Any] = [kCGPDFContextTitle: title, kCGPDFContextCreator: Product.name]
        if !Setting.authorName.isEmpty { info[kCGPDFContextAuthor] = Setting.authorName }
        var frame = withNotes ? CGRect(origin: .zero, size: VisualExport.notesPage) : slidesFrame
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &frame, info as CFDictionary)
        else { throw Failure.draw }

        for (page, pdf) in pages {
            if withNotes {
                drawNotesPages(pdf, slide: deck.slides[page.slide], number: page.slide + 1,
                                     count: deck.slides.count, language: deck.language, in: context, frame: frame)
            } else {
                context.beginPDFPage(nil)
                context.drawPDFPage(pdf)
                context.endPDFPage()
            }
        }
        context.closePDF()
        return data as Data
    }

    /// A4 portrait: slide on top, the speaker notes below; long notes continue on following pages.
    private static func drawNotesPages(_ page: CGPDFPage, slide: Slide, number: Int, count: Int, language: String,
                                             in context: CGContext, frame: CGRect) {
        let margin: CGFloat = 40
        let width = frame.width - 2 * margin
        let slidesHeight = width * CGFloat(SlidesScaffold.height) / CGFloat(SlidesScaffold.width)
        let slidesArea = CGRect(x: margin, y: frame.height - margin - slidesHeight, width: width, height: slidesHeight)

        context.beginPDFPage(nil)
        context.saveGState()
        context.translateBy(x: slidesArea.minX, y: slidesArea.minY)
        context.scaleBy(x: width / CGFloat(SlidesScaffold.width), y: slidesHeight / CGFloat(SlidesScaffold.height))
        context.drawPDFPage(page)
        context.restoreGState()
        context.setStrokeColor(NSColor.gray.cgColor)
        context.setLineWidth(0.5)
        context.stroke(slidesArea)

        // The notes page belongs to the deck: texts in its language (ADR 0013).
        let texts = DeckTexts(language: language)
        let text = notesText(slide.notes, heading: texts.slideOf(number, count), empty: texts.noNotes)
        let setter = CTFramesetterCreateWithAttributedString(text)
        var start = 0
        var area = CGRect(x: margin, y: margin, width: width, height: slidesArea.minY - 24 - margin)
        while true {
            let path = CGPath(rect: area, transform: nil)
            let frameText = CTFramesetterCreateFrame(setter, CFRange(location: start, length: 0), path, nil)
            CTFrameDraw(frameText, context)
            let visible = CTFrameGetVisibleStringRange(frameText)
            start += visible.length
            context.endPDFPage()
            guard visible.length > 0, start < text.length else { break }
            context.beginPDFPage(nil)
            area = CGRect(x: margin, y: margin, width: width, height: frame.height - 2 * margin)
        }
    }

    private static func notesText(_ notes: String, heading: String, empty: String) -> NSAttributedString {
        let paragraph = NSMutableParagraphStyle()
        paragraph.paragraphSpacing = 8
        let result = NSMutableAttributedString(
            string: heading + "\n",
            attributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: NSColor.darkGray, .paragraphStyle: paragraph])
        let html = NotesHTML.html(notes)
        let content = html.isEmpty ? "<p>\(empty)</p>" : html
        let withFont = #"<div style="font-family: -apple-system, Helvetica; font-size: 12pt; color: #000">\#(content)</div>"#
        if let notesText = NSAttributedString(html: Data(withFont.utf8),
                                                options: [.documentType: NSAttributedString.DocumentType.html,
                                                          .characterEncoding: String.Encoding.utf8.rawValue],
                                                documentAttributes: nil) {
            result.append(notesText)
        } else {
            result.append(NSAttributedString(string: notes, attributes: [.font: NSFont.systemFont(ofSize: 12)]))
        }
        return result
    }
}
