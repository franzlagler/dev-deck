import DevDeckCore
import AppKit
import SwiftUI

/// Natives Textfeld für das HTML einer Slide, mit Syntaxhervorhebung in eigenen, Xcode-artigen Farben
/// für hell und dunkel – unabhängig vom Deck-Theme. Undo, Suchen und VoiceOver bleiben die des Systems.
struct HTMLEditorFeld: NSViewRepresentable {
    @Binding var text: String
    /// Kennung des bearbeiteten Inhalts (z. B. Slide-ID), um einen Wechsel zu erkennen.
    let kennung: String
    /// Merkt die Cursorposition je Slide und setzt sie nach dem Einfügen eines Elements.
    var editor: EditorZustand?
    @AppStorage(Einstellung.editorSchriftgroesse) private var schriftgroesse = 13.0

    func makeCoordinator() -> Coordinator { Coordinator(text: $text, kennung: kennung, editor: editor) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSTextView.scrollableTextView()
        let textView = scrollView.documentView as! NSTextView
        textView.delegate = context.coordinator
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.usesFindBar = true
        textView.isIncrementalSearchingEnabled = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.isContinuousSpellCheckingEnabled = false
        textView.isGrammarCheckingEnabled = false
        textView.smartInsertDeleteEnabled = false
        context.coordinator.groesse = schriftgroesse
        textView.font = EditorFarben.schrift(schriftgroesse)
        textView.textColor = .textColor
        textView.backgroundColor = .textBackgroundColor
        textView.textContainerInset = NSSize(width: 6, height: 8)
        textView.typingAttributes = EditorFarben.grundattribute(schriftgroesse)
        textView.setAccessibilityLabel("HTML der Slide")
        textView.setAccessibilityHelp(String(localized: "Tab rückt ein, Umschalt-Tab rückt aus. Ctrl-Tab verlässt das Feld."))
        textView.string = text
        context.coordinator.faerbe(textView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        // SwiftUI verwendet dasselbe Textfeld beim Wechsel der Slide weiter – die Bindung muss mitwandern,
        // sonst landen Eingaben in der zuvor angezeigten Slide.
        let andereSlide = context.coordinator.kennung != kennung
        context.coordinator.text = $text
        context.coordinator.kennung = kennung
        context.coordinator.editor = editor
        guard let textView = scrollView.documentView as? NSTextView else { return }
        defer { context.coordinator.erfuelleAnfrage(textView) }
        if context.coordinator.groesse != schriftgroesse {
            context.coordinator.groesse = schriftgroesse
            textView.font = EditorFarben.schrift(schriftgroesse)
            textView.typingAttributes = EditorFarben.grundattribute(schriftgroesse)
            context.coordinator.faerbe(textView)
        }
        if andereSlide {
            // Undo des Feldes gehört zur vorherigen Slide.
            textView.undoManager?.removeAllActions(withTarget: textView)
            if let speicher = textView.textStorage { textView.undoManager?.removeAllActions(withTarget: speicher) }
        }
        guard textView.string != text else { return }
        // Andere Slide oder Änderung von außen (z. B. durch den Agent): Text ersetzen, Auswahl möglichst behalten.
        let auswahl = textView.selectedRange()
        textView.string = text
        let laenge = (text as NSString).length
        textView.setSelectedRange(NSRange(location: andereSlide ? 0 : min(auswahl.location, laenge), length: 0))
        context.coordinator.faerbe(textView)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var kennung: String
        var editor: EditorZustand?
        var groesse = 13.0

        init(text: Binding<String>, kennung: String, editor: EditorZustand?) {
            self.text = text
            self.kennung = kennung
            self.editor = editor
        }

        /// Nur Cursorbewegungen durch den Nutzer zählen – nicht das Setzen beim Wechsel der Slide.
        /// Klassen-Vorschläge in `class="…"`, wie in VS Code oder Xcode.
        let vorschlaege = KlassenVorschlaege()

        func textDidEndEditing(_ notification: Notification) {
            vorschlaege.schliesse()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            // Wandert der Cursor aus dem Attribut, schließt die Liste; sonst passt sie sich an.
            if vorschlaege.sichtbar, let textView = notification.object as? NSTextView { vorschlaege.aktualisiere(textView) }
            guard let textView = notification.object as? NSTextView,
                  textView.window?.firstResponder === textView else { return }
            editor?.cursor[kennung] = textView.selectedRange().location
        }

        /// „HTML einrücken“: der ganze Text als eine Bearbeitung, damit Undo, Cursor und VoiceOver stimmen.
        private func rueckeEin(_ textView: NSTextView) {
            guard editor?.einrueckenAnfrage == kennung, textView.string == text.wrappedValue else { return }
            editor?.einrueckenAnfrage = nil
            let alt = textView.string
            let neu = HTMLFormat.einruecken(alt)
            guard neu != alt else {
                AccessibilityNotification.Announcement(String(localized: "Das HTML ist schon eingerückt")).post()
                return
            }
            let stelle = textView.selectedRange().location
            let zeile = (alt as NSString).substring(to: min(stelle, (alt as NSString).length)).components(separatedBy: "\n").count - 1
            wende(Einrueckung.Bearbeitung(bereich: NSRange(location: 0, length: (alt as NSString).length), ersatz: neu,
                                          auswahl: NSRange(location: Self.anfang(von: zeile, in: neu), length: 0)), an: textView)
            AccessibilityNotification.Announcement(String(localized: "HTML eingerückt")).post()
        }

        /// Position des Anfangs der Zeile `zeile` (nullbasiert), damit der Cursor in der Zeile bleibt.
        private static func anfang(von zeile: Int, in text: String) -> Int {
            var position = 0
            for (index, teil) in (text as NSString).components(separatedBy: "\n").enumerated() {
                if index == zeile { return position + (teil as NSString).length - (teil.drop { $0 == " " }.description as NSString).length }
                position += (teil as NSString).length + 1
            }
            return (text as NSString).length
        }

        /// Nach dem Einfügen: Cursor hinter das Element, Feld fokussieren, hinscrollen.
        func erfuelleAnfrage(_ textView: NSTextView) {
            rueckeEin(textView)
            guard let anfrage = editor?.anfrage, anfrage.slideID == kennung,
                  textView.string == text.wrappedValue else { return }
            editor?.anfrage = nil
            let stelle = NSRange(location: min(anfrage.cursor, (textView.string as NSString).length), length: 0)
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
                textView.setSelectedRange(stelle)
                textView.scrollRangeToVisible(stelle)
            }
        }

        // MARK: Einrückung (zwei Leerzeichen je Ebene)

        /// Return, Tab und Umschalt-Tab rücken ein bzw. aus. Ctrl-Tab verlässt das Feld wie gewohnt.
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            // Offene Vorschlagsliste zuerst: Pfeile, Return, Tab, Esc; ⌥Esc öffnet sie.
            if vorschlaege.behandle(selector, in: textView) { return true }
            let text = textView.string, auswahl = textView.selectedRange()
            let bearbeitung: Einrueckung.Bearbeitung? = switch selector {
            case #selector(NSResponder.insertNewline(_:)): Einrueckung.zeilenumbruch(in: text, auswahl: auswahl)
            case #selector(NSResponder.insertTab(_:)): Einrueckung.einruecken(in: text, auswahl: auswahl)
            case #selector(NSResponder.insertBacktab(_:)): Einrueckung.ausruecken(in: text, auswahl: auswahl)
            default: nil
            }
            guard let bearbeitung else {
                // Tab auf leeren Zeilen: nichts tun. Umschalt-Tab ohne Einzug wechselt wie gewohnt zum vorigen
                // Bedienelement – so bleibt neben Ctrl-Tab ein zweiter Weg aus dem Feld.
                return selector == #selector(NSResponder.insertTab(_:))
            }
            wende(bearbeitung, an: textView)
            return true
        }

