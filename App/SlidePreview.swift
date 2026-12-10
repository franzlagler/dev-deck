import DevDeckCore
import OSLog
import SwiftUI
import UniformTypeIdentifiers
import WebKit

private let logger = Logger(subsystem: "com.example.devdeck", category: "Preview")

/// Renders the document scaffold of a slide. JavaScript is not needed yet and is therefore off.
/// WebKit loads relative references such as `media/logo.png` directly from the deck through its own URL scheme.
struct SlidePreview: NSViewRepresentable {
    let html: String
    let media: [String: Data]
    /// Audience view only: starts or pauses videos (key V while presenting).
    var videoCommand: VideoCommand? = nil
    /// Step of the code highlighting. It changes in the loaded page without reloading it: Reloading for every step
    /// redraws the page each time and makes it flicker. The HTML for this comes without highlighting (`step: nil`).
    var highlighting: CodeSteps.Step? = nil

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> PreviewContainer {
        let container = PreviewContainer()
        context.coordinator.container = container
        container.visible = { [weak coordinator = context.coordinator] in coordinator?.current }
        return container
    }

    func updateNSView(_ container: PreviewContainer, context: Context) {
        let coordinator = context.coordinator
        coordinator.mediaSchema.media = media
        if let videoCommand, videoCommand.number != coordinator.lastVideoCommand {
            coordinator.lastVideoCommand = videoCommand.number
            // The app injects the script; the slide's own script stays off.
            let command = videoCommand.play ? "v.play()" : "v.pause()"
            coordinator.current?.callAsyncJavaScript("document.querySelectorAll('video').forEach(v => \(command));",
                                                     arguments: [:], in: nil, in: .defaultClient)
        }
        // Only reload when the HTML or the set of media has actually changed.
        let key = html + "\u{0}" + media.keys.sorted().joined(separator: "|")
        coordinator.highlighting = highlighting
        guard coordinator.lastLoaded != key else {
            // Only the step has changed: switch it in the visible page.
            if let current = coordinator.current, coordinator.loading == nil, coordinator.applied != highlighting {
                coordinator.turn(highlighting, on: current)
            }
            return
        }
        coordinator.lastLoaded = key
        coordinator.html = html
        coordinator.load(html)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let mediaSchema = MediaSchema()
        weak var container: PreviewContainer?
        var lastLoaded: String?
        var lastVideoCommand = 0
        var html: String?
        /// The desired step of the code highlighting and the one set in the visible page.
        var highlighting: CodeSteps.Step?
        var applied: CodeSteps.Step?
        /// Two WebViews in alternation: The visible one shows the slide, the other loads the next one in the background. Only when the
        /// new one is finished do they swap – otherwise the old content flashes briefly when the slide changes. Both persist
        /// so that a change does not have to rebuild anything.
        var current: SlidesWebView?
        private var back: SlidesWebView?
        private(set) var loading: SlidesWebView?
        /// Prevents a crash loop if the WebKit process permanently fails to start.
        private var reloadAttempts = 0

        private func newWebView() -> SlidesWebView {
            let configuration = WKWebViewConfiguration()
            configuration.defaultWebpagePreferences.allowsContentJavaScript = false
            // The app starts videos itself (key V); without sound everything is allowed anyway (rule "Videos").
            configuration.mediaTypesRequiringUserActionForPlayback = []
            configuration.setURLSchemeHandler(mediaSchema, forURLScheme: MediaSchema.name)
            let webView = SlidesWebView(frame: .zero, configuration: configuration)
            webView.navigationDelegate = self
            webView.setAccessibilityLabel(String(localized: "Preview of the slide"))
            return webView
        }

        /// Sets the highlighting of the code lines in the page: first undo all, then the lines of the step.
        func turn(_ step: CodeSteps.Step?, on webView: SlidesWebView, after: (() -> Void)? = nil) {
            if webView === current { applied = step }
            webView.callAsyncJavaScript(Self.highlightingScript,
                                        arguments: ["block": step?.block ?? -1, "lines": step?.lines ?? []],
                                        in: nil, in: .defaultClient) { _ in after?() }
        }

        private static let highlightingScript = """
        document.querySelectorAll('.line.highlighted').forEach(e => e.classList.remove('highlighted'));
        const code = block >= 0 ? document.querySelectorAll('code')[block] : null;
        if (code) { const z = code.querySelectorAll('.line'); zeilen.forEach(n => { if (z[n - 1]) z[n - 1].classList.add('highlighted'); }); }
        """

        func load(_ html: String) {
            guard let container else { return }
            if current == nil {
                // First page: visible right away.
                let webView = newWebView()
                current = webView
                container.show(webView, over: nil)
                applied = nil
                webView.loadHTMLString(html, baseURL: MediaSchema.basis)
                return
            }
            let webView = back ?? newWebView()
            back = webView
            loading = webView
            // Almost transparent instead of hidden: A hidden WebView does not draw.
            webView.alphaValue = 0.01
            container.show(webView, over: current)
            webView.loadHTMLString(html, baseURL: MediaSchema.basis)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            reloadAttempts = 0
            if webView === current {
                if applied != highlighting { turn(highlighting, on: current!) }
                container?.contentChanged()
            }
            guard let new = webView as? SlidesWebView, new === loading else { return }
            // The new page gets the step before it becomes visible.
            if let highlighting { turn(highlighting, on: new) }
            // Swap only once WebKit has actually drawn the new page – wait for two frames. A timeout guarantees
            // the swap in case the response never arrives.
            var swapped = false
            let swap = { [weak self] in
                guard !swapped, let self, self.loading === new, let alt = self.current else { return }
                swapped = true
                new.alphaValue = 1
                alt.removeFromSuperview()
                self.applied = self.highlighting
                self.current = new
                self.back = alt
                self.loading = nil
                self.container?.contentChanged()
            }
            new.callAsyncJavaScript("await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));",
                                    arguments: [:], in: nil, in: .defaultClient) { _ in DispatchQueue.main.async(execute: swap) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: swap)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            logger.error("Vorschau fehlgeschlagen: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            logger.error("Preview could not start: \(error.localizedDescription)")
        }

        /// If the WebKit process crashes, we reload the slide instead of showing an empty surface.
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard reloadAttempts < 2 else {
                logger.fault("WebKit process of the preview repeatedly fails to start – giving up")
                return
            }
            reloadAttempts += 1
            logger.error("WebKit process of the preview terminated – reloading (attempt \(self.reloadAttempts))")
            if let html {
                webView.loadHTMLString(html, baseURL: MediaSchema.basis)
            }
        }
    }
}

