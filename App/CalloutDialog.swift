import DevDeckCore
import SwiftUI

/// Dialog „Callout einfügen“: Variante als Kachel wählen, Text eingeben, darunter eine echte Vorschau im Theme
/// des Decks. Eine Bezeichnung kommt nicht in den Text – die App setzt das Symbol der Variante davor (ADR 0026).
/// Tastatur: ⌘1 bis ⌘4 wählen die Variante, ⌘↩ fügt ein; ↩ beginnt im Text eine neue Zeile oder setzt eine Liste fort.
struct CalloutDialog: View {
    let deck: Deck
    let einfuegen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @AppStorage("letzteCalloutVariante") private var gewaehlt = CalloutVariante.info.rawValue
    @State private var text = ""

    private var variante: CalloutVariante { CalloutVariante(rawValue: gewaehlt) ?? .info }

    /// Dieselben Formen wie auf der Folie: Kreis mit i, Kreis mit Haken, Dreieck, Achteck.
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
                // Derselbe Editor wie für die Notizen: fett, kursiv, Listen; etwa drei Zeilen hoch, dann scrollt er.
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
                // ↩ gehört dem Editor (neue Zeile, Liste fortsetzen); eingefügt wird mit ⌘↩.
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

    /// Eine Variante als Kachel: farbiges Symbol und Name; die gewählte ist umrandet und leicht getönt.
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

    /// Der obere Streifen einer Folie mit nur diesem Callout – im Theme des Decks, mit dem echten Stylesheet:
    /// Streifen oder Rahmen, Schatten und Symbol wie auf der Folie.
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
