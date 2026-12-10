import DevDeckCore
import SwiftUI

/// Dialog "Callout einfügen": choose the variant as a tile, enter text, below it a real preview in the Theme
/// of the deck. A label does not go into the text – the app puts the variant's symbol before it (ADR 0026).
/// Keyboard: ⌘1 to ⌘4 choose the variant, ⌘↩ inserts; ↩ starts a new line in the text or continues a list.
struct CalloutDialog: View {
    let deck: Deck
    let einfuegen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @AppStorage("letzteCalloutVariante") private var gewaehlt = CalloutVariante.info.rawValue
    @State private var text = ""

    private var variante: CalloutVariante { CalloutVariante(rawValue: gewaehlt) ?? .info }

    /// The same shapes as on the slide: circle with i, circle with checkmark, triangle, octagon.
    static func symbol(_ variante: CalloutVariante) -> String {
        switch variante {
        case .info: "info.circle"
        case .erfolg: "checkmark.circle"
        case .warnung: "exclamationmark.triangle"
        case .fehler: "exclamationmark.octagon"
        }
    }

    static func farbe(_ variante: CalloutVariante) -> Color {
        switch variante {
        case .info: .blue
        case .erfolg: .green
        case .warnung: .orange
        case .fehler: .red
        }
    }

    private var html: String { FolienElement.callout(variante, text: text, in: deck) }

    var body: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Callout einfügen").font(.title3.weight(.semibold))

            VStack(alignment: .leading, spacing: 8) {
                Text("Variante").font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    ForEach(Array(CalloutVariante.allCases.enumerated()), id: \.element) { index, v in
                        kachel(v, taste: Character(String(index + 1)))
                    }
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Text").font(.subheadline).foregroundStyle(.secondary)
                // The same editor as for the notes: bold, italic, lists; about three lines tall, then it scrolls.
                NotizenEditor(notizen: $text, kennung: "callout", platzhalter: "Text des Hinweises",
                              beschriftung: String(localized: "Text des Callouts"), mitRegie: false, rand: 0, fokussiert: true)
                    .frame(height: 112)
            }

            VStack(alignment: .leading, spacing: 8) {
                Text("Vorschau").font(.subheadline).foregroundStyle(.secondary)
                vorschau
            }

            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }
                    .keyboardShortcut(.cancelAction)
                // ↩ belongs to the editor (new line, continue list); insertion is done with ⌘↩.
                Button("Einfügen", action: einfuegenUndSchliessen)
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(24)
        .frame(width: 540)
    }

    private func einfuegenUndSchliessen() {
        einfuegen(html)
        schliessen()
    }

    /// A variant as a tile: colored symbol and name; the chosen one is outlined and lightly tinted.
    private func kachel(_ v: CalloutVariante, taste: Character) -> some View {
        let aktiv = v == variante
        return Button {
            gewaehlt = v.rawValue
            AccessibilityNotification.Announcement(String(localized: "\(v.name) ausgewählt")).post()
        } label: {
            VStack(spacing: 8) {
                Image(systemName: Self.symbol(v))
                    .font(.system(size: 24))
                    .foregroundStyle(Self.farbe(v))
                    .accessibilityHidden(true)
                Text(v.name)
                    .font(.callout)
                    .foregroundStyle(aktiv ? .primary : .secondary)
            }
            .frame(maxWidth: .infinity, minHeight: 78)
            .background(aktiv ? Color.accentColor.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10)
                .strokeBorder(aktiv ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: aktiv ? 2 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .keyboardShortcut(KeyEquivalent(taste), modifiers: .command)
        .help("\(v.name) (⌘\(String(taste)))")
        .accessibilityLabel(v.name)
        .accessibilityAddTraits(aktiv ? .isSelected : [])
    }

    /// The top strip of a slide with only this callout – in the deck's Theme, with the real stylesheet:
    /// strip or frame, shadow and symbol as on the slide.
    private var vorschau: some View {
        let folie = Slide(id: "callout-vorschau", html: #"<h2 class="visually-hidden">Callout</h2>"# + html)
        return ThemeVorschau(theme: deck.theme, slide: folie, medien: [:], rand: 0)
            .frame(height: 300, alignment: .top)
            .frame(height: 104, alignment: .top)
            .clipped()
            .clipShape(.rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Vorschau: \(variante.name), \(text.isEmpty ? String(localized: "Text des Hinweises") : NotizenRichText.text(aus: text).string)"))
    }
}
