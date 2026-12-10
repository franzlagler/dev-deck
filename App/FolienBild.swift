import DevDeckCore
import AppKit
import OSLog
import SwiftUI
import WebKit

private let logger = Logger(subsystem: "com.example.devdeck", category: "Vorschau")

/// Small preview of a slide as an image (sidebar, galleries, "Als Nächstes").
///
/// Why not a WKWebView directly: At a very small `pageZoom`, WebKit raises text to a minimum font size –
/// boxes become too wide and the content runs out of the slide. That is why the slide is rendered at half size,
/// where every font is above this limit, and scaled down as an image.
struct SlidesImage: View {
    let html: String
    let media: [String: Data]

    @State private var image: NSImage?

    private var key: String { SlidesImages.key(html: html, media: media) }

    var body: some View {
        let shown = SlidesImages.shared.cached(key) ?? image
        ZStack {
            if let shown {
                // As an overlay on a flexible surface: A scalable image otherwise reports its full size
                // (960 × 540) as its preferred size, and popovers like the Vorlagen gallery grow as soon as the
                // previews are cached.
                Color.clear.overlay { Image(nsImage: shown).resizable().interpolation(.high) }
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .aspectRatio(CGFloat(SlidesScaffold.width) / CGFloat(SlidesScaffold.height), contentMode: .fit)
        .task(id: key) {
            image = await SlidesImages.shared.image(html: html, media: media)
        }
    }
}

/// Renders slides one after another in an invisible WebView and remembers the images.
@MainActor
final class SlidesImages: NSObject, WKNavigationDelegate {
    static let shared = SlidesImages()

    /// Half slide size: Text stays above WebKit's minimum size, the image is sharp enough for previews.
    private static let size = CGSize(width: SlidesScaffold.width / 2, height: SlidesScaffold.height / 2)

    private let cache = NSCache<NSString, NSImage>()
    private let schema = MediaSchema()
    private let webView: WKWebView
    private var loaded: CheckedContinuation<Bool, Never>?
    private var last: Task<NSImage?, Never>?

    private override init() {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.setURLSchemeHandler(schema, forURLScheme: MediaSchema.name)
        webView = WKWebView(frame: CGRect(origin: .zero, size: Self.size), configuration: configuration)
        super.init()
        webView.navigationDelegate = self
        webView.pageZoom = SlidesScaffold.zoom(for: Self.size)
        cache.countLimit = 300
    }

    nonisolated static func key(html: String, media: [String: Data]) -> String {
        html + "\u{0}" + media.keys.sorted().map { "\($0):\(media[$0]?.metric ?? "")" }.joined(separator: "|")
    }

    func cached(_ key: String) -> NSImage? {
        cache.object(forKey: key as NSString)
    }

    /// Image of the slide; requests are processed in order.
    func image(html: String, media: [String: Data]) async -> NSImage? {
        let key = Self.key(html: html, media: media)
        if let done = cached(key) { return done }
        let before = last
        let task = Task { @MainActor () -> NSImage? in
            _ = await before?.value
            if let done = self.cached(key) { return done }
            return await self.render(html: html, media: media, key: key)
        }
        last = task
        return await task.value
    }

    private func render(html: String, media: [String: Data], key: String) async -> NSImage? {
        schema.media = media
        let success = await withCheckedContinuation { continuation in
            loaded = continuation
            webView.loadHTMLString(html, baseURL: MediaSchema.basis)
        }
        guard success else { return nil }
        let configuration = WKSnapshotConfiguration()
        configuration.rect = CGRect(origin: .zero, size: Self.size)
        guard let image = try? await webView.takeSnapshot(configuration: configuration) else {
            logger.error("Folienbild konnte nicht erzeugt werden")
            return nil
        }
        cache.setObject(image, forKey: key as NSString)
        return image
    }

    private func end(_ success: Bool) {
        loaded?.resume(returning: success)
        loaded = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { end(true) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { end(false) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        end(false)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { end(false) }
}
