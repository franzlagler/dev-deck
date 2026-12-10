import DevDeckCore
import OSLog
import SwiftUI
import UniformTypeIdentifiers
import WebKit

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Vorschau")

/// Rendert das Dokument-Gerüst einer Slide. JavaScript ist noch nicht nötig und daher aus.
/// Relative Verweise wie `medien/logo.png` lädt WebKit über ein eigenes URL-Schema direkt aus dem Deck.
struct SlideVorschau: NSViewRepresentable {
    let html: String
    let medien: [String: Data]
    /// Nur im Publikumsbild: startet oder hält Videos an (Taste V beim Präsentieren).
    var videoBefehl: VideoBefehl? = nil
    /// Schritt der Code-Hervorhebung. Er wechselt in der geladenen Seite, ohne sie neu zu laden: Ein Neuladen pro Schritt
    /// zeichnet die Seite jedes Mal neu und lässt sie flackern. Das HTML dazu kommt ohne Hervorhebung (`schritt: nil`).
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
            // Das Skript schleust die App ein; das Skript der Folie selbst bleibt aus.
            let befehl = videoBefehl.abspielen ? "v.play()" : "v.pause()"
            koordinator.aktuell?.callAsyncJavaScript("document.querySelectorAll('video').forEach(v => \(befehl));",
                                                     arguments: [:], in: nil, in: .defaultClient)
        }
        // Nur neu laden, wenn sich HTML oder Medienbestand tatsächlich geändert haben.
        let schluessel = html + "\u{0}" + medien.keys.sorted().joined(separator: "|")
        koordinator.hervorhebung = hervorhebung
        guard koordinator.zuletztGeladen != schluessel else {
            // Nur der Schritt hat gewechselt: in der sichtbaren Seite umschalten.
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
        /// Der gewünschte und der in der sichtbaren Seite gesetzte Schritt der Code-Hervorhebung.
        var hervorhebung: CodeSchritte.Schritt?
        var angewendet: CodeSchritte.Schritt?
        /// Zwei WebViews im Wechsel: Die sichtbare zeigt die Folie, die andere lädt die nächste im Hintergrund. Erst wenn die
        /// neue fertig ist, tauschen sie – sonst blitzt beim Wechsel der Folie kurz der alte Inhalt auf. Beide bleiben bestehen,
        /// damit ein Wechsel nichts neu aufbauen muss.
        var aktuell: FolienWebView?
        private var hinten: FolienWebView?
        private(set) var ladend: FolienWebView?
        /// Verhindert eine Absturzschleife, falls der WebKit-Prozess dauerhaft nicht startet.
        private var neuladeVersuche = 0

        private func neueWebView() -> FolienWebView {
            let konfiguration = WKWebViewConfiguration()
            konfiguration.defaultWebpagePreferences.allowsContentJavaScript = false
            // Videos startet die App selbst (Taste V); ohne Ton ist ohnehin alles erlaubt (Regel „Videos“).
            konfiguration.mediaTypesRequiringUserActionForPlayback = []
            konfiguration.setURLSchemeHandler(medienSchema, forURLScheme: MedienSchema.name)
            let webView = FolienWebView(frame: .zero, configuration: konfiguration)
            webView.navigationDelegate = self
            webView.setAccessibilityLabel("Vorschau der Slide")
            return webView
        }

        /// Setzt die Hervorhebung der Code-Zeilen in der Seite: erst alle zurücknehmen, dann die Zeilen des Schritts.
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
                // Erste Seite: gleich sichtbar.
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
            // Fast durchsichtig statt versteckt: Eine versteckte WebView zeichnet nicht.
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
            // Die neue Seite bekommt den Schritt, bevor sie sichtbar wird.
            if let hervorhebung { wende(hervorhebung, auf: neu) }
            // Tauschen erst, wenn WebKit die neue Seite wirklich gezeichnet hat – zwei Bilder abwarten. Ein Zeitlimit sichert
            // den Tausch, falls die Antwort ausbleibt.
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

        /// Stürzt der WebKit-Prozess ab, laden wir die Slide neu, statt eine leere Fläche zu zeigen.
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

/// Hält die sichtbare WebView und – kurz beim Wechsel – die neue, die darüber lädt.
///
/// Beim Ziehen an der Größe übernimmt WebKit Größe und Zoom nicht im selben Augenblick; dazwischen steht die Folie kurz falsch
/// gezoomt, und der Text springt. Deshalb zeigt der Behälter dann ein Standbild der Seite (zuletzt aufgenommen, als alles ruhig war)
/// und blendet die lebende Seite erst wieder ein, wenn das Ziehen aufgehört hat und WebKit fertig ist.
final class VorschauBehaelter: NSView {
    /// Die sichtbare WebView, für das Standbild.
    var sichtbare: (() -> FolienWebView?)?

    private let standbild = NSImageView()
    /// Das Standbild passt zum Inhalt der Seite (sie hat sich seit der Aufnahme nicht geändert).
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
        // Das Standbild liegt immer ganz oben.
        addSubview(standbild, positioned: .above, relativeTo: nil)
    }

    /// Die Seite hat sich geändert: Das Standbild gilt nicht mehr; ein neues entsteht, sobald es ruhig ist.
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
        // Nur mit einem passenden Standbild: Sonst bleibt es bei der lebenden Seite.
        if standbildPasst, standbild.image != nil {
            standbild.isHidden = false
            zieht = true
        }
        abschluss?.cancel()
        let arbeit = DispatchWorkItem { [weak self] in self?.beendeZiehen() }
        abschluss = arbeit
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: arbeit)
    }

    /// Das Ziehen ist vorbei: WebKit bekommt einen Augenblick, die Seite in der neuen Größe zu zeichnen, dann geht das Standbild weg.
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

