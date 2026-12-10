import DevDeckCore
import OSLog
import SwiftUI
import UniformTypeIdentifiers
import WebKit

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Vorschau")

/// Renders the document scaffold of a slide. JavaScript is not needed yet and is therefore off.
/// WebKit loads relative references such as `medien/logo.png` directly from the deck through its own URL scheme.
struct SlideVorschau: NSViewRepresentable {
    let html: String
    let medien: [String: Data]
    /// Audience view only: starts or pauses videos (key V while presenting).
    var videoBefehl: VideoBefehl? = nil
    /// Step of the code highlighting. It changes in the loaded page without reloading it: Reloading for every step
    /// redraws the page each time and makes it flicker. The HTML for this comes without highlighting (`schritt: nil`).
    var hervorhebung: CodeSchritte.Schritt? = nil

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> VorschauBehaelter {
        let behaelter = VorschauBehaelter()
        context.coordinator.behaelter = behaelter
        behaelter.sichtbare = { [weak koordinator = context.coordinator] in koordinator?.aktuell }
        return behaelter
    }

    func updateNSView(_ behaelter: VorschauBehaelter, context: Context) {
        let koordinator = context.coordinator
        koordinator.medienSchema.medien = medien
        if let videoBefehl, videoBefehl.nummer != koordinator.letzterVideoBefehl {
            koordinator.letzterVideoBefehl = videoBefehl.nummer
            // The app injects the script; the slide's own script stays off.
            let befehl = videoBefehl.abspielen ? "v.play()" : "v.pause()"
            koordinator.aktuell?.callAsyncJavaScript("document.querySelectorAll('video').forEach(v => \(befehl));",
                                                     arguments: [:], in: nil, in: .defaultClient)
        }
        // Only reload when the HTML or the set of media has actually changed.
        let schluessel = html + "\u{0}" + medien.keys.sorted().joined(separator: "|")
        koordinator.hervorhebung = hervorhebung
        guard koordinator.zuletztGeladen != schluessel else {
            // Only the step has changed: switch it in the visible page.
            if let aktuell = koordinator.aktuell, koordinator.ladend == nil, koordinator.angewendet != hervorhebung {
                koordinator.wende(hervorhebung, auf: aktuell)
            }
            return
        }
        koordinator.zuletztGeladen = schluessel
        koordinator.html = html
        koordinator.lade(html)
    }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let medienSchema = MedienSchema()
        weak var behaelter: VorschauBehaelter?
        var zuletztGeladen: String?
        var letzterVideoBefehl = 0
        var html: String?
        /// The desired step of the code highlighting and the one set in the visible page.
        var hervorhebung: CodeSchritte.Schritt?
        var angewendet: CodeSchritte.Schritt?
        /// Two WebViews in alternation: The visible one shows the slide, the other loads the next one in the background. Only when the
        /// new one is finished do they swap – otherwise the old content flashes briefly when the slide changes. Both persist
        /// so that a change does not have to rebuild anything.
        var aktuell: FolienWebView?
        private var hinten: FolienWebView?
        private(set) var ladend: FolienWebView?
        /// Prevents a crash loop if the WebKit process permanently fails to start.
        private var neuladeVersuche = 0

        private func neueWebView() -> FolienWebView {
            let konfiguration = WKWebViewConfiguration()
            konfiguration.defaultWebpagePreferences.allowsContentJavaScript = false
            // The app starts videos itself (key V); without sound everything is allowed anyway (rule "Videos").
            konfiguration.mediaTypesRequiringUserActionForPlayback = []
            konfiguration.setURLSchemeHandler(medienSchema, forURLScheme: MedienSchema.name)
            let webView = FolienWebView(frame: .zero, configuration: konfiguration)
            webView.navigationDelegate = self
            webView.setAccessibilityLabel("Vorschau der Slide")
            return webView
        }

