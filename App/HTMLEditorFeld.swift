import DevDeckCore
import AppKit
import SwiftUI

/// Native text field for a slide's HTML, with syntax highlighting in its own Xcode-like colors
/// for light and dark – independent of the deck Theme. Undo, search and VoiceOver remain those of the system.
struct HTMLEditorFeld: NSViewRepresentable {
    @Binding var text: String
    /// Identifier of the edited content (e.g. slide ID), to detect a change.
    let kennung: String
    /// Remembers the cursor position per slide and sets it after an element is inserted.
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
        // SwiftUI keeps using the same text field when the slide changes – the binding has to move along,
        // otherwise input ends up in the previously shown slide.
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
            // The field's undo belongs to the previous slide.
            textView.undoManager?.removeAllActions(withTarget: textView)
            if let speicher = textView.textStorage { textView.undoManager?.removeAllActions(withTarget: speicher) }
        }
        guard textView.string != text else { return }
        // Different slide or change from outside (e.g. by the agent): replace text, keep the selection if possible.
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

        /// Only cursor movements by the user count – not the setting on slide change.
        /// Class suggestions in `class="…"`, as in VS Code or Xcode.
        let vorschlaege = KlassenVorschlaege()

        func textDidEndEditing(_ notification: Notification) {
            vorschlaege.schliesse()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            // If the cursor leaves the attribute, the list closes; otherwise it adapts.
            if vorschlaege.sichtbar, let textView = notification.object as? NSTextView { vorschlaege.aktualisiere(textView) }
            guard let textView = notification.object as? NSTextView,
                  textView.window?.firstResponder === textView else { return }
            editor?.cursor[kennung] = textView.selectedRange().location
        }

        /// "HTML einrücken": the whole text as one edit so that undo, cursor and VoiceOver are right.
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

        /// Position of the start of line `zeile` (zero-based) so that the cursor stays in the line.
        private static func anfang(von zeile: Int, in text: String) -> Int {
            var position = 0
            for (index, teil) in (text as NSString).components(separatedBy: "\n").enumerated() {
                if index == zeile { return position + (teil as NSString).length - (teil.drop { $0 == " " }.description as NSString).length }
                position += (teil as NSString).length + 1
            }
            return (text as NSString).length
        }

        /// After insertion: cursor after the element, focus the field, scroll there.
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

        // MARK: Indentation (two spaces per level)

        /// Return, Tab and Shift-Tab indent and outdent respectively. Ctrl-Tab leaves the field as usual.
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            // Open suggestion list first: arrows, Return, Tab, Esc; ⌥Esc opens it.
            if vorschlaege.behandle(selector, in: textView) { return true }
            let text = textView.string, auswahl = textView.selectedRange()
            let bearbeitung: Einrueckung.Bearbeitung? = switch selector {
            case #selector(NSResponder.insertNewline(_:)): Einrueckung.zeilenumbruch(in: text, auswahl: auswahl)
            case #selector(NSResponder.insertTab(_:)): Einrueckung.einruecken(in: text, auswahl: auswahl)
            case #selector(NSResponder.insertBacktab(_:)): Einrueckung.ausruecken(in: text, auswahl: auswahl)
            default: nil
            }
            guard let bearbeitung else {
                // Tab on empty lines: do nothing. Shift-Tab without indentation moves to the previous
                // control as usual – so there is a second way out of the field besides Ctrl-Tab.
                return selector == #selector(NSResponder.insertTab(_:))
            }
            wende(bearbeitung, an: textView)
            return true
        }

        /// `</` at the start of a line outdents the closing tag by one level.
        func textView(_ textView: NSTextView, shouldChangeTextIn bereich: NSRange, replacementString ersatz: String?) -> Bool {
            guard !wendetAn, let ersatz,
                  let bearbeitung = Einrueckung.eingabe(ersatz, in: textView.string, auswahl: bereich) else { return true }
            wende(bearbeitung, an: textView)
            return false
        }

        private var wendetAn = false

        /// Undoable as one step, with notification to VoiceOver and the binding.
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
            // Tolerant parsing: also recognizes half-finished tags while typing.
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

/// Fixed editor colors in the style of Xcode, each for light, dark and increased contrast.
/// All colors reach at least 4.5 : 1 on the editor background.
@MainActor
enum EditorFarben {
    /// Font size from the settings (Editor ▸ Schriftgröße).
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

    /// light, dark, light with increased contrast, dark with increased contrast
    private static let paletten: [String: (UInt32, UInt32, UInt32, UInt32)] = [
        "name": (0x9b2393, 0xfc5fa3, 0x7a1a73, 0xff8ac0),       // Tag names, keywords
        "attr": (0x0f68a0, 0x67b7d1, 0x0a4f7a, 0x92d4ea),       // Attributes, properties
        "string": (0xc41a16, 0xfc6a5d, 0x9a1411, 0xff9a90),     // Attribute values, text
        "number": (0x1c00cf, 0xd0bf69, 0x150099, 0xe6d78e),     // Numbers, entities
        "comment": (0x5d6c79, 0x8d9ba7, 0x45515c, 0xb2bec8),    // Comments
        "satz": (0x6c6c70, 0x9a9aa0, 0x4f4f54, 0xc0c0c6),       // angle brackets, doctype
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
