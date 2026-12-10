import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Speaker Notes im Inspektor, wie bei Keynote: formatierter Text ohne sichtbare Markdown-Zeichen, mit schmaler
/// Leiste (Fett, Kursiv, Liste, nummerierte Liste). „- “ oder „1. “ am Zeilenanfang wird zur echten Liste,
/// Return setzt sie fort, Tab rückt ein. Gespeichert wird weiter Markdown (Agent, Presenter-Ansicht, Export).
struct NotizenEditor: View {
    @Binding var notizen: String
    /// Kennung der Folie, um einen Wechsel zu erkennen.
    let kennung: String
    /// Hinweis im leeren Feld.
    var platzhalter: LocalizedStringKey = "Notizen für den Vortrag – nur in der Presenter-Ansicht sichtbar."
    /// Name des Felds für VoiceOver.
    var beschriftung = String(localized: "Speaker Notes, nur für den Vortragenden")
    /// Regieanweisungen wie [Pause] hervorheben – nur in Notizen, nicht z. B. im Text eines Callouts.
    var mitRegie = true
    /// Abstand um den Editor; im Inspektor 12, in Dialogen 0.
    var rand: CGFloat = 12
    /// Beim Öffnen gleich bereit zum Tippen (z. B. im Callout-Dialog).
    var fokussiert = false
    @State private var steuerung = NotizenSteuerung()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                knopf("Fett (⌘B)", "bold") { steuerung.merkmal(.fett) }
                knopf("Kursiv (⌘I)", "italic") { steuerung.merkmal(.kursiv) }
                Divider().frame(height: 16).padding(.horizontal, 4)
                knopf("Liste", "list.bullet") { steuerung.liste(nummeriert: false) }
                knopf("Nummerierte Liste", "list.number") { steuerung.liste(nummeriert: true) }
                Spacer()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            Divider()
            NotizenTextFeld(text: $notizen, kennung: kennung, steuerung: steuerung, beschriftung: beschriftung,
                            mitRegie: mitRegie, fokussiert: fokussiert)
                .overlay(alignment: .topLeading) {
                    if notizen.isEmpty {
                        Text(platzhalter)
                            .foregroundStyle(.tertiary)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 10)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
        }
        .background(Color(nsColor: .textBackgroundColor), in: .rect(cornerRadius: 8))
        .clipShape(.rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
        .padding(rand)
    }

    private func knopf(_ name: LocalizedStringResource, _ symbol: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Image(systemName: symbol).frame(width: 26, height: 22)
        }
        .buttonStyle(.borderless)
        .help(String(localized: name))
        .accessibilityLabel(String(localized: name))
    }
}

enum Schriftmerkmal { case fett, kursiv }

/// Verbindet die Leiste mit dem Textfeld.
@MainActor
@Observable
final class NotizenSteuerung {
    @ObservationIgnored weak var textView: NSTextView?
    @ObservationIgnored weak var koordinator: NotizenTextFeld.Coordinator?

    func merkmal(_ m: Schriftmerkmal) {
        guard let textView, let koordinator else { return }
        koordinator.schalte(m, in: textView)
        textView.window?.makeFirstResponder(textView)
    }

    func liste(nummeriert: Bool) {
        guard let textView, let koordinator else { return }
        koordinator.schalteListe(nummeriert: nummeriert, in: textView)
        textView.window?.makeFirstResponder(textView)
    }
}

/// Textfeld: ⌘B und ⌘I, solange es den Fokus hat; Einfügen nur als reiner Text (Formatierung kommt aus der Leiste).
final class NotizenTextView: NSTextView {
    var tastenkuerzel: ((String) -> Bool)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              let zeichen = event.charactersIgnoringModifiers?.lowercased(),
              tastenkuerzel?(zeichen) == true else { return super.performKeyEquivalent(with: event) }
        return true
    }

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }
}

struct NotizenTextFeld: NSViewRepresentable {
    @Binding var text: String
    let kennung: String
    let steuerung: NotizenSteuerung
    var beschriftung = String(localized: "Speaker Notes, nur für den Vortragenden")
    var mitRegie = true
    var fokussiert = false

