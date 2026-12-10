import AppKit
import DevDeckCore
import SwiftUI

/// Choice of the Vorlage for a new slide: previews in the deck's Theme, with the name below. Every new slide has a title
/// and subtitle where the Vorlage provides one (ADR 0049). The previews look like in the Theme editor: slide with
/// hairline on a calm surface.
/// Keyboard: arrow keys and space/Enter, digits 1–7 select directly, Esc closes.
struct VorlagenGalerie: View {
    let deck: Deck
    let waehle: (Vorlage) -> Void

    @FocusState private var fokus: Vorlage?

    private let spalten = Array(repeating: GridItem(.fixed(152), spacing: 10), count: 3)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Neue Slide").font(.headline)
            LazyVGrid(columns: spalten, alignment: .leading, spacing: 12) {
                ForEach(Array(Vorlage.allCases.enumerated()), id: \.element) { index, vorlage in
                    VorlagenKarte(vorlage: vorlage, nummer: index + 1, deck: deck) { waehle(vorlage) }
                        .focused($fokus, equals: vorlage)
                }
            }
            .padding(10)
            .background(Color.primary.opacity(0.04), in: .rect(cornerRadius: 10))
            Text("Ziffer 1–\(Vorlage.allCases.count) wählt direkt · Pfeiltasten und Enter · Esc schließt")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(16)
        .onAppear { fokus = .leer }
        .onKeyPress(characters: .decimalDigits) { taste in
            guard let ziffer = Int(taste.characters), Vorlage.allCases.indices.contains(ziffer - 1) else { return .ignored }
            waehle(Vorlage.allCases[ziffer - 1])
            return .handled
        }
    }
}

private struct VorlagenKarte: View {
    let vorlage: Vorlage
    let nummer: Int
    let deck: Deck
    let waehle: () -> Void

    @Environment(\.isFocused) private var hatFokus

    private var vorschau: Slide {
        Slide(id: "vorlage", html: vorlage.html(in: deck), folienart: vorlage.folienart)
    }

    var body: some View {
        Button(action: waehle) {
            VStack(alignment: .leading, spacing: 5) {
                // As in the Theme editor: slide with rounded corners and hairline; the focus sits around it as a ring.
                ThemeVorschau(theme: deck.theme, slide: vorschau, medien: [:], rand: 0, klein: true)
                    .allowsHitTesting(false)
                    .folienRahmen()
                    .overlay {
                        if hatFokus { RoundedRectangle(cornerRadius: 7).strokeBorder(Color.accentColor, lineWidth: 2).padding(-2) }
                    }
                HStack {
                    Text(vorlage.name).font(.caption).lineLimit(1)
                    Spacer()
                    Text("\(nummer)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Vorlage \(vorlage.name)")
        .accessibilityHint("Legt eine neue Slide aus dieser Vorlage an")
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { waehle() }
    }
}
