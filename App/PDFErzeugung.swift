import DevDeckCore
import AppKit
import CoreText
import OSLog
import WebKit

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Export")

/// Zeichnet den visuellen Export: jede Seite wird mit demselben Gerüst wie Vorschau und Präsentation
/// in einer unsichtbaren WebView gerendert und als PDF-Seite übernommen.
/// Das PDF ist bewusst nicht getaggt und damit nicht barrierefrei (ADR 0008).
@MainActor
final class PDFErzeugung: NSObject, WKNavigationDelegate {
    enum Fehler: LocalizedError {
        case laden(String)
        case zeichnen

        var errorDescription: String? {
            switch self {
            case .laden(let grund): "Eine Folie konnte nicht gerendert werden: \(grund)"
            case .zeichnen: "Das PDF konnte nicht erzeugt werden."
            }
        }
    }

    private let webView: WKWebView
    private let medienSchema = MedienSchema()
    private var warteAufLaden: CheckedContinuation<Void, Error>?

    private static let folienRahmen = CGRect(x: 0, y: 0, width: FolienGeruest.breite, height: FolienGeruest.hoehe)

    private init(medien: [String: Data]) {
        medienSchema.medien = medien
        let konfiguration = WKWebViewConfiguration()
        konfiguration.defaultWebpagePreferences.allowsContentJavaScript = false
        konfiguration.setURLSchemeHandler(medienSchema, forURLScheme: MedienSchema.name)
        webView = WKWebView(frame: Self.folienRahmen, configuration: konfiguration)
        super.init()
        webView.navigationDelegate = self
    }

    static func pdf(fuer deck: Deck, optionen: VisuellerExport.Optionen) async throws -> Data {
        let erzeugung = PDFErzeugung(medien: deck.medienFuerAnzeige)
        var folienseiten: [(seite: VisuellerExport.Seite, pdf: CGPDFPage)] = []
        for seite in VisuellerExport.seiten(fuer: deck, proSchritt: optionen.seiteProSchritt) {
            let html = FolienGeruest.dokument(fuer: deck.slides[seite.folie], in: deck, schritt: seite.schritt)
            let daten = try await erzeugung.rendere(html)
            guard let anbieter = CGDataProvider(data: daten as CFData),
                  let dokument = CGPDFDocument(anbieter), let seitePDF = dokument.page(at: 1)
            else { throw Fehler.zeichnen }
            folienseiten.append((seite, seitePDF))
        }
        protokoll.notice("PDF: \(folienseiten.count) Seiten gerendert, Notizen \(optionen.mitNotizen)")
        return try setze(folienseiten, deck: deck, mitNotizen: optionen.mitNotizen)
    }

    // MARK: Rendern

