import DevDeckCore
import AppKit
import OSLog
import SwiftUI
import WebKit

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Vorschau")

/// Kleine Vorschau einer Folie als Bild (Seitenleiste, Galerien, „Als Nächstes“).
///
/// Warum kein WKWebView direkt: Bei sehr kleinem `pageZoom` hebt WebKit Text auf eine Mindestschriftgröße an –
/// Kästen werden zu breit und der Inhalt läuft aus der Folie. Deshalb wird die Folie in halber Größe gerendert,
/// wo jede Schrift über dieser Grenze liegt, und als Bild verkleinert.
struct FolienBild: View {
    let html: String
    let medien: [String: Data]

    @State private var bild: NSImage?

    private var schluessel: String { FolienBilder.schluessel(html: html, medien: medien) }

    var body: some View {
        let angezeigt = FolienBilder.shared.zwischengespeichert(schluessel) ?? bild
        ZStack {
            if let angezeigt {
                // Als Overlay auf einer flexiblen Fläche: Ein skalierbares Bild meldet sonst seine volle Größe
                // (960 × 540) als Wunschgröße, und Popover wie die Vorlagen-Galerie wachsen, sobald die
                // Vorschauen zwischengespeichert sind.
                Color.clear.overlay { Image(nsImage: angezeigt).resizable().interpolation(.high) }
            } else {
                Rectangle().fill(.quaternary)
            }
        }
        .aspectRatio(CGFloat(FolienGeruest.breite) / CGFloat(FolienGeruest.hoehe), contentMode: .fit)
        .task(id: schluessel) {
            bild = await FolienBilder.shared.bild(html: html, medien: medien)
        }
    }
}

/// Rendert Folien nacheinander in einer unsichtbaren WebView und merkt sich die Bilder.
@MainActor
final class FolienBilder: NSObject, WKNavigationDelegate {
    static let shared = FolienBilder()

    /// Halbe Foliengröße: Schrift bleibt über WebKits Mindestgröße, das Bild ist scharf genug für Vorschauen.
    private static let groesse = CGSize(width: FolienGeruest.breite / 2, height: FolienGeruest.hoehe / 2)

    private let cache = NSCache<NSString, NSImage>()
    private let schema = MedienSchema()
    private let webView: WKWebView
    private var geladen: CheckedContinuation<Bool, Never>?
    private var letzte: Task<NSImage?, Never>?

    private override init() {
        let konfiguration = WKWebViewConfiguration()
        konfiguration.defaultWebpagePreferences.allowsContentJavaScript = false
        konfiguration.setURLSchemeHandler(schema, forURLScheme: MedienSchema.name)
        webView = WKWebView(frame: CGRect(origin: .zero, size: Self.groesse), configuration: konfiguration)
        super.init()
        webView.navigationDelegate = self
        webView.pageZoom = FolienGeruest.zoom(fuer: Self.groesse)
        cache.countLimit = 300
    }

    nonisolated static func schluessel(html: String, medien: [String: Data]) -> String {
        html + "\u{0}" + medien.keys.sorted().map { "\($0):\(medien[$0]?.kennwert ?? "")" }.joined(separator: "|")
    }

    func zwischengespeichert(_ schluessel: String) -> NSImage? {
        cache.object(forKey: schluessel as NSString)
    }

    /// Bild der Folie; Anfragen werden der Reihe nach abgearbeitet.
    func bild(html: String, medien: [String: Data]) async -> NSImage? {
        let schluessel = Self.schluessel(html: html, medien: medien)
        if let fertig = zwischengespeichert(schluessel) { return fertig }
        let vorher = letzte
        let aufgabe = Task { @MainActor () -> NSImage? in
            _ = await vorher?.value
            if let fertig = self.zwischengespeichert(schluessel) { return fertig }
            return await self.rendere(html: html, medien: medien, schluessel: schluessel)
        }
        letzte = aufgabe
        return await aufgabe.value
    }

    private func rendere(html: String, medien: [String: Data], schluessel: String) async -> NSImage? {
        schema.medien = medien
        let erfolg = await withCheckedContinuation { fortsetzung in
            geladen = fortsetzung
            webView.loadHTMLString(html, baseURL: MedienSchema.basis)
        }
        guard erfolg else { return nil }
        let konfiguration = WKSnapshotConfiguration()
        konfiguration.rect = CGRect(origin: .zero, size: Self.groesse)
        guard let bild = try? await webView.takeSnapshot(configuration: konfiguration) else {
            protokoll.error("Folienbild konnte nicht erzeugt werden")
            return nil
        }
        cache.setObject(bild, forKey: schluessel as NSString)
        return bild
    }

    private func beende(_ erfolg: Bool) {
        geladen?.resume(returning: erfolg)
        geladen = nil
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { beende(true) }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { beende(false) }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        beende(false)
    }
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { beende(false) }
}
