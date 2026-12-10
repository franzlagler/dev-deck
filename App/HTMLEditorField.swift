import DevDeckCore
import AppKit
import SwiftUI

/// Native text field for a slide's HTML, with syntax highlighting in its own Xcode-like colors
/// for light and dark – independent of the deck Theme. Undo, search and VoiceOver remain those of the system.
struct HTMLEditorField: NSViewRepresentable {
    @Binding var text: String
    /// Identifier of the edited content (e.g. slide ID), to detect a change.
    let identifier: String
    /// Remembers the cursor position per slide and sets it after an element is inserted.
    var editor: EditorState?
    @AppStorage(Setting.editorFontSize) private var fontSize = 13.0

    func makeCoordinator() -> Coordinator { Coordinator(text: $text, identifier: identifier, editor: editor) }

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
        context.coordinator.size = fontSize
        textView.font = EditorColors.font(fontSize)
        textView.textColor = .textColor
        textView.backgroundColor = .textBackgroundColor
        textView.textContainerInset = NSSize(width: 6, height: 8)
        textView.typingAttributes = EditorColors.baseAttributes(fontSize)
        textView.setAccessibilityLabel(String(localized: "HTML of the slide"))
        textView.setAccessibilityHelp(String(localized: "Tab indents, Shift-Tab outdents. Control-Tab leaves the field."))
        textView.string = text
        context.coordinator.color(textView)
        return scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        // SwiftUI keeps using the same text field when the slide changes – the binding has to move along,
        // otherwise input ends up in the previously shown slide.
        let otherSlide = context.coordinator.identifier != identifier
        context.coordinator.text = $text
        context.coordinator.identifier = identifier
        context.coordinator.editor = editor
        guard let textView = scrollView.documentView as? NSTextView else { return }
        defer { context.coordinator.fulfillRequest(textView) }
        if context.coordinator.size != fontSize {
            context.coordinator.size = fontSize
            textView.font = EditorColors.font(fontSize)
            textView.typingAttributes = EditorColors.baseAttributes(fontSize)
            context.coordinator.color(textView)
        }
        if otherSlide {
            // The field's undo belongs to the previous slide.
            textView.undoManager?.removeAllActions(withTarget: textView)
            if let storage = textView.textStorage { textView.undoManager?.removeAllActions(withTarget: storage) }
        }
        guard textView.string != text else { return }
        // Different slide or change from outside (e.g. by the agent): replace text, keep the selection if possible.
        let selection = textView.selectedRange()
        textView.string = text
        let length = (text as NSString).length
        textView.setSelectedRange(NSRange(location: otherSlide ? 0 : min(selection.location, length), length: 0))
        context.coordinator.color(textView)
    }

    @MainActor
    final class Coordinator: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        var identifier: String
        var editor: EditorState?
        var size = 13.0

        init(text: Binding<String>, identifier: String, editor: EditorState?) {
            self.text = text
            self.identifier = identifier
            self.editor = editor
        }

        /// Only cursor movements by the user count – not the setting on slide change.
        /// Class suggestions in `class="…"`, as in VS Code or Xcode.
        let suggestions = ClassesSuggestions()

        func textDidEndEditing(_ notification: Notification) {
            suggestions.close()
        }

        func textViewDidChangeSelection(_ notification: Notification) {
            // If the cursor leaves the attribute, the list closes; otherwise it adapts.
            if suggestions.visible, let textView = notification.object as? NSTextView { suggestions.update(textView) }
            guard let textView = notification.object as? NSTextView,
                  textView.window?.firstResponder === textView else { return }
            editor?.cursor[identifier] = textView.selectedRange().location
        }

        /// "Indent HTML": the whole text as one edit so that undo, cursor and VoiceOver are right.
        private func advanceA(_ textView: NSTextView) {
            guard editor?.indentRequest == identifier, textView.string == text.wrappedValue else { return }
            editor?.indentRequest = nil
            let alt = textView.string
            let new = HTMLFormat.indent(alt)
            guard new != alt else {
                AccessibilityNotification.Announcement(String(localized: "The HTML is already indented")).post()
                return
            }
            let place = textView.selectedRange().location
            let line = (alt as NSString).substring(to: min(place, (alt as NSString).length)).components(separatedBy: "\n").count - 1
            turn(Indentation.Editing(range: NSRange(location: 0, length: (alt as NSString).length), replacement: new,
                                          selection: NSRange(location: Self.start(of: line, in: new), length: 0)), an: textView)
            AccessibilityNotification.Announcement(String(localized: "HTML indented")).post()
        }

        /// Position of the start of line `zeile` (zero-based) so that the cursor stays in the line.
        private static func start(of line: Int, in text: String) -> Int {
            var position = 0
            for (index, part) in (text as NSString).components(separatedBy: "\n").enumerated() {
                if index == line { return position + (part as NSString).length - (part.drop { $0 == " " }.description as NSString).length }
                position += (part as NSString).length + 1
            }
            return (text as NSString).length
        }

        /// After insertion: cursor after the element, focus the field, scroll there.
        func fulfillRequest(_ textView: NSTextView) {
            advanceA(textView)
            guard let request = editor?.request, request.slideID == identifier,
                  textView.string == text.wrappedValue else { return }
            editor?.request = nil
            let place = NSRange(location: min(request.cursor, (textView.string as NSString).length), length: 0)
            DispatchQueue.main.async {
                textView.window?.makeFirstResponder(textView)
                textView.setSelectedRange(place)
                textView.scrollRangeToVisible(place)
            }
        }

        // MARK: Indentation (two spaces per level)

        /// Return, Tab and Shift-Tab indent and outdent respectively. Ctrl-Tab leaves the field as usual.
        func textView(_ textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            // Open suggestion list first: arrows, Return, Tab, Esc; ⌥Esc opens it.
            if suggestions.handle(selector, in: textView) { return true }
            let text = textView.string, selection = textView.selectedRange()
            let editing: Indentation.Editing? = switch selector {
            case #selector(NSResponder.insertNewline(_:)): Indentation.lineBreak(in: text, selection: selection)
            case #selector(NSResponder.insertTab(_:)): Indentation.indent(in: text, selection: selection)
            case #selector(NSResponder.insertBacktab(_:)): Indentation.outdent(in: text, selection: selection)
            default: nil
            }
            guard let editing else {
                // Tab on empty lines: do nothing. Shift-Tab without indentation moves to the previous
                // control as usual – so there is a second way out of the field besides Ctrl-Tab.
                return selector == #selector(NSResponder.insertTab(_:))
            }
            turn(editing, an: textView)
            return true
        }

        /// `</` at the start of a line outdents the closing tag by one level.
        func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString replacement: String?) -> Bool {
            guard !appliesAn, let replacement,
                  let editing = Indentation.input(replacement, in: textView.string, selection: range) else { return true }
            turn(editing, an: textView)
            return false
        }

        private var appliesAn = false

        /// Undoable as one step, with notification to VoiceOver and the binding.
        private func turn(_ b: Indentation.Editing, an textView: NSTextView) {
            appliesAn = true
            defer { appliesAn = false }
            guard textView.shouldChangeText(in: b.range, replacementString: b.replacement) else { return }
            textView.textStorage?.replaceCharacters(in: b.range, with: NSAttributedString(string: b.replacement, attributes: textView.typingAttributes))
            textView.didChangeText()
            textView.setSelectedRange(b.selection)
            textView.scrollRangeToVisible(b.selection)
        }

        func textDidChange(_ notification: Notification) {
            guard let textView = notification.object as? NSTextView else { return }
            text.wrappedValue = textView.string
            color(textView)
            if !appliesAn, Setting.classSuggestionsAn { suggestions.update(textView) }
        }

        func color(_ textView: NSTextView) {
            guard let storage = textView.textStorage else { return }
            let total = NSRange(location: 0, length: storage.length)
            // Tolerant parsing: also recognizes half-finished tags while typing.
            let ranges = HTMLEditorDecomposition.ranges(for: storage.string)
            storage.beginEditing()
            storage.setAttributes(EditorColors.baseAttributes(size), range: total)
            for range in ranges where NSMaxRange(range.range) <= storage.length {
                if let color = EditorColors.color(for: range.className) {
                    storage.addAttribute(.foregroundColor, value: color, range: range.range)
                }
                if EditorColors.italic.contains(range.className) {
                    storage.addAttribute(.font, value: EditorColors.italicFont(size), range: range.range)
                }
            }
            storage.endEditing()
        }
    }
}