    private func rendere(_ html: String) async throws -> Data {
        try await withCheckedThrowingContinuation { fortsetzung in
            warteAufLaden = fortsetzung
            webView.loadHTMLString(html, baseURL: MedienSchema.basis)
        }
        let konfiguration = WKPDFConfiguration()
        konfiguration.rect = Self.folienRahmen
        return try await webView.pdf(configuration: konfiguration)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        warteAufLaden?.resume()
        warteAufLaden = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        warteAufLaden?.resume(throwing: Fehler.laden(error.localizedDescription))
        warteAufLaden = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        warteAufLaden?.resume(throwing: Fehler.laden(error.localizedDescription))
        warteAufLaden = nil
    }

    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        warteAufLaden?.resume(throwing: Fehler.laden("WebKit-Prozess beendet"))
        warteAufLaden = nil
    }

    // MARK: Setzen

    private static func setze(_ seiten: [(seite: VisuellerExport.Seite, pdf: CGPDFPage)], deck: Deck, mitNotizen: Bool) throws -> Data {
        let daten = NSMutableData()
        let titel = VisuellerExport.titel(von: deck)
        var info: [CFString: Any] = [kCGPDFContextTitle: titel, kCGPDFContextCreator: Produkt.name]
        if !Einstellung.autorName.isEmpty { info[kCGPDFContextAuthor] = Einstellung.autorName }
        var rahmen = mitNotizen ? CGRect(origin: .zero, size: VisuellerExport.notizenseite) : folienRahmen
        guard let verbraucher = CGDataConsumer(data: daten as CFMutableData),
              let kontext = CGContext(consumer: verbraucher, mediaBox: &rahmen, info as CFDictionary)
        else { throw Fehler.zeichnen }

        for (seite, pdf) in seiten {
            if mitNotizen {
                zeichneNotizenseiten(pdf, slide: deck.slides[seite.folie], nummer: seite.folie + 1,
                                     anzahl: deck.slides.count, sprache: deck.sprache, in: kontext, rahmen: rahmen)
            } else {
                kontext.beginPDFPage(nil)
                kontext.drawPDFPage(pdf)
                kontext.endPDFPage()
            }
        }
        kontext.closePDF()
        return daten as Data
    }

    /// A4 hochkant: Folie oben, darunter die Speaker Notes; lange Notizen laufen auf Folgeseiten weiter.
    private static func zeichneNotizenseiten(_ folie: CGPDFPage, slide: Slide, nummer: Int, anzahl: Int, sprache: String,
                                             in kontext: CGContext, rahmen: CGRect) {
        let rand: CGFloat = 40
        let breite = rahmen.width - 2 * rand
        let folienHoehe = breite * CGFloat(FolienGeruest.hoehe) / CGFloat(FolienGeruest.breite)
        let folienFlaeche = CGRect(x: rand, y: rahmen.height - rand - folienHoehe, width: breite, height: folienHoehe)

        kontext.beginPDFPage(nil)
        kontext.saveGState()
        kontext.translateBy(x: folienFlaeche.minX, y: folienFlaeche.minY)
        kontext.scaleBy(x: breite / CGFloat(FolienGeruest.breite), y: folienHoehe / CGFloat(FolienGeruest.hoehe))
        kontext.drawPDFPage(folie)
        kontext.restoreGState()
        kontext.setStrokeColor(NSColor.gray.cgColor)
        kontext.setLineWidth(0.5)
        kontext.stroke(folienFlaeche)

        // Die Notizenseite gehört zum Deck: Texte in seiner Sprache (ADR 0013).
        let texte = Decktexte(sprache: sprache)
        let text = notizenText(slide.notizen, ueberschrift: texte.folieVon(nummer, anzahl), leer: texte.keineNotizen)
        let setzer = CTFramesetterCreateWithAttributedString(text)
        var start = 0
        var flaeche = CGRect(x: rand, y: rand, width: breite, height: folienFlaeche.minY - 24 - rand)
        while true {
            let pfad = CGPath(rect: flaeche, transform: nil)
            let rahmenText = CTFramesetterCreateFrame(setzer, CFRange(location: start, length: 0), pfad, nil)
            CTFrameDraw(rahmenText, kontext)
            let sichtbar = CTFrameGetVisibleStringRange(rahmenText)
            start += sichtbar.length
            kontext.endPDFPage()
            guard sichtbar.length > 0, start < text.length else { break }
            kontext.beginPDFPage(nil)
            flaeche = CGRect(x: rand, y: rand, width: breite, height: rahmen.height - 2 * rand)
        }
    }

    private static func notizenText(_ notizen: String, ueberschrift: String, leer: String) -> NSAttributedString {
        let absatz = NSMutableParagraphStyle()
        absatz.paragraphSpacing = 8
        let ergebnis = NSMutableAttributedString(
            string: ueberschrift + "\n",
            attributes: [.font: NSFont.boldSystemFont(ofSize: 11), .foregroundColor: NSColor.darkGray, .paragraphStyle: absatz])
        let html = NotizenHTML.html(notizen)
        let inhalt = html.isEmpty ? "<p>\(leer)</p>" : html
        let mitSchrift = #"<div style="font-family: -apple-system, Helvetica; font-size: 12pt; color: #000">\#(inhalt)</div>"#
        if let notizenText = NSAttributedString(html: Data(mitSchrift.utf8),
                                                options: [.documentType: NSAttributedString.DocumentType.html,
                                                          .characterEncoding: String.Encoding.utf8.rawValue],
                                                documentAttributes: nil) {
            ergebnis.append(notizenText)
        } else {
            ergebnis.append(NSAttributedString(string: notizen, attributes: [.font: NSFont.systemFont(ofSize: 12)]))
        }
        return ergebnis
    }
}