/// Holds the visible WebView and – briefly during a change – the new one loading on top of it.
///
/// When dragging to resize, WebKit does not apply size and zoom at the same instant; in between, the slide is briefly zoomed wrongly
/// and the text jumps. That is why the container then shows a still image of the page (last captured when everything was calm)
/// and fades the live page back in only once dragging has stopped and WebKit is done.
final class PreviewContainer: NSView {
    /// The visible WebView, for the still image.
    var visible: (() -> SlidesWebView?)?

    private let stillImage = NSImageView()
    /// The still image matches the page's content (it has not changed since the capture).
    private var stillImageFits = false
    private var follows = false
    private var closing: DispatchWorkItem?
    private var recording: DispatchWorkItem?

    override init(frame: NSRect) {
        super.init(frame: frame)
        stillImage.imageScaling = .scaleAxesIndependently
        stillImage.isHidden = true
        stillImage.setAccessibilityElement(false)
        addSubview(stillImage)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func show(_ webView: SlidesWebView, over old: SlidesWebView?) {
        webView.frame = bounds
        webView.autoresizingMask = [.width, .height]
        addSubview(webView, positioned: .above, relativeTo: old)
        // The still image is always on top.
        addSubview(stillImage, positioned: .above, relativeTo: nil)
    }

    /// The page has changed: The still image is no longer valid; a new one is created as soon as things are calm.
    func contentChanged() {
        stillImageFits = false
        recording?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.takeOn() }
        recording = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: work)
    }

    override func setFrameSize(_ new: NSSize) {
        let alt = frame.size
        super.setFrameSize(new)
        stillImage.frame = bounds
        guard alt.width > 2, new.width > 2, alt != new else { return }
        // Only with a matching still image: otherwise the live page stays.
        if stillImageFits, stillImage.image != nil {
            stillImage.isHidden = false
            follows = true
        }
        closing?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.endDrag() }
        closing = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    /// Dragging is over: WebKit gets a moment to draw the page at the new size, then the still image goes away.
    private func endDrag() {
        follows = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, !self.follows else { return }
            self.stillImage.isHidden = true
            self.contentChanged()
        }
    }

    private func takeOn() {
        guard !follows, stillImage.isHidden, bounds.width > 2, let web = visible?() else { return }
        web.takeSnapshot(with: WKSnapshotConfiguration()) { [weak self] image, _ in
            guard let self, let image, !self.follows, self.stillImage.isHidden else { return }
            self.stillImage.image = image
            self.stillImageFits = true
        }
    }
}

/// Serves the deck's media to WebKit: `devdeck-deck://deck/media/<name>`.
final class MediaSchema: NSObject, WKURLSchemeHandler {
    static let name = "devdeck-deck"
    static let basis = URL(string: "\(name)://deck/")!