    func makeCoordinator() -> Coordinator { Coordinator(text: $text, kennung: kennung, mitRegie: mitRegie) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        let textView = NotizenTextView(frame: NSRect(origin: .zero, size: scrollView.contentSize))
        _ = textView.layoutManager // TextKit 1: Listen mit Marke im Text wie in TextEdit
        textView.minSize = .zero
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: CGFloat.greatestFiniteMagnitude)
        textView.autoresizingMask = [.width]
        textView.isVerticallyResizable = true
        textView.isHorizontallyResizable = false
        textView.textContainer?.containerSize = NSSize(width: scrollView.contentSize.width, height: CGFloat.greatestFiniteMagnitude)
        textView.textContainer?.widthTracksTextView = true
        textView.delegate = context.coordinator
        textView.isRichText = true
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.drawsBackground = false
        textView.usesFontPanel = false
        textView.textContainerInset = NSSize(width: 6, height: 8)
        textView.typingAttributes = Coordinator.grundattribute
        textView.setAccessibilityLabel(beschriftung)
        textView.setAccessibilityHelp(mitRegie
            ? String(localized: "⌘B fett, ⌘I kursiv. „- “ oder „1. “ am Zeilenanfang beginnt eine Liste, Return setzt sie fort, Tab rückt ein. Regieanweisungen wie [Pause] in eckigen Klammern.")
            : String(localized: "⌘B fett, ⌘I kursiv. „- “ oder „1. “ am Zeilenanfang beginnt eine Liste, Return setzt sie fort, Tab rückt ein."))
        textView.textStorage?.setAttributedString(NotizenRichText.text(aus: text))
        textView.tastenkuerzel = { [weak coordinator = context.coordinator, weak textView] zeichen in
            guard let coordinator, let textView else { return false }
            switch zeichen {
            case "b": coordinator.schalte(.fett, in: textView)
            case "i": coordinator.schalte(.kursiv, in: textView)
            default: return false
            }
            return true
        }
        scrollView.documentView = textView
        context.coordinator.hebeRegieHervor(textView)
        steuerung.textView = textView
        steuerung.koordinator = context.coordinator
        if fokussiert {
            DispatchQueue.main.async { [weak textView] in textView?.window?.makeFirstResponder(textView) }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let andereFolie = context.coordinator.kennung != kennung
        context.coordinator.text = $text
        context.coordinator.kennung = kennung
        guard let textView = scrollView.documentView as? NSTextView, let speicher = textView.textStorage else { return }
        steuerung.textView = textView
        steuerung.koordinator = context.coordinator
        if andereFolie {
            textView.undoManager?.removeAllActions(withTarget: textView)
            textView.undoManager?.removeAllActions(withTarget: speicher)
        }
        guard andereFolie || !NotizenRichText.gleich(speicher, text) else { return }
        // Andere Folie oder Änderung von außen (z. B. durch den Agent).
        let auswahl = textView.selectedRange()
        speicher.setAttributedString(NotizenRichText.text(aus: text))
        textView.setSelectedRange(NSRange(location: andereFolie ? 0 : min(auswahl.location, speicher.length), length: 0))
        textView.typingAttributes = Coordinator.grundattribute
        context.coordinator.hebeRegieHervor(textView)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var kennung: String
        let mitRegie: Bool
        private var wandeltUm = false

        static var grundattribute: [NSAttributedString.Key: Any] {
            [.font: NotizenRichText.grund, .foregroundColor: NSColor.textColor, .paragraphStyle: NotizenRichText.stil(listen: [])]
        }

        init(text: Binding<String>, kennung: String, mitRegie: Bool = true) {
            self.text = text
            self.kennung = kennung
            self.mitRegie = mitRegie
        }

        /// Tab und Umschalt-Tab in Listen selbst behandeln – sonst wählt die Textansicht eigene Zeichen (⁃).
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            let tiefer: Int
            switch selector {
            case #selector(NSResponder.insertTab(_:)): tiefer = 1
            case #selector(NSResponder.insertBacktab(_:)): tiefer = -1
            default: return false
            }
            return verschiebeEbene(um: tiefer, in: textView)
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView, let speicher = textView.textStorage else { return }
            text.wrappedValue = NotizenRichText.markdown(aus: speicher)
            hebeRegieHervor(textView)
            if !wandeltUm { erkenneListe(in: textView) }
        }

        // MARK: Schrift

