import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Class suggestions in the HTML field, as in VS Code or Xcode: a floating list under the cursor with
/// name, group and below it the description of the highlighted class. The text field keeps focus;
/// arrow keys select, Return or Tab accepts, Esc closes, ⌥Esc opens manually.
@MainActor
@Observable
final class ClassesSuggestions {
    private(set) var entries: [ClassesEntry] = []
    var selection = 0
    @ObservationIgnored private var range = NSRange()
    @ObservationIgnored private var window: NSPanel?
    @ObservationIgnored private weak var textView: NSTextView?
    /// Opened with ⌥Esc: stays open even without a typed character until it closes.
    @ObservationIgnored private var openOfHand = false

    var visible: Bool { window?.isVisible == true && !entries.isEmpty }

    /// After an input: show matching classes at the cursor position or close the list.
    /// - Parameter vonHand: also without input (⌥Esc).
    func update(_ textView: NSTextView, ofHand: Bool = false) {
        let selectionInText = textView.selectedRange()
        guard selectionInText.length == 0,
              let v = Classes.suggestions(in: textView.string, cursor: selectionInText.location,
                                          automatically: !ofHand && !openOfHand) else { close(); return }
        let prefix = (textView.string as NSString).substring(with: v.range)
        // Already fully typed (or just accepted): suggest nothing more.
        let matching = v.entries.filter { $0.name != prefix }
        guard !matching.isEmpty else { close(); return }
        if ofHand { openOfHand = true }
        let new = matching.map(\.name) != entries.map(\.name)
        let wasVisible = visible
        entries = matching
        range = v.range
        self.textView = textView
        if new { selection = 0 }
        show(textView)
        if !wasVisible {
            announce(String(localized: "\(matching.count) suggestions. Arrow keys to choose, Return to accept, Esc to close."))
        }
        if new || !wasVisible { announceSelection() }
    }

    /// Keyboard while the list is open; `true` if the key is consumed.
    func handle(_ selector: Selector, in textView: NSTextView) -> Bool {
        if selector == #selector(NSTextView.complete(_:)) {
            update(textView, ofHand: true)
            return true
        }
        guard visible else { return false }
        switch selector {
        case #selector(NSResponder.moveDown(_:)):
            selection = (selection + 1) % entries.count
            announceSelection()
        case #selector(NSResponder.moveUp(_:)):
            selection = (selection - 1 + entries.count) % entries.count
            announceSelection()
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertTab(_:)):
            apply(selection)
        case #selector(NSResponder.cancelOperation(_:)):
            close()
        default:
            return false
        }
        return true
    }

    /// Replaces the typed word with the class – via the text view so that undo and VoiceOver are right.
    func apply(_ index: Int) {
        guard let textView, entries.indices.contains(index), NSMaxRange(range) <= (textView.string as NSString).length else { return }
        let name = entries[index].name
        close()
        guard textView.shouldChangeText(in: range, replacementString: name) else { return }
        textView.textStorage?.replaceCharacters(in: range, with: NSAttributedString(string: name, attributes: textView.typingAttributes))
        textView.didChangeText()
        textView.setSelectedRange(NSRange(location: range.location + (name as NSString).length, length: 0))
        textView.window?.makeFirstResponder(textView)
        announce(String(localized: "\(name) inserted"))
    }

    func close() {
        openOfHand = false
        guard let window, window.isVisible else { return }
        window.parent?.removeChildWindow(window)
        window.orderOut(nil)
    }

    // MARK: Window

    private func show(_ textView: NSTextView) {
        guard let parentWindow = textView.window else { return }
        let panel = window ?? buildWindow()
        let size = panel.contentView?.fittingSize ?? NSSize(width: 320, height: 200)
        // Below the start of the typed word; if it does not fit, above.
        let cursor = textView.firstRect(forCharacterRange: NSRange(location: range.location, length: 0), actualRange: nil)
        var origin = NSPoint(x: cursor.minX - 6, y: cursor.minY - size.height - 4)
        if let screen = parentWindow.screen?.visibleFrame {
            if origin.y < screen.minY { origin.y = cursor.maxY + 4 }
            origin.x = min(max(origin.x, screen.minX), screen.maxX - size.width)
        }
        panel.setFrame(NSRect(origin: origin, size: size), display: true)
        if panel.parent == nil { parentWindow.addChildWindow(panel, ordered: .above) }
        panel.orderFront(nil)
    }

    private func buildWindow() -> NSPanel {
        let panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 320, height: 200),
                            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.hidesOnDeactivate = true
        panel.becomesKeyOnlyIfNeeded = true
        let content = NSHostingView(rootView: SuggestionList(model: self))
        content.sizingOptions = [.intrinsicContentSize]
        panel.contentView = content
        window = panel
        return panel
    }

    // MARK: VoiceOver

    private func announceSelection() {
        guard entries.indices.contains(selection) else { return }
        let e = entries[selection]
        announce("\(e.name), \(e.group). \(e.description)")
    }

    private func announce(_ text: String) {
        guard let target = textView ?? NSApp.mainWindow else { return }
        NSAccessibility.post(element: target, notification: .announcementRequested,
                             userInfo: [.announcement: text, .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }
}

/// The list itself: at most seven rows, below it the description of the highlighted class.
private struct SuggestionList: View {
    let model: ClassesSuggestions

    var body: some View {
        VStack(spacing: 0) {
            ScrollViewReader { reader in
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(model.entries.enumerated()), id: \.element.name) { index, entry in
                            line(entry, active: index == model.selection)
                                .id(entry.name)
                                .contentShape(.rect)
                                .onTapGesture { model.apply(index) }
                        }
                    }
                    .padding(4)
                }
                .frame(height: CGFloat(min(model.entries.count, 7)) * 26 + 8)
                .onChange(of: model.selection) { _, new in
                    if model.entries.indices.contains(new) { reader.scrollTo(model.entries[new].name) }
                }
            }
            if model.entries.indices.contains(model.selection) {
                Divider()
                Text(model.entries[model.selection].description)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
            }
            Divider()
            Button {
                model.close()
                ClassesReference.open?()
            } label: {
                Label("All classes…", systemImage: "book")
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
        // The announcement is handled by the model; the list itself gets no focus.
        .accessibilityHidden(true)
    }

    private func line(_ entry: ClassesEntry, active: Bool) -> some View {
        HStack(spacing: 8) {
            // The same symbol as the Token group in the Theme editor.
            Image(systemName: ThemeEditor.symbol(entry.tokenGroup))
                .font(.system(size: 10, weight: .semibold))
                .frame(width: 18, height: 18)
                .background(active ? Color.white.opacity(0.25) : Color.accentColor.opacity(0.15), in: .rect(cornerRadius: 4))
            Text(entry.name).font(.body.monospaced())
            Spacer(minLength: 8)
            Text(entry.group).font(.caption)
                .foregroundStyle(active ? Color.white.opacity(0.85) : Color.secondary)
        }
        .foregroundStyle(active ? Color.white : Color.primary)
        .padding(.horizontal, 8)
        .frame(height: 26)
        .background(active ? Color.accentColor : .clear, in: .rect(cornerRadius: 5))
    }
}