    var media: [String: Data] = [:]

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else { return }
        let parts = url.path.split(separator: "/").map(String.init)
        // "media/<name>" from the deck, "theme-images/<option>.jpg" from the Theme (ADR 0028, Deck.mediaForDisplay).
        guard parts.count == 2, parts[0] == "media" || parts[0] == "theme-images" || parts[0] == Deck.fontsFolder,
              let name = parts[1].removingPercentEncoding,
              let data = parts[0] == "media" ? media[name] : media["\(parts[0])/\(name)"] else {
            logger.notice("Medium not found: \(url.path)")
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        // WebKit loads videos in pieces: `Range` requests get a partial response (ADR 0014).
        let total = data.count
        // Without "no-store", WebKit holds on to the first image under an address: The images of two Themes have the same name
        // (`theme-images/title-background.jpg`), and the preview showed the old one after a Theme change.
        // Fonts are the same for all Themes and stay in the cache.
        var header = ["Content-Type": ByteRange.mimeType(for: name), "Accept-Ranges": "bytes",
                    "Cache-Control": parts[0] == Deck.fontsFolder ? "max-age=3600" : "no-store"]
        var range = 0..<total
        var status = 200
        if let request = task.request.value(forHTTPHeaderField: "Range") {
            guard let part = ByteRange.read(request, total: total) else {
                header["Content-Range"] = "bytes */\(total)"
                task.didReceive(HTTPURLResponse(url: url, statusCode: 416, httpVersion: "HTTP/1.1", headerFields: header)!)
                task.didFinish()
                return
            }
            range = part
            status = 206
            header["Content-Range"] = ByteRange.contentRange(part, total: total)
        }
        header["Content-Length"] = String(range.count)
        task.didReceive(HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: header)!)
        task.didReceive(data.subdata(in: range))
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}

/// WebView that fits the slide completely on every size change.
/// `setFrameSize` too: In lists the size changes without `layout()` running again –
/// otherwise the scale of an earlier, larger width would stay and the slide would be cut off.
///
/// Two ways: `pageZoom` draws the text sharply, but WebKit raises any text that shrinks below a minimum size
/// (9 points) to that size – and this cannot be turned off. Small text (code and sublists have
/// at least 24 px, as do subtitles and captions) would grow in a small preview in proportion to the slide. Below that,
/// `transform: scale()` therefore scales the page, which then keeps its 1920 × 1080 points. The blurring during a change
/// comes from the still image of the `VorschauBehaelter`, not from the scaling.
final class SlidesWebView: WKWebView {
    /// From this zoom on, even the smallest text (24 px) stays above WebKit's minimum size: 9 ÷ 24 = 0.375, plus some headroom.
    static let zoomThreshold: CGFloat = 0.4

    private var scaling: CGFloat = 0
    private var scalesPerCSS = false

    override func layout() {
        super.layout()
        adjustZoomAn(an: bounds.size)
    }

    override func setFrameSize(_ newSize: NSSize) {
        // Scale first, then the size: Otherwise the page briefly sits at the new size with the old scale,
        // and the text flickers.
        adjustZoomAn(an: newSize)
        super.setFrameSize(newSize)
        adjustZoomAn(an: newSize)
    }

    private func adjustZoomAn(an size: NSSize) {
        guard size.width > 1, size.height > 1 else { return }
        // At a fractional size, the slide ends a fraction of a pixel before the edge, and the page background (the light
        // Theme color) shows through as a stripe on the right and bottom as soon as the slide has its own color or an image. The page
        // therefore extends three points past the edge and is cut off there; the slide margin is padding, nothing is lost.
        let factor = SlidesScaffold.zoom(for: size) * (1 + 3 / size.width)
        guard abs(scaling - factor) > 0.0001 else { return }
        scaling = factor
        if factor >= Self.zoomThreshold {
            if scalesPerCSS {
                scalesPerCSS = false
                setScalingPerCSS(nil)
            }
            pageZoom = factor
        } else {
            if pageZoom != 1 { pageZoom = 1 }
            scalesPerCSS = true
            setScalingPerCSS(factor)
        }
    }

    /// Applies the rule via script: immediately for the loaded page, and for every further one right at load (no flash without
    /// scaling). The script also runs when the page's scripts are off (the content has none). `nil` removes the rule.
    private func setScalingPerCSS(_ factor: CGFloat?) {
        let rule = factor.map {
            "html{width:\(SlidesScaffold.width)px!important;height:\(SlidesScaffold.height)px!important;transform:scale(\($0))!important;transform-origin:0 0!important}"
        } ?? ""
        let script = "(function(){var s=document.getElementById('folienzoom');if(!s){s=document.createElement('style');s.id='folienzoom';document.documentElement.appendChild(s);}s.textContent='\(rule)';})();"
        let controls = configuration.userContentController
        controls.removeAllUserScripts()
        if factor != nil {
            controls.addUserScript(WKUserScript(source: script, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
        }
        callAsyncJavaScript(script, arguments: [:], in: nil, in: .defaultClient, completionHandler: nil)
    }
}

/// Command for the videos of the audience view; each new number is executed once.
struct VideoCommand: Equatable {
    var number = 0
    var play = false
}