        /// `</` am Zeilenanfang rückt das schließende Tag eine Ebene aus.
        func textView(_ textView: NSTextView, shouldChangeTextIn bereich: NSRange, replacementString ersatz: String?) -> Bool {
            guard !wendetAn, let ersatz,
                  let bearbeitung = Einrueckung.eingabe(ersatz, in: textView.string, auswahl: bereich) else { return true }
            wende(bearbeitung, an: textView)
            return false
        }

        private var wendetAn = false

        /// Als ein Schritt rückgängig zu machen, mit Benachrichtigung an VoiceOver und die Bindung.
        private func wende(_ b: Einrueckung.Bearbeitung, an textView: NSTextView) {
            wendetAn = true
            defer { wendetAn = false }
            guard textView.shouldChangeText(in: b.bereich, replacementString: b.ersatz) else { return }
            textView.textStorage?.replaceCharacters(in: b.bereich, with: NSAttributedString(string: b.ersatz, attributes: textView.typingAttributes))
            textView.didChangeText()
            textView.setSelectedRange(b.auswahl)
            textView.scrollRangeToVisible(b.auswahl)
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
            faerbe(textView)
            if !wendetAn, Einstellung.klassenvorschlaegeAn { vorschlaege.aktualisiere(textView) }
        }

        func faerbe(_ textView: NSTextView) {
            guard let speicher = textView.textStorage else { return }
            let gesamt = NSRange(location: 0, length: speicher.length)
            // Tolerante Zerlegung: erkennt auch halbfertige Tags beim Tippen.
            let bereiche = HTMLEditorZerlegung.bereiche(fuer: speicher.string)
            speicher.beginEditing()
            speicher.setAttributes(EditorFarben.grundattribute(groesse), range: gesamt)
            for bereich in bereiche where NSMaxRange(bereich.bereich) <= speicher.length {
                if let farbe = EditorFarben.farbe(fuer: bereich.klasse) {
                    speicher.addAttribute(.foregroundColor, value: farbe, range: bereich.bereich)
                }
                if EditorFarben.kursiv.contains(bereich.klasse) {
                    speicher.addAttribute(.font, value: EditorFarben.kursivSchrift(groesse), range: bereich.bereich)
                }
            }
            speicher.endEditing()
        }
    }
}