        /// Sets the highlighting of the code lines in the page: first undo all, then the lines of the step.
        func wende(_ schritt: CodeSchritte.Schritt?, auf webView: FolienWebView, danach: (() -> Void)? = nil) {
            if webView === aktuell { angewendet = schritt }
            webView.callAsyncJavaScript(Self.hervorhebungSkript,
                                        arguments: ["block": schritt?.block ?? -1, "zeilen": schritt?.zeilen ?? []],
                                        in: nil, in: .defaultClient) { _ in danach?() }
        }

        private static let hervorhebungSkript = """
        document.querySelectorAll('.line.highlighted').forEach(e => e.classList.remove('highlighted'));
        const code = block >= 0 ? document.querySelectorAll('code')[block] : null;
        if (code) { const z = code.querySelectorAll('.line'); zeilen.forEach(n => { if (z[n - 1]) z[n - 1].classList.add('highlighted'); }); }
        """

        func lade(_ html: String) {
            guard let behaelter else { return }
            if aktuell == nil {
                // First page: visible right away.
                let webView = neueWebView()
                aktuell = webView
                behaelter.zeige(webView, ueber: nil)
                angewendet = nil
                webView.loadHTMLString(html, baseURL: MedienSchema.basis)
                return
            }
            let webView = hinten ?? neueWebView()
            hinten = webView
            ladend = webView
            // Almost transparent instead of hidden: A hidden WebView does not draw.
            webView.alphaValue = 0.01
            behaelter.zeige(webView, ueber: aktuell)
            webView.loadHTMLString(html, baseURL: MedienSchema.basis)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            neuladeVersuche = 0
            if webView === aktuell {
                if angewendet != hervorhebung { wende(hervorhebung, auf: aktuell!) }
                behaelter?.inhaltGeaendert()
            }
            guard let neu = webView as? FolienWebView, neu === ladend else { return }
            // The new page gets the step before it becomes visible.
            if let hervorhebung { wende(hervorhebung, auf: neu) }
            // Swap only once WebKit has actually drawn the new page – wait for two frames. A timeout guarantees
            // the swap in case the response never arrives.
            var getauscht = false
            let tausche = { [weak self] in
                guard !getauscht, let self, self.ladend === neu, let alt = self.aktuell else { return }
                getauscht = true
                neu.alphaValue = 1
                alt.removeFromSuperview()
                self.angewendet = self.hervorhebung
                self.aktuell = neu
                self.hinten = alt
                self.ladend = nil
                self.behaelter?.inhaltGeaendert()
            }
            neu.callAsyncJavaScript("await new Promise(r => requestAnimationFrame(() => requestAnimationFrame(r)));",
                                    arguments: [:], in: nil, in: .defaultClient) { _ in DispatchQueue.main.async(execute: tausche) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: tausche)
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            protokoll.error("Vorschau fehlgeschlagen: \(error.localizedDescription)")
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!,
                     withError error: Error) {
            protokoll.error("Vorschau konnte nicht starten: \(error.localizedDescription)")
        }

        /// If the WebKit process crashes, we reload the slide instead of showing an empty surface.
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            guard neuladeVersuche < 2 else {
                protokoll.fault("WebKit-Prozess der Vorschau startet wiederholt nicht – gebe auf")
                return
            }
            neuladeVersuche += 1
            protokoll.error("WebKit-Prozess der Vorschau beendet – lade neu (Versuch \(self.neuladeVersuche))")
            if let html {
                webView.loadHTMLString(html, baseURL: MedienSchema.basis)
            }
        }
    }
}

/// Holds the visible WebView and – briefly during a change – the new one loading on top of it.
///
/// When dragging to resize, WebKit does not apply size and zoom at the same instant; in between, the slide is briefly zoomed wrongly
/// and the text jumps. That is why the container then shows a still image of the page (last captured when everything was calm)
/// and fades the live page back in only once dragging has stopped and WebKit is done.
final class VorschauBehaelter: NSView {
    /// The visible WebView, for the still image.
    var sichtbare: (() -> FolienWebView?)?

