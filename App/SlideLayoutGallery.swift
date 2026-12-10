import AppKit
import DevDeckCore
import SwiftUI

/// Choice of the Vorlage for a new slide: previews in the deck's Theme, with the name below. Every new slide has a title
/// and subtitle where the Vorlage provides one (ADR 0049). The previews look like in the Theme editor: slide with
/// hairline on a calm surface.
/// Keyboard: arrow keys and space/Enter, digits 1–7 select directly, Esc closes.
struct LayoutsGallery: View {
    let deck: Deck
    let select: (SlideLayout) -> Void

    @FocusState private var focus: SlideLayout?

    private let columns = Array(repeating: GridItem(.fixed(152), spacing: 10), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New Slide").font(.headline)
            LazyVGrid(columns: columns, alignment: .leading, spacing: 12) {
                ForEach(Array(SlideLayout.allCases.enumerated()), id: \.element) { index, layout in
                    LayoutsCard(layout: layout, number: index + 1, deck: deck) { select(layout) }
                        .focused($focus, equals: layout)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.04), in: .rect(cornerRadius: 10))
            Text("Digit 1–\(SlideLayout.allCases.count) selects directly · Arrow keys and Return · Esc closes")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .onAppear { focus = .empty }
        .onKeyPress(characters: .decimalDigits) { key in
            guard let digit = Int(key.characters), SlideLayout.allCases.indices.contains(digit - 1) else { return .ignored }
            select(SlideLayout.allCases[digit - 1])
            return .handled
        }
    }
}

private struct LayoutsCard: View {
    let layout: SlideLayout
    let number: Int
    let deck: Deck
    let select: () -> Void

    @Environment(\.isFocused) private var hasFocus

    private var preview: Slide {
        Slide(id: "layout", html: layout.html(in: deck), slideType: layout.slideType)
    }

    var body: some View {
        Button(action: select) {
            VStack(alignment: .leading, spacing: 5) {
                // As in the Theme editor: slide with rounded corners and hairline; the focus sits around it as a ring.
                ThemePreview(theme: deck.theme, slide: preview, media: [:], margin: 0, lowercase: true)
                    .allowsHitTesting(false)
                    .slidesFrame()
                    .overlay {
                        if hasFocus { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 2).padding(-2) }
                    }
                HStack {
                    Text(layout.name).font(.caption).lineLimit(1)
                    Spacer()
                    Text("\(number)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Layout \(layout.name)")
        .accessibilityHint("Creates a new slide from this layout")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { select() }
    }
}