        /// Fett oder kursiv für die Auswahl ein oder aus; ohne Auswahl für das, was man als Nächstes tippt.
        func schalte(_ merkmal: Schriftmerkmal, in textView: NSTextView) {
            guard let speicher = textView.textStorage else { return }
            let auswahl = textView.selectedRange()
            func hat(_ schrift: NSFont) -> Bool {
                let m = NSFontManager.shared.traits(of: schrift)
                return switch merkmal {
                case .fett: m.contains(.boldFontMask)
                case .kursiv: m.contains(.italicFontMask)
                }
            }
            func umgestellt(_ schrift: NSFont, an: Bool) -> NSFont {
                let m = NSFontManager.shared.traits(of: schrift)
                let fett = merkmal == .fett ? an : m.contains(.boldFontMask)
                let kursiv = merkmal == .kursiv ? an : m.contains(.italicFontMask)
                return NotizenRichText.schrift(fett: fett, kursiv: kursiv)
            }
            guard auswahl.length > 0 else {
                let schrift = textView.typingAttributes[.font] as? NSFont ?? NotizenRichText.grund
                textView.typingAttributes[.font] = umgestellt(schrift, an: !hat(schrift))
                return
            }
            var alle = true
            speicher.enumerateAttribute(.font, in: auswahl) { wert, _, stop in
                if !hat(wert as? NSFont ?? NotizenRichText.grund) { alle = false; stop.pointee = true }
            }
            guard textView.shouldChangeText(in: auswahl, replacementString: nil) else { return }
            speicher.beginEditing()
            speicher.enumerateAttribute(.font, in: auswahl) { wert, teil, _ in
                speicher.addAttribute(.font, value: umgestellt(wert as? NSFont ?? NotizenRichText.grund, an: !alle), range: teil)
            }
            speicher.endEditing()
            textView.didChangeText()
            textView.setSelectedRange(auswahl)
        }

        // MARK: Listen

        /// Zeile, in der eine Position liegt (gezählt an Umbrüchen).
        private func zeilenIndex(_ s: NSString, _ ort: Int) -> Int {
            s.substring(to: min(ort, s.length)).reduce(0) { $1 == "\n" ? $0 + 1 : $0 }
        }

        /// Anfang der Zeile `index` im Text.
        private func zeilenAnfang(_ s: NSString, _ index: Int) -> Int {
            var ort = 0, zeile = 0
            while zeile < index, ort < s.length {
                if s.character(at: ort) == 10 { zeile += 1 }
                ort += 1
            }
            return ort
        }

        /// Liste für die berührten Zeilen ein oder aus.
        func schalteListe(nummeriert: Bool, in textView: NSTextView) {
            guard let speicher = textView.textStorage else { return }
            var zeilen = NotizenRichText.zeilen(aus: speicher)
            let s = speicher.string as NSString
            let auswahl = textView.selectedRange()
            let von = min(zeilenIndex(s, auswahl.location), zeilen.count - 1)
            let bis = min(zeilenIndex(s, max(auswahl.location, NSMaxRange(auswahl) - (auswahl.length > 0 ? 1 : 0))), zeilen.count - 1)
            guard von <= bis, zeilen.indices.contains(von) else { return }
            let entfernen = zeilen[von...bis].allSatisfy { $0.liste?.nummeriert == nummeriert }
            for i in von...bis {
                zeilen[i].liste = entfernen ? nil : .init(ebene: zeilen[i].liste?.ebene ?? 0, nummeriert: nummeriert)
            }
            ersetze(textView, durch: zeilen, cursorZeile: bis, amEnde: true)
        }

        /// Listenpunkte der Auswahl eine Ebene tiefer oder höher; `false`, wenn die Zeile kein Listenpunkt ist.
        private func verschiebeEbene(um tiefer: Int, in textView: NSTextView) -> Bool {
            guard let speicher = textView.textStorage else { return false }
            var zeilen = NotizenRichText.zeilen(aus: speicher)
            let s = speicher.string as NSString
            let auswahl = textView.selectedRange()
            let von = min(zeilenIndex(s, auswahl.location), zeilen.count - 1)
            let bis = min(zeilenIndex(s, max(auswahl.location, NSMaxRange(auswahl) - (auswahl.length > 0 ? 1 : 0))), zeilen.count - 1)
            guard von <= bis, zeilen.indices.contains(von), zeilen[von...bis].allSatisfy({ $0.liste != nil }) else { return false }
            // Unterpunkt nur unter einem Punkt; nicht über die erste Ebene hinaus nach oben.
            if tiefer > 0, von == 0 || zeilen[von - 1].liste == nil { return true }
            if tiefer < 0, zeilen[von...bis].allSatisfy({ $0.liste?.ebene == 0 }) { return true }
            // Cursor bleibt an seiner Stelle im Inhalt.
            let anfang = zeilenAnfang(s, von)
            var ende = anfang
            while ende < s.length, s.character(at: ende) != 10 { ende += 1 }
            let marke = s.substring(with: NSRange(location: anfang, length: ende - anfang))
                .firstMatch(of: /^\t[^\t\n]*\t/).map { (String($0.0) as NSString).length } ?? 0
            let versatz = max(0, auswahl.location - anfang - marke)
            for i in von...bis {
                if let punkt = zeilen[i].liste {
                    zeilen[i].liste = .init(ebene: max(0, punkt.ebene + tiefer), nummeriert: punkt.nummeriert)
                }
            }
            ersetze(textView, durch: zeilen, cursorZeile: von, amEnde: false, versatz: versatz)
            return true
        }

