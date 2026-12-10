import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Klassen-Vorschläge im HTML-Feld, wie in VS Code oder Xcode: eine schwebende Liste unter dem Cursor mit
/// Name, Gruppe und darunter der Beschreibung der markierten Klasse. Das Textfeld behält den Fokus;
/// Pfeiltasten wählen, Return oder Tab übernimmt, Esc schließt, ⌥Esc öffnet von Hand.
@MainActor
@Observable
final class KlassenVorschlaege {
    private(set) var eintraege: [KlassenEintrag] = []
    var auswahl = 0
    @ObservationIgnored private var bereich = NSRange()
    @ObservationIgnored private var fenster: NSPanel?
    @ObservationIgnored private weak var textView: NSTextView?
    /// Mit ⌥Esc geöffnet: bleibt auch ohne getipptes Zeichen offen, bis sie schließt.
    @ObservationIgnored private var offenVonHand = false

    var sichtbar: Bool { fenster?.isVisible == true && !eintraege.isEmpty }

    /// Nach einer Eingabe: an der Cursorstelle passende Klassen zeigen oder die Liste schließen.
    /// - Parameter vonHand: auch ohne Eingabe (⌥Esc).
    func aktualisiere(_ textView: NSTextView, vonHand: Bool = false) {
        let auswahlImText = textView.selectedRange()
        guard auswahlImText.length == 0,
              let v = Klassen.vorschlaege(in: textView.string, cursor: auswahlImText.location,
                                          automatisch: !vonHand && !offenVonHand) else { schliesse(); return }
        let praefix = (textView.string as NSString).substring(with: v.bereich)
        // Schon vollständig getippt (oder gerade übernommen): nichts mehr vorschlagen.
        let passend = v.eintraege.filter { $0.name != praefix }
        guard !passend.isEmpty else { schliesse(); return }
        if vonHand { offenVonHand = true }
        let neu = passend.map(\.name) != eintraege.map(\.name)
        let warSichtbar = sichtbar
        eintraege = passend
        bereich = v.bereich
        self.textView = textView
        if neu { auswahl = 0 }
        zeige(textView)
        if !warSichtbar {
            sage(String(localized: "\(passend.count) Vorschläge. Pfeiltasten wählen, Return übernimmt, Esc schließt."))
        }
        if neu || !warSichtbar { sageAuswahl() }
    }

