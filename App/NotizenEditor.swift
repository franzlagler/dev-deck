import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Speaker Notes in the inspector, as in Keynote: formatted text without visible Markdown characters, with a narrow
/// toolbar (bold, italic, list, numbered list). "- " or "1. " at the start of a line becomes a real list,
/// Return continues it, Tab indents. Markdown is still what gets stored (agent, presenter view, export).
struct NotesEditor: View {
    @Binding var notes: String
    /// Identifier of the slide, to detect a change.
    let identifier: String
    /// Hint in the empty field.
    var placeholder: LocalizedStringKey = "Notizen für den Vortrag – nur in der Presenter-Ansicht sichtbar."
    /// Name of the field for VoiceOver.
    var label = String(localized: "Speaker Notes, nur für den Vortragenden")
    /// Highlight stage directions like [Pause] – only in notes, not e.g. in the text of a callout.
    var withDirection = true
    /// Padding around the editor; 12 in the inspector, 0 in dialogs.
    var margin: CGFloat = 12
    /// Ready for typing right away on opening (e.g. in the callout dialog).
    var focused = false
    @State private var controls = NotesControls()

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 2) {
                button("Fett (⌘B)", "bold") { controls.feature(.bold) }
                button("Kursiv (⌘I)", "italic") { controls.feature(.italic) }
                Divider().frame(height: 16).padding(.horizontal, 4)
                button("Liste", "list.bullet") { controls.list(numbered: false) }
                button("Nummerierte Liste", "list.number") { controls.list(numbered: true) }
                Spacer()
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            Divider()
            NotesTextField(text: $notes, identifier: identifier, controls: controls, label: label,
                            withDirection: withDirection, focused: focused)
                .overlay(alignment: .topLeading) {
                    if notes.isEmpty {
                        Text(placeholder)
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
        .padding(margin)
    }

    private func button(_ name: LocalizedStringResource, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).frame(width: 26, height: 22)
        }
        .buttonStyle(.borderless)
        .help(String(localized: name))
        .accessibilityLabel(String(localized: name))
    }
}

enum FontFeature { case bold, italic }

/// Connects the toolbar to the text field.
@MainActor
@Observable
final class NotesControls {
    @ObservationIgnored weak var textView: NSTextView?
    @ObservationIgnored weak var coordinator: NotesTextField.Coordinator?

    func feature(_ m: FontFeature) {
        guard let textView, let coordinator else { return }
        coordinator.toggle(m, in: textView)
        textView.window?.makeFirstResponder(textView)
    }

    func list(numbered: Bool) {
        guard let textView, let coordinator else { return }
        coordinator.toggleList(numbered: numbered, in: textView)
        textView.window?.makeFirstResponder(textView)
    }
}

/// Text field: ⌘B and ⌘I while it has focus; paste only as plain text (formatting comes from the toolbar).
final class NotesTextView: NSTextView {
    var keyboardShortcut: ((String) -> Bool)?

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard window?.firstResponder === self,
              event.modifierFlags.intersection(.deviceIndependentFlagsMask) == .command,
              let character = event.charactersIgnoringModifiers?.lowercased(),
              keyboardShortcut?(character) == true else { return super.performKeyEquivalent(with: event) }
        return true
    }

    override var readablePasteboardTypes: [NSPasteboard.PasteboardType] { [.string] }
}

struct NotesTextField: NSViewRepresentable {
    @Binding var text: String
    let identifier: String
    let controls: NotesControls
    var label = String(localized: "Speaker Notes, nur für den Vortragenden")
    var withDirection = true
    var focused = false

    func makeCoordinator() -> Coordinator { Coordinator(text: $text, identifier: identifier, withDirection: withDirection) }