/// Fixed editor colors in the style of Xcode, each for light, dark and increased contrast.
/// All colors reach at least 4.5 : 1 on the editor background.
@MainActor
enum EditorColors {
    /// Font size from the settings (Editor ▸ Font size).
    static func font(_ size: Double) -> NSFont {
        NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
    }

    static func italicFont(_ size: Double) -> NSFont {
        NSFontManager.shared.convert(font(size), toHaveTrait: .italicFontMask)
    }

    static func baseAttributes(_ size: Double) -> [NSAttributedString.Key: Any] {
        [.font: font(size), .foregroundColor: NSColor.textColor]
    }

    static let italic: Set<String> = ["hljs-comment"]

    /// light, dark, light with increased contrast, dark with increased contrast
    private static let palettes: [String: (UInt32, UInt32, UInt32, UInt32)] = [
        "name": (0x9b2393, 0xfc5fa3, 0x7a1a73, 0xff8ac0),       // Tag names, keywords
        "attr": (0x0f68a0, 0x67b7d1, 0x0a4f7a, 0x92d4ea),       // Attributes, properties
        "string": (0xc41a16, 0xfc6a5d, 0x9a1411, 0xff9a90),     // Attribute values, text
        "number": (0x1c00cf, 0xd0bf69, 0x150099, 0xe6d78e),     // Numbers, entities
        "comment": (0x5d6c79, 0x8d9ba7, 0x45515c, 0xb2bec8),    // Comments
        "brackets": (0x6c6c70, 0x9a9aa0, 0x4f4f54, 0xc0c0c6),       // angle brackets, doctype
    ]

