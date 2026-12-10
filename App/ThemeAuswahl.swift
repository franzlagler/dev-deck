import DevDeckCore
import SwiftUI

/// Theme-Auswahl in der Werkzeugleiste des Deck-Fensters: öffnet eine Galerie mit Vorschauen.
/// Bearbeitet wird nur in den Einstellungen.
struct ThemeMenue: View {
    @Binding var deck: Deck
    @State private var offen = false

    var body: some View {
        Button {
            offen.toggle()
        } label: {
            Label("Theme: \(deck.theme.anzeigename)", systemImage: "paintpalette")
        }
        .help("Theme: \(deck.theme.anzeigename)")
        .accessibilityLabel("Theme wählen, aktuell \(deck.theme.anzeigename)")
        .popover(isPresented: $offen, arrowEdge: .bottom) {
            ThemeGalerie(deck: $deck) { offen = false }
        }
    }
}

/// Galerie aller Bibliotheks-Themes als kleine Vorschau, darunter der Name.
struct ThemeGalerie: View {
    @Binding var deck: Deck
    let schliessen: () -> Void
    @State private var speicher = ThemeBibliothekSpeicher.shared
    @Environment(\.openWindow) private var oeffneFenster
    @Environment(\.themesVerwalten) private var themesVerwalten

    private var status: ThemeStatus { speicher.bibliothek.status(von: deck.theme) }

    /// Bibliotheks-Themes, dazu das Deck-Theme, falls es nicht in der Bibliothek ist.
    private var themes: [Theme] {
        speicher.bibliothek.alle + (status == .nichtInBibliothek ? [deck.theme] : [])
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Theme").font(.headline)
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 200), spacing: 16)], spacing: 16) {
                    ForEach(themes, id: \.kennung) { theme in
                        ThemeKarte(theme: theme, ausgewaehlt: theme.kennung == deck.theme.kennung,
                                   hinweis: hinweis(fuer: theme)) {
                            if let ausBibliothek = speicher.bibliothek.theme(theme.kennung) {
                                deck.theme = ausBibliothek
                            }
                        }
                    }
                }
                .padding(2)
            }
            .frame(maxHeight: 420)

            Divider()
            HStack {
                if case .updateVerfuegbar(let neu) = status {
                    Button("Theme-Update übernehmen") { deck.theme = neu }
                }
                if status == .nichtInBibliothek {
                    Button("In die Bibliothek übernehmen") {
                        let theme = deck.theme
                        speicher.aendere { $0.uebernimm(theme) }
                    }
                }
                Spacer()
                Button("Themes verwalten …") {
                    schliessen()
                    if let themesVerwalten { themesVerwalten() } else { oeffneFenster(id: ThemeVerwaltung.fensterID) }
                }
            }
        }
        .padding(16)
        .frame(width: 680)
    }

    private func hinweis(fuer theme: Theme) -> String? {
        guard theme.kennung == deck.theme.kennung else { return nil }
        switch status {
        case .aktuell: return nil
        case .updateVerfuegbar: return String(localized: "Update verfügbar")
        case .nichtInBibliothek: return String(localized: "Nicht in der Bibliothek")
        }
    }
}

/// Eine Karte der Galerie: Vorschau der Galeriefolie, darunter der Name.
struct ThemeKarte: View {
    let theme: Theme
    let ausgewaehlt: Bool
    let hinweis: String?
    let waehle: () -> Void

    var body: some View {
        Button(action: waehle) {
            VStack(alignment: .leading, spacing: 6) {
                ThemeVorschau(theme: theme, slide: Theme.galeriefolie, medien: [:], rand: 0, klein: true)
                    .allowsHitTesting(false)
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay {
                        RoundedRectangle(cornerRadius: 6)
                            .strokeBorder(ausgewaehlt ? Color.accentColor : Color.secondary.opacity(0.3),
                                          lineWidth: ausgewaehlt ? 3 : 1)
                    }
                HStack(spacing: 4) {
                    if ausgewaehlt {
                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.tint)
                    }
                    Text(theme.anzeigename).lineLimit(1)
                    Spacer()
                    if let hinweis {
                        Text(hinweis).font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Theme \(theme.anzeigename)")
        .accessibilityValue([ausgewaehlt ? "ausgewählt" : nil, hinweis].compactMap { $0 }.joined(separator: ", "))
        .accessibilityAddTraits(ausgewaehlt ? [.isButton, .isSelected] : .isButton)
    }
}

/// Schmaler Balken oben im Deck-Fenster, wenn mit dem Theme etwas zu tun ist.
struct ThemeHinweisBalken: View {
    @Binding var deck: Deck
    let kontrastBefunde: [Befund]
    @State private var speicher = ThemeBibliothekSpeicher.shared
    @Environment(\.openWindow) private var oeffneFenster
    @Environment(\.themesVerwalten) private var themesVerwalten

    var body: some View {
        let status = speicher.bibliothek.status(von: deck.theme)
        VStack(spacing: 0) {
            if case .updateVerfuegbar(let neu) = status {
                zeile(String(localized: "Für das Theme „\(deck.theme.anzeigename)“ ist ein Update verfügbar."),
                      symbol: "arrow.triangle.2.circlepath", knopf: String(localized: "Übernehmen")) { deck.theme = neu }
            }
            if status == .nichtInBibliothek {
                zeile(String(localized: "Das Theme „\(deck.theme.anzeigename)“ ist nicht in deiner Bibliothek."),
                      symbol: "questionmark.folder", knopf: String(localized: "In die Bibliothek übernehmen")) {
                    let theme = deck.theme
                    speicher.aendere { $0.uebernimm(theme) }
                }
            }
            if !kontrastBefunde.isEmpty {
                zeile(kontrastBefunde.count == 1 ? String(localized: "Das Theme hat ein Kontrastproblem.") : String(localized: "Das Theme hat \(kontrastBefunde.count) Kontrastprobleme."),
                      symbol: "exclamationmark.triangle.fill", knopf: String(localized: "In den Themes beheben")) {
                    if let themesVerwalten { themesVerwalten() } else { oeffneFenster(id: ThemeVerwaltung.fensterID) }
                }
                    .help(kontrastBefunde.map(\.meldung).joined(separator: "\n"))
            }
        }
    }

    private func zeile(_ text: String, symbol: String, knopf: String, aktion: @escaping () -> Void) -> some View {
        HStack {
            Label(text, systemImage: symbol)
                .symbolRenderingMode(.multicolor)
            Spacer()
            Button(knopf, action: aktion)
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(.bar)
        .overlay(alignment: .bottom) { Divider() }
        .accessibilityElement(children: .contain)
    }
}