    func makeNSView(context: Context) -> NSScrollView {
        let scrollView = NSScrollView()
        scrollView.hasVerticalScroller = true
        scrollView.drawsBackground = false
        let textView = NotesTextView(frame: NSRect(origin: .zero, size: scrollView.contentSize))
        _ = textView.layoutManager // TextKit 1: lists with a marker in the text as in TextEdit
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
        textView.typingAttributes = Coordinator.baseAttributes
        textView.setAccessibilityLabel(label)
        textView.setAccessibilityHelp(withDirection
            ? String(localized: "⌘B fett, ⌘I kursiv. „- “ oder „1. “ am Zeilenanfang beginnt eine Liste, Return setzt sie fort, Tab rückt ein. Regieanweisungen wie [Pause] in eckigen Klammern.")
            : String(localized: "⌘B fett, ⌘I kursiv. „- “ oder „1. “ am Zeilenanfang beginnt eine Liste, Return setzt sie fort, Tab rückt ein."))
        textView.textStorage?.setAttributedString(NotesRichText.text(from: text))
        textView.keyboardShortcut = { [weak coordinator = context.coordinator, weak textView] character in
            guard let coordinator, let textView else { return false }
            switch character {
            case "b": coordinator.toggle(.bold, in: textView)
            case "i": coordinator.toggle(.italic, in: textView)
            default: return false
            }
            return true
        }
        scrollView.documentView = textView
        context.coordinator.highlightDirectionHighlight(textView)
        controls.textView = textView
        controls.coordinator = context.coordinator
        if focused {
            DispatchQueue.main.async { [weak textView] in textView?.window?.makeFirstResponder(textView) }
        }
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let otherSlide = context.coordinator.identifier != identifier
        context.coordinator.text = $text
        context.coordinator.identifier = identifier
        guard let textView = scrollView.documentView as? NSTextView, let storage = textView.textStorage else { return }
        controls.textView = textView
        controls.coordinator = context.coordinator
        if otherSlide {
            textView.undoManager?.removeAllActions(withTarget: textView)
            textView.undoManager?.removeAllActions(withTarget: storage)
        }
        guard otherSlide || !NotesRichText.equal(storage, text) else { return }
        // Different slide or change from outside (e.g. by the agent).
        let selection = textView.selectedRange()
        storage.setAttributedString(NotesRichText.text(from: text))
        textView.setSelectedRange(NSRange(location: otherSlide ? 0 : min(selection.location, storage.length), length: 0))
        textView.typingAttributes = Coordinator.baseAttributes
        context.coordinator.highlightDirectionHighlight(textView)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var identifier: String
        let withDirection: Bool
        private var convertsFor = false

        static var baseAttributes: [NSAttributedString.Key: Any] {
            [.font: NotesRichText.reason, .foregroundColor: NSColor.textColor, .paragraphStyle: NotesRichText.style(listen: [])]
        }

        init(text: Binding<String>, identifier: String, withDirection: Bool = true) {
            self.text = text
            self.identifier = identifier
            self.withDirection = withDirection
        }

        /// Handle Tab and Shift-Tab in lists ourselves – otherwise the text view picks its own characters (⁃).
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            let deeper: Int
            switch selector {
            case #selector(NSResponder.insertTab(_:)): deeper = 1
            case #selector(NSResponder.insertBacktab(_:)): deeper = -1
            default: return false
            }
            return moveLayer(for: deeper, in: textView)
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView, let storage = textView.textStorage else { return }
            text.wrappedValue = NotesRichText.markdown(from: storage)
            highlightDirectionHighlight(textView)
            if !convertsFor { detectList(in: textView) }
        }

        // MARK: Font