        /// „- “, „* “ oder „1. “ am Zeilenanfang getippt: die Zeile wird zur Liste.
        private func erkenneListe(in textView: NSTextView) {
            guard let speicher = textView.textStorage, speicher.length > 0 else { return }
            let s = speicher.string as NSString
            let cursor = textView.selectedRange().location
            guard cursor > 0, cursor <= s.length else { return }
            let zeile = s.lineRange(for: NSRange(location: cursor - 1, length: 0))
            guard cursor >= zeile.location else { return }
            let davor = s.substring(with: NSRange(location: zeile.location, length: cursor - zeile.location))
            guard let treffer = davor.wholeMatch(of: #/(?:[-*]|(\d+)\.) /#) else { return }
            if let stil = speicher.attribute(.paragraphStyle, at: zeile.location, effectiveRange: nil) as? NSParagraphStyle,
               !stil.textLists.isEmpty { return }
            var zeilen = NotizenRichText.zeilen(aus: speicher)
            let index = zeilenIndex(s, zeile.location)
            guard zeilen.indices.contains(index) else { return }
            // Das getippte Zeichen samt Leerzeichen gehört nicht zum Inhalt.
            var weg = davor.count
            zeilen[index].laeufe = zeilen[index].laeufe.compactMap { lauf in
                guard weg > 0 else { return lauf }
                let n = min(weg, lauf.text.count)
                weg -= n
                var rest = lauf
                rest.text = String(lauf.text.dropFirst(n))
                return rest.text.isEmpty ? nil : rest
            }
            zeilen[index].liste = .init(ebene: 0, nummeriert: treffer.1 != nil)
            DispatchQueue.main.async { [weak self, weak textView] in
                guard let self, let textView else { return }
                self.ersetze(textView, durch: zeilen, cursorZeile: index, amEnde: false)
            }
        }

        /// Ersetzt den ganzen Text (mit Undo) und setzt den Cursor in die Zeile – ans Ende oder hinter die Marke.
        private func ersetze(_ textView: NSTextView, durch zeilen: [NotizenMarkdown.Zeile], cursorZeile: Int, amEnde: Bool,
                             versatz: Int = 0) {
            guard let speicher = textView.textStorage else { return }
            let neu = NotizenRichText.attributiert(zeilen)
            let alles = NSRange(location: 0, length: speicher.length)
            wandeltUm = true
            defer { wandeltUm = false }
            guard textView.shouldChangeText(in: alles, replacementString: neu.string) else { return }
            speicher.replaceCharacters(in: alles, with: neu)
            textView.didChangeText()
            let s = speicher.string as NSString
            let anfang = zeilenAnfang(s, cursorZeile)
            var ende = anfang
            while ende < s.length, s.character(at: ende) != 10 { ende += 1 }
            let zeilentext = s.substring(with: NSRange(location: anfang, length: ende - anfang))
            let marke = zeilentext.firstMatch(of: /^\t[^\t\n]*\t/).map { (String($0.0) as NSString).length } ?? 0
            textView.setSelectedRange(NSRange(location: amEnde ? ende : min(anfang + marke + versatz, ende), length: 0))
            var tippen = Self.grundattribute
            if speicher.length > 0 {
                tippen[.paragraphStyle] = speicher.attribute(.paragraphStyle, at: min(anfang, speicher.length - 1), effectiveRange: nil)
                    ?? NotizenRichText.stil(listen: [])
            }
            textView.typingAttributes = tippen
        }

        // MARK: Regieanweisungen

        /// Marken für [Pause] & Co.: nur Darstellung (vorübergehende Attribute), nicht Teil des Texts.
        func hebeRegieHervor(_ textView: NSTextView) {
            guard mitRegie, let layout = textView.layoutManager, let speicher = textView.textStorage else { return }
            let alles = NSRange(location: 0, length: speicher.length)
            layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: alles)
            for regie in NotizenMarkdown.regieanweisungen(in: speicher.string) where NSMaxRange(regie.bereich) <= speicher.length {
                layout.addTemporaryAttribute(.backgroundColor, value: NSColor.controlAccentColor.withAlphaComponent(0.2),
                                             forCharacterRange: regie.bereich)
            }
        }
    }
}