/// Feste Editorfarben nach Art von Xcode, je für hell, dunkel und erhöhten Kontrast.
/// Alle Farben erreichen auf dem Editor-Hintergrund mindestens 4.5 : 1.
@MainActor
enum EditorFarben {
    /// Schriftgröße aus den Einstellungen (Editor ▸ Schriftgröße).
    static func schrift(_ groesse: Double) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: groesse, weight: .regular)
    }

    static func kursivSchrift(_ groesse: Double) -> NSFont {
        NSFontManager.shared.convert(schrift(groesse), toHaveTrait: .italicFontMask)
    }

    static func grundattribute(_ groesse: Double) -> [NSAttributedString.Key: Any] {
        [.font: schrift(groesse), .foregroundColor: NSColor.textColor]
    }

    static let kursiv: Set<String> = ["hljs-comment"]

    /// hell, dunkel, hell mit erhöhtem Kontrast, dunkel mit erhöhtem Kontrast
    private static let paletten: [String: (UInt32, UInt32, UInt32, UInt32)] = [
        "name": (0x9b2393, 0xfc5fa3, 0x7a1a73, 0xff8ac0),       // Tag-Namen, Schlüsselwörter
        "attr": (0x0f68a0, 0x67b7d1, 0x0a4f7a, 0x92d4ea),       // Attribute, Eigenschaften
        "string": (0xc41a16, 0xfc6a5d, 0x9a1411, 0xff9a90),     // Attributwerte, Texte
        "number": (0x1c00cf, 0xd0bf69, 0x150099, 0xe6d78e),     // Zahlen, Entities
        "comment": (0x5d6c79, 0x8d9ba7, 0x45515c, 0xb2bec8),    // Kommentare
        "satz": (0x6c6c70, 0x9a9aa0, 0x4f4f54, 0xc0c0c6),       // spitze Klammern, Doctype
    ]

    private static let zuordnung: [String: String] = [
        "hljs-name": "name", "hljs-keyword": "name", "hljs-selector-tag": "name", "hljs-built_in": "name",
        "hljs-attr": "attr", "hljs-attribute": "attr", "hljs-property": "attr", "hljs-selector-class": "attr",
        "hljs-title": "attr", "hljs-type": "attr",
        "hljs-string": "string", "hljs-regexp": "string",
        "hljs-variable": "attr", "hljs-selector-id": "attr", "hljs-selector-pseudo": "name",
        "hljs-number": "number", "hljs-symbol": "number", "hljs-literal": "number",
        "hljs-comment": "comment",
        "hljs-tag": "satz", "hljs-meta": "satz",
    ]

    static func farbe(fuer klasse: String) -> NSColor? {
        guard let schluessel = zuordnung[klasse], let p = paletten[schluessel] else { return nil }
        return NSColor(name: nil) { erscheinung in
            let wert: UInt32
            switch erscheinung.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua]) {
            case .darkAqua?: wert = p.1
            case .accessibilityHighContrastAqua?: wert = p.2
            case .accessibilityHighContrastDarkAqua?: wert = p.3
            default: wert = p.0
            }
            return NSColor(srgbRed: CGFloat((wert >> 16) & 0xff) / 255, green: CGFloat((wert >> 8) & 0xff) / 255,
                           blue: CGFloat(wert & 0xff) / 255, alpha: 1)
        }
    }
}