        /// Turn bold or italic on or off for the selection; without a selection, for what is typed next.
        func toggle(_ feature: FontFeature, in textView: NSTextView) {
            guard let storage = textView.textStorage else { return }
            let selection = textView.selectedRange()
            func has(_ font: NSFont) -> Bool {
                let m = NSFontManager.shared.traits(of: font)
                return switch feature {
                case .bold: m.contains(.boldFontMask)
                case .italic: m.contains(.italicFontMask)
                }
            }
            func switched(_ font: NSFont, an: Bool) -> NSFont {
                let m = NSFontManager.shared.traits(of: font)
                let bold = feature == .bold ? an : m.contains(.boldFontMask)
                let italic = feature == .italic ? an : m.contains(.italicFontMask)
                return NotesRichText.font(bold: bold, italic: italic)
            }
            guard selection.length > 0 else {
                let font = textView.typingAttributes[.font] as? NSFont ?? NotesRichText.reason
                textView.typingAttributes[.font] = switched(font, an: !has(font))
                return
            }
            var all = true
            storage.enumerateAttribute(.font, in: selection) { value, _, stop in
                if !has(value as? NSFont ?? NotesRichText.reason) { all = false; stop.pointee = true }
            }
            guard textView.shouldChangeText(in: selection, replacementString: nil) else { return }
            storage.beginEditing()
            storage.enumerateAttribute(.font, in: selection) { value, part, _ in
                storage.addAttribute(.font, value: switched(value as? NSFont ?? NotesRichText.reason, an: !all), range: part)
            }
            storage.endEditing()
            textView.didChangeText()
            textView.setSelectedRange(selection)
        }

        // MARK: Lists

        /// Line in which a position lies (counted by line breaks).
        private func linesIndex(_ s: NSString, _ place: Int) -> Int {
            s.substring(to: min(place, s.length)).reduce(0) { $1 == "\n" ? $0 + 1 : $0 }
        }

        /// Start of line `index` in the text.
        private func linesStart(_ s: NSString, _ index: Int) -> Int {
            var place = 0, line = 0
            while line < index, place < s.length {
                if s.character(at: place) == 10 { line += 1 }
                place += 1
            }
            return place
        }

        /// Turn the list on or off for the touched lines.
        func toggleList(numbered: Bool, in textView: NSTextView) {
            guard let storage = textView.textStorage else { return }
            var lines = NotesRichText.lines(from: storage)
            let s = storage.string as NSString
            let selection = textView.selectedRange()
            let of = min(linesIndex(s, selection.location), lines.count - 1)
            let to = min(linesIndex(s, max(selection.location, NSMaxRange(selection) - (selection.length > 0 ? 1 : 0))), lines.count - 1)
            guard of <= to, lines.indices.contains(of) else { return }
            let remove = lines[of...to].allSatisfy { $0.list?.numbered == numbered }
            for i in of...to {
                lines[i].list = remove ? nil : .init(layer: lines[i].list?.layer ?? 0, numbered: numbered)
            }
            replace(textView, through: lines, cursorLine: to, atEnd: true)
        }

        /// List items of the selection one level deeper or higher; `false` if the line is not a list item.
        private func moveLayer(`for` deeper: Int, in textView: NSTextView) -> Bool {
            guard let storage = textView.textStorage else { return false }
            var lines = NotesRichText.lines(from: storage)
            let s = storage.string as NSString
            let selection = textView.selectedRange()
            let of = min(linesIndex(s, selection.location), lines.count - 1)
            let to = min(linesIndex(s, max(selection.location, NSMaxRange(selection) - (selection.length > 0 ? 1 : 0))), lines.count - 1)
            guard of <= to, lines.indices.contains(of), lines[of...to].allSatisfy({ $0.list != nil }) else { return false }
            // Sub-item only under an item; not upward beyond the first level.
            if deeper > 0, of == 0 || lines[of - 1].list == nil { return true }
            if deeper < 0, lines[of...to].allSatisfy({ $0.list?.layer == 0 }) { return true }
            // Cursor stays at its place in the content.
            let start = linesStart(s, of)
            var end = start
            while end < s.length, s.character(at: end) != 10 { end += 1 }
            let mark = s.substring(with: NSRange(location: start, length: end - start))
                .firstMatch(of: /^\t[^\t\n]*\t/).map { (String($0.0) as NSString).length } ?? 0
            let offset = max(0, selection.location - start - mark)
            for i in of...to {
                if let point = lines[i].list {
                    lines[i].list = .init(layer: max(0, point.layer + deeper), numbered: point.numbered)
                }
            }
            replace(textView, through: lines, cursorLine: of, atEnd: false, offset: offset)
            return true
        }