    /// Tastatur, solange die Liste offen ist; `true`, wenn die Taste verbraucht ist.
    func behandle(_ selector: Selector, in textView: NSTextView) -> Bool {
        if selector == #selector(NSTextView.complete(_:)) {
            aktualisiere(textView, vonHand: true)
            return true
        }
        guard sichtbar else { return false }
        switch selector {
        case #selector(NSResponder.moveDown(_:)):
            auswahl = (auswahl + 1) % eintraege.count
            sageAuswahl()
        case #selector(NSResponder.moveUp(_:)):
            auswahl = (auswahl - 1 + eintraege.count) % eintraege.count
            sageAuswahl()
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)):
            uebernehme(auswahl)
        case #selector(NSResponder.cancelOperation(_:)):
            schliesse()
        default:
            return false
        }
        return true
    }

    /// Ersetzt das getippte Wort durch die Klasse – über die Textansicht, damit Undo und VoiceOver stimmen.
    func uebernehme(_ index: Int) {
        guard let textView, eintraege.indices.contains(index), NSMaxRange(bereich) <= (textView.string as NSString).length else { return }
        let name = eintraege[index].name
        schliesse()
        guard textView.shouldChangeText(in: bereich, replacementString: name) else { return }
        textView.textStorage?.replaceCharacters(in: bereich, with: NSAttributedString(string: name, attributes: textView.typingAttributes))
        textView.didChangeText()
        textView.setSelectedRange(NSRange(location: bereich.location + (name as NSString).length, length: 0))
        textView.window?.makeFirstResponder(textView)
        sage(String(localized: "\(name) eingefügt"))
    }

    func schliesse() {
        offenVonHand = false
        guard let fenster, fenster.isVisible else { return }
        fenster.parent?.removeChildWindow(fenster)
        fenster.orderOut(nil)
    }

    // MARK: Fenster

    private func zeige(_ textView: NSTextView) {
        guard let elternfenster = textView.window else { return }
        let panel = fenster ?? baueFenster()
        let groesse = panel.contentView?.fittingSize ?? NSSize(width: 320, height: 200)
        // Unter dem Anfang des getippten Worts; passt es nicht, darüber.
        let cursor = textView.firstRect(forCharacterRange: NSRange(location: bereich.location, length: 0), actualRange: nil)
        var ursprung = NSPoint(x: cursor.minX - 6, y: cursor.minY - groesse.height - 4)
        if let bildschirm = elternfenster.screen?.visibleFrame {
            if ursprung.y < bildschirm.minY { ursprung.y = cursor.maxY + 4 }
            ursprung.x = min(max(ursprung.x, bildschirm.minX), bildschirm.maxX - groesse.width)
        }
        panel.setFrame(NSRect(origin: ursprung, size: groesse), display: true)
        if panel.parent == nil { elternfenster.addChildWindow(panel, ordered: .above) }
        panel.orderFront(nil)
    }

    private func baueFenster() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 200),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = true
        panel.becomesKeyOnlyIfNeeded = true
        let inhalt = NSHostingView(rootView: VorschlagsListe(modell: self))
        inhalt.sizingOptions = [.intrinsicContentSize]
        panel.contentView = inhalt
        fenster = panel
        return panel
    }

    // MARK: VoiceOver

    private func sageAuswahl() {
        guard eintraege.indices.contains(auswahl) else { return }
        let e = eintraege[auswahl]
        sage("\(e.name), \(e.gruppe). \(e.beschreibung)")
    }

    private func sage(_ text: String) {
        guard let ziel = textView ?? NSApp.mainWindow else { return }
        NSAccessibility.post(element: ziel, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
}

/// Die Liste selbst: höchstens sieben Zeilen, darunter die Beschreibung der markierten Klasse.
private struct VorschlagsListe: View {
    let modell: KlassenVorschlaege

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { leser in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(modell.eintraege.enumerated()), id: \.element.name) { index, eintrag in
                            zeile(eintrag, aktiv: index == modell.auswahl)
                                .id(eintrag.name)
                                .contentShape(.rect)
                                .onTapGesture { modell.uebernehme(index) }
                        }
                    }
                    .padding(4)
                }
                .frame(height: CGFloat(min(modell.eintraege.count, 7)) * 26 + 8)
                .onChange(of: modell.auswahl) { _, neu in
                    if modell.eintraege.indices.contains(neu) { leser.scrollTo(modell.eintraege[neu].name) }
                }
            }
            if modell.eintraege.indices.contains(modell.auswahl) {
                Divider()
                Text(modell.eintraege[modell.auswahl].beschreibung)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
            }
            Divider()
            Button {
                modell.schliesse()
                KlassenReferenz.oeffnen?()
            } label: {
                Label("Alle Klassen …", systemImage: "book")
                    .font(.caption)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .buttonStyle(.borderless)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
        }
        .frame(width: 320)
        .background(.regularMaterial, in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
        // Die Ansage übernimmt das Modell; die Liste selbst bekommt keinen Fokus.
        .accessibilityHidden(true)
    }

    private func zeile(_ eintrag: KlassenEintrag, aktiv: Bool) -> some View {
        HStack(spacing: 8) {
            // Dasselbe Symbol wie die Token-Gruppe im Theme-Editor.
            Image(systemName: ThemeEditor.symbol(eintrag.tokenGruppe))
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 18, height: 18)
                .background(aktiv ? Color.white.opacity(0.25) : Color.accentColor.opacity(0.15), in: .rect(cornerRadius: 4))
            Text(eintrag.name).font(.body.monospaced())
            Spacer(minLength: 8)
            Text(eintrag.gruppe).font(.caption)
                .foregroundStyle(aktiv ? Color.white.opacity(0.85) : Color.secondary)
        }
        .foregroundStyle(aktiv ? Color.white : Color.primary)
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(aktiv ? Color.accentColor : .clear, in: .rect(cornerRadius: 5))
    }
}
