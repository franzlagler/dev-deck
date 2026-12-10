import DevDeckCore
import SwiftUI

/// Dialog "Callout einfügen": choose the variant as a tile, enter text, below it a real preview in the Theme
/// of the deck. A label does not go into the text – the app puts the variant's symbol before it (ADR 0026).
/// Keyboard: ⌘1 to ⌘4 choose the variant, ⌘↩ inserts; ↩ starts a new line in the text or continues a list.
struct CalloutDialog: View {
    let deck: Deck
    let insert: (String) -> Void
    @Environment(\.dismiss) private var close
    @AppStorage("lastCalloutVariant") private var selected = CalloutVariant.info.rawValue
    @State private var text = ""

    private var variant: CalloutVariant { CalloutVariant(rawValue: selected) ?? .info }

    /// The same shapes as on the slide: circle with i, circle with checkmark, triangle, octagon.
    static func symbol(_ variant: CalloutVariant) -> String {
        switch variant {
        case .info: "info.circle"
        case .success: "checkmark.circle"
        case .warning: "exclamationmark.triangle"
        case .error: "exclamationmark.octagon"
        }
    }

    static func color(_ variant: CalloutVariant) -> Color {
        switch variant {
        case .info: .blue
        case .success: .green
        case .warning: .orange
        case .error: .red
        }
    }

    private var html: String { SlidesElement.callout(variant, text: text, in: deck) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Callout einfügen").font(.title3.weight(.semibold))

            VStack(alignment: .leading, spacing: 8) {
                Text("Variante").font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(Array(CalloutVariant.allCases.enumerated()), id: \.element) { index, v in
                        tile(v, key: Character(String(index + 1)))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Text").font(.subheadline).foregroundStyle(.secondary)
                // The same editor as for the notes: bold, italic, lists; about three lines tall, then it scrolls.
                NotesEditor(notes: $text, identifier: "callout", placeholder: "Text des Hinweises",
                              label: String(localized: "Text des Callouts"), withDirection: false, margin: 0, focused: true)
                    .frame(height: 112)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Vorschau").font(.subheadline).foregroundStyle(.secondary)
                preview
            }

            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                // ↩ belongs to the editor (new line, continue list); insertion is done with ⌘↩.
                Button("Einfügen", action: insertAndClose)
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 540)
    }

    private func insertAndClose() {
        insert(html)
        close()
    }

    /// A variant as a tile: colored symbol and name; the chosen one is outlined and lightly tinted.
    private func tile(_ v: CalloutVariant, key: Character) -> some View {
        let active = v == variant
        return Button {
            selected = v.rawValue
            AccessibilityNotification.Announcement(String(localized: "\(v.name) ausgewählt")).post()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: Self.symbol(v))
                    .font(.system(size: 24))
                    .foregroundStyle(Self.color(v))
                    .accessibilityHidden(true)
                Text(v.name)
                    .font(.callout)
                    .foregroundStyle(active ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .background(active ? Color.accentColor.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .strokeBorder(active ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: active ? 2 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(key), modifiers: .command)
        .help("\(v.name) (⌘\(String(key)))")
        .accessibilityLabel(v.name)
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    /// The top strip of a slide with only this callout – in the deck's Theme, with the real stylesheet:
    /// strip or frame, shadow and symbol as on the slide.
    private var preview: some View {
        let slide = Slide(id: "callout-preview", html: #"<h2 class="visually-hidden">Callout</h2>"# + html)
        return ThemePreview(theme: deck.theme, slide: slide, media: [:], margin: 0)
            .frame(height: 300, alignment: .top)
            .frame(height: 104, alignment: .top)
            .clipped()
            .clipShape(.rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Vorschau: \(variant.name), \(text.isEmpty ? String(localized: "Text ofThe Hint") : NotesRichText.text(from: text).string)"))
    }
}