        /// "- ", "* " or "1. " typed at the start of a line: the line becomes a list.
        private func detectList(in textView: NSTextView) {
            guard let storage = textView.textStorage, storage.length > 0 else { return }
            let s = storage.string as NSString
            let cursor = textView.selectedRange().location
            guard cursor > 0, cursor <= s.length else { return }
            let line = s.lineRange(for: NSRange(location: cursor - 1, length: 0))
            guard cursor >= line.location else { return }
            let before = s.substring(with: NSRange(location: line.location, length: cursor - line.location))
            guard let hits = before.wholeMatch(of: #/(?:[-*]|(\d+)\.) /#) else { return }
            if let style = storage.attribute(.paragraphStyle, at: line.location, effectiveRange: nil) as? NSParagraphStyle,
               !style.textLists.isEmpty { return }
            var lines = NotesRichText.lines(from: storage)
            let index = linesIndex(s, line.location)
            guard lines.indices.contains(index) else { return }
            // The typed character together with the space is not part of the content.
            var out = before.count
            lines[index].runs = lines[index].runs.compactMap { run in
                guard out > 0 else { return run }
                let n = min(out, run.text.count)
                out -= n
                var rest = run
                rest.text = String(run.text.dropFirst(n))
                return rest.text.isEmpty ? nil : rest
            }
            lines[index].list = .init(layer: 0, numbered: hits.1 != nil)
            DispatchQueue.main.async { [weak self, weak textView] in
                guard let self, let textView else { return }
                self.replace(textView, through: lines, cursorLine: index, atEnd: false)
            }
        }

        /// Replaces the whole text (with undo) and puts the cursor in the line – at the end or after the marker.
        private func replace(_ textView: NSTextView, through lines: [NotesMarkdown.Line], cursorLine: Int, atEnd: Bool,
                             offset: Int = 0) {
            guard let storage = textView.textStorage else { return }
            let new = NotesRichText.attributed(lines)
            let all = NSRange(location: 0, length: storage.length)
            convertsFor = true
            defer { convertsFor = false }
            guard textView.shouldChangeText(in: all, replacementString: new.string) else { return }
            storage.replaceCharacters(in: all, with: new)
            textView.didChangeText()
            let s = storage.string as NSString
            let start = linesStart(s, cursorLine)
            var end = start
            while end < s.length, s.character(at: end) != 10 { end += 1 }
            let lineText = s.substring(with: NSRange(location: start, length: end - start))
            let mark = lineText.firstMatch(of: /^\t[^\t\n]*\t/).map { (String($0.0) as NSString).length } ?? 0
            textView.setSelectedRange(NSRange(location: atEnd ? end : min(start + mark + offset, end), length: 0))
            var type = Self.baseAttributes
            if storage.length > 0 {
                type[.paragraphStyle] = storage.attribute(.paragraphStyle, at: min(start, storage.length - 1), effectiveRange: nil)
                    ?? NotesRichText.style(listen: [])
            }
            textView.typingAttributes = type
        }

        // MARK: Stage directions

        /// Markers for [Pause] & co.: presentation only (temporary attributes), not part of the text.
        func highlightDirectionHighlight(_ textView: NSTextView) {
            guard withDirection, let layout = textView.layoutManager, let storage = textView.textStorage else { return }
            let all = NSRange(location: 0, length: storage.length)
            layout.removeTemporaryAttribute(.backgroundColor, forCharacterRange: all)
            for direction in NotesMarkdown.stageDirections(in: storage.string) where NSMaxRange(direction.range) <= storage.length {
                layout.addTemporaryAttribute(.backgroundColor, value: NSColor.controlAccentColor.withAlphaComponent(0.2),
                                             forCharacterRange: direction.range)
            }
        }
    }
}