    private static let mapping: [String: String] = [
        "hljs-name": "name", "hljs-keyword": "name", "hljs-selector-tag": "name", "hljs-built_in": "name",
        "hljs-attr": "attr", "hljs-attribute": "attr", "hljs-property": "attr", "hljs-selector-class": "attr",
        "hljs-title": "attr", "hljs-type": "attr",
        "hljs-string": "string", "hljs-regexp": "string",
        "hljs-variable": "attr", "hljs-selector-id": "attr", "hljs-selector-pseudo": "name",
        "hljs-number": "number", "hljs-symbol": "number", "hljs-literal": "number",
        "hljs-comment": "comment",
        "hljs-tag": "brackets", "hljs-meta": "brackets",
    ]

    static func color(`for` className: String) -> NSColor? {
        guard let key = mapping[className], let p = palettes[key] else { return nil }
        return NSColor(name: nil) { appearance in
            let value: UInt32
            switch appearance.bestMatch(from: [.aqua, .darkAqua, .accessibilityHighContrastAqua, .accessibilityHighContrastDarkAqua]) {
            case .darkAqua?: value = p.1
            case .accessibilityHighContrastAqua?: value = p.2
            case .accessibilityHighContrastDarkAqua?: value = p.3
            default: value = p.0
            }
            return NSColor(srgbRed: CGFloat((value >> 16) & 0xff) / 255, green: CGFloat((value >> 8) & 0xff) / 255,
                           blue: CGFloat(value & 0xff) / 255, alpha: 1)
        }
    }
}