    private let standbild = NSImageView()
    /// The still image matches the page's content (it has not changed since the capture).
    private var standbildPasst = false
    private var zieht = false
    private var abschluss: DispatchWorkItem?
    private var aufnahme: DispatchWorkItem?

    override init(frame: NSRect) {
        super.init(frame: frame)
        standbild.imageScaling = .scaleAxesIndependently
        standbild.isHidden = true
        standbild.setAccessibilityElement(false)
        addSubview(standbild)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) wird nicht benutzt") }

    func zeige(_ webView: FolienWebView, ueber alte: FolienWebView?) {
        webView.frame = bounds
        webView.autoresizingMask = [.width, .height]
        addSubview(webView, positioned: .above, relativeTo: alte)
        // The still image is always on top.
        addSubview(standbild, positioned: .above, relativeTo: nil)
    }

    /// The page has changed: The still image is no longer valid; a new one is created as soon as things are calm.
    func inhaltGeaendert() {
        standbildPasst = false
        aufnahme?.cancel()
        let arbeit = DispatchWorkItem { [weak self] in self?.nimmAuf() }
        aufnahme = arbeit
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: arbeit)
    }

    override func setFrameSize(_ neu: NSSize) {
        let alt = frame.size
        super.setFrameSize(neu)
        standbild.frame = bounds
        guard alt.width > 2, neu.width > 2, alt != neu else { return }
        // Only with a matching still image: otherwise the live page stays.
        if standbildPasst, standbild.image != nil {
            standbild.isHidden = false
            zieht = true
        }
        abschluss?.cancel()
        let arbeit = DispatchWorkItem { [weak self] in self?.beendeZiehen() }
        abschluss = arbeit
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: arbeit)
    }

    /// Dragging is over: WebKit gets a moment to draw the page at the new size, then the still image goes away.
    private func beendeZiehen() {
        zieht = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { [weak self] in
            guard let self, !self.zieht else { return }
            self.standbild.isHidden = true
            self.inhaltGeaendert()
        }
    }

    private func nimmAuf() {
        guard !zieht, standbild.isHidden, bounds.width > 2, let web = sichtbare?() else { return }
        web.takeSnapshot(with: WKSnapshotConfiguration()) { [weak self] bild, _ in
            guard let self, let bild, !self.zieht, self.standbild.isHidden else { return }
            self.standbild.image = bild
            self.standbildPasst = true
        }
    }
}

/// Serves the deck's media to WebKit: `devdeck-deck://deck/medien/<name>`.
final class MedienSchema: NSObject, WKURLSchemeHandler {
    static let name = "devdeck-deck"
    static let basis = URL(string: "\(name)://deck/")!

    var medien: [String: Data] = [:]

    func webView(_ webView: WKWebView, start aufgabe: any WKURLSchemeTask) {
        guard let url = aufgabe.request.url else { return }
        let teile = url.path.split(separator: "/").map(String.init)
        // "medien/<name>" from the deck, "theme-bilder/<option>.jpg" from the Theme (ADR 0028, Deck.medienFuerAnzeige).
        guard teile.count == 2, teile[0] == "medien" || teile[0] == "theme-bilder" || teile[0] == Deck.schriftenOrdner,
              let name = teile[1].removingPercentEncoding,
              let daten = teile[0] == "medien" ? medien[name] : medien["\(teile[0])/\(name)"] else {
            protokoll.notice("Medium nicht gefunden: \(url.path)")
            aufgabe.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        // WebKit loads videos in pieces: `Range` requests get a partial response (ADR 0014).
        let gesamt = daten.count
        // Without "no-store", WebKit holds on to the first image under an address: The images of two Themes have the same name
        // (`theme-bilder/title-background.jpg`), and the preview showed the old one after a Theme change.
        // Fonts are the same for all Themes and stay in the cache.
        var kopf = ["Content-Type": ByteBereich.mimeTyp(fuer: name), "Accept-Ranges": "bytes",
                    "Cache-Control": teile[0] == Deck.schriftenOrdner ? "max-age=3600" : "no-store"]
        var bereich = 0..<gesamt
        var status = 200
        if let anfrage = aufgabe.request.value(forHTTPHeaderField: "Range") {
            guard let teil = ByteBereich.lies(anfrage, gesamt: gesamt) else {
                kopf["Content-Range"] = "bytes */\(gesamt)"
                aufgabe.didReceive(HTTPURLResponse(url: url, statusCode: 416, httpVersion: "HTTP/1.1", headerFields: kopf)!)
                aufgabe.didFinish()
                return
            }
            bereich = teil
            status = 206
            kopf["Content-Range"] = ByteBereich.contentRange(teil, gesamt: gesamt)
        }
        kopf["Content-Length"] = String(bereich.count)
        aufgabe.didReceive(HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: kopf)!)
        aufgabe.didReceive(daten.subdata(in: bereich))
        aufgabe.didFinish()
    }