/// Liefert Medien des Decks an WebKit aus: `devdeck-deck://deck/medien/<name>`.
final class MedienSchema: NSObject, WKURLSchemeHandler {
    static let name = "devdeck-deck"
    static let basis = URL(string: "\(name)://deck/")!

    var medien: [String: Data] = [:]

    func webView(_ webView: WKWebView, start aufgabe: any WKURLSchemeTask) {
        guard let url = aufgabe.request.url else { return }
        let teile = url.path.split(separator: "/").map(String.init)
        // „medien/<name>“ aus dem Deck, „theme-bilder/<option>.jpg“ aus dem Theme (ADR 0028, Deck.medienFuerAnzeige).
        guard teile.count == 2, teile[0] == "medien" || teile[0] == "theme-bilder" || teile[0] == Deck.schriftenOrdner,
              let name = teile[1].removingPercentEncoding,
              let daten = teile[0] == "medien" ? medien[name] : medien["\(teile[0])/\(name)"] else {
            protokoll.notice("Medium nicht gefunden: \(url.path)")
            aufgabe.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        // Videos lädt WebKit stückweise: `Range`-Anfragen bekommen eine Teilantwort (ADR 0014).
        let gesamt = daten.count
        // Ohne „no-store“ hält WebKit das erste Bild unter einer Adresse fest: Die Bilder zweier Themes heißen gleich
        // (`theme-bilder/title-background.jpg`), und die Vorschau zeigte nach einem Themewechsel das alte.
        // Schriften sind für alle Themes gleich und bleiben im Zwischenspeicher.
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

/// WebView, die die Folie bei jeder Größenänderung vollständig einpasst.
/// Auch `setFrameSize`: In Listen ändert sich die Größe, ohne dass `layout()` erneut läuft –
/// sonst bliebe die Skalierung einer früheren, größeren Breite stehen und die Folie wäre abgeschnitten.
///
/// Zwei Wege: `pageZoom` zeichnet die Schrift scharf, aber WebKit hebt dabei jede Schrift, die unter eine Mindestgröße
/// (9 Punkt) schrumpft, auf diese Größe an – und das lässt sich nicht abschalten. Kleiner Text (Code und Unterlisten haben
/// mindestens 24 px, außerdem Untertitel und Beschriftungen) wüchse in einer kleinen Vorschau im Verhältnis zur Folie. Darunter
/// skaliert deshalb `transform: scale()` die Seite, die dann ihre 1920 × 1080 Punkte behält. Das Verschwimmen beim Wechsel
/// kommt vom Standbild des `VorschauBehaelter`, nicht von der Skalierung.
final class FolienWebView: WKWebView {
    /// Ab diesem Zoom bleibt auch der kleinste Text (24 px) über der Mindestgröße von WebKit: 9 ÷ 24 = 0,375, dazu Luft.
    static let zoomSchwelle: CGFloat = 0.4

    private var skalierung: CGFloat = 0
    private var skaliertPerCSS = false

    override func layout() {
        super.layout()
        passeZoomAn(an: bounds.size)
    }

    override func setFrameSize(_ neueGroesse: NSSize) {
        // Skalierung zuerst, dann die Größe: Sonst steht die Seite einen Augenblick mit der alten Skalierung in der neuen Größe,
        // und der Text flackert.
        passeZoomAn(an: neueGroesse)
        super.setFrameSize(neueGroesse)
        passeZoomAn(an: neueGroesse)
    }

    private func passeZoomAn(an groesse: NSSize) {
        guard groesse.width > 1, groesse.height > 1 else { return }
        // Bei gebrochener Größe endet die Folie einen Bruchteil eines Pixels vor dem Rand, und der Grund der Seite (die helle
        // Themefarbe) schimmert als Streifen rechts und unten durch, sobald die Folie eine eigene Farbe oder ein Bild hat. Die Seite
        // läuft deshalb drei Punkte über den Rand hinaus und wird dort abgeschnitten; der Folienrand ist Innenabstand, es geht nichts verloren.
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

    /// Legt die Regel per Skript an: für die geladene Seite sofort, für jede weitere gleich beim Laden (kein Aufblitzen ohne
    /// Skalierung). Das Skript läuft auch, wenn Skripte der Seite aus sind (der Inhalt hat keine). `nil` nimmt die Regel zurück.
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

/// Befehl an die Videos des Publikumsbilds; jede neue Nummer wird einmal ausgeführt.
struct VideoBefehl: Equatable {
    var nummer = 0
    var abspielen = false
}