    func webView(_ webView: WKWebView, stop aufgabe: any WKURLSchemeTask) {}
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
final class FolienWebView: WKWebView {
    /// From this zoom on, even the smallest text (24 px) stays above WebKit's minimum size: 9 ÷ 24 = 0.375, plus some headroom.
    static let zoomSchwelle: CGFloat = 0.4

    private var skalierung: CGFloat = 0
    private var skaliertPerCSS = false

    override func layout() {
        super.layout()
        passeZoomAn(an: bounds.size)
    }

    override func setFrameSize(_ neueGroesse: NSSize) {
        // Scale first, then the size: Otherwise the page briefly sits at the new size with the old scale,
        // and the text flickers.
        passeZoomAn(an: neueGroesse)
        super.setFrameSize(neueGroesse)
        passeZoomAn(an: neueGroesse)
    }

    private func passeZoomAn(an groesse: NSSize) {
        guard groesse.width > 1, groesse.height > 1 else { return }
        // At a fractional size, the slide ends a fraction of a pixel before the edge, and the page background (the light
        // Theme color) shows through as a stripe on the right and bottom as soon as the slide has its own color or an image. The page
        // therefore extends three points past the edge and is cut off there; the slide margin is padding, nothing is lost.
        let faktor = FolienGeruest.zoom(fuer: groesse) * (1 + 3 / groesse.width)
        guard abs(skalierung - faktor) > 0.0001 else { return }
        skalierung = faktor
        if faktor >= Self.zoomSchwelle {
            if skaliertPerCSS {
                skaliertPerCSS = false
                setzeSkalierungPerCSS(nil)
            }
            pageZoom = faktor
        } else {
            if pageZoom != 1 { pageZoom = 1 }
            skaliertPerCSS = true
            setzeSkalierungPerCSS(faktor)
        }
    }

    /// Applies the rule via script: immediately for the loaded page, and for every further one right at load (no flash without
    /// scaling). The script also runs when the page's scripts are off (the content has none). `nil` removes the rule.
    private func setzeSkalierungPerCSS(_ faktor: CGFloat?) {
        let regel = faktor.map {
            "html{width:\(FolienGeruest.breite)px!important;height:\(FolienGeruest.hoehe)px!important;transform:scale(\($0))!important;transform-origin:0 0!important}"
        } ?? ""
        let skript = "(function(){var s=document.getElementById('folienzoom');if(!s){s=document.createElement('style');s.id='folienzoom';document.documentElement.appendChild(s);}s.textContent='\(regel)';})();"
        let steuerung = configuration.userContentController
        steuerung.removeAllUserScripts()
        if faktor != nil {
            steuerung.addUserScript(WKUserScript(source: skript, injectionTime: .atDocumentStart, forMainFrameOnly: true, in: .defaultClient))
        }
        callAsyncJavaScript(skript, arguments: [:], in: nil, in: .defaultClient, completionHandler: nil)
    }
}

/// Command for the videos of the audience view; each new number is executed once.
struct VideoBefehl: Equatable {
    var nummer = 0
    var abspielen = false
}
