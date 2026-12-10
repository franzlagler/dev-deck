import DevDeckCore
import AppKit
import SwiftUI


/// Öffnet die Theme-Bibliothek: im Deck-Fenster als Modal, ohne Deck als eigenes Fenster.
struct ThemesVerwaltenAktion {
    let ausfuehren: () -> Void
    func callAsFunction() { ausfuehren() }
}

extension EnvironmentValues {
    @Entry var themesVerwalten: ThemesVerwaltenAktion? = nil
}

/// Die Theme-Bibliothek. Im Deck-Fenster ein schwebendes Modal fester Größe – fast die ganze
/// Höhe, aber deutlich schmaler; ohne offenes Deck ein gewöhnliches Fenster. Zuerst eine Galerie der Themes,
/// ein Klick öffnet den Editor, „‹ Themes“ führt zurück. Esc geht im Editor zurück und schließt in der Galerie.
struct ThemeVerwaltung: View {
    static let fensterID = "themes"

    /// Fast die ganze Höhe, aber deutlich schmaler: etwa die halbe Breite, 720–1100 pt.
    static func groesse(fuer flaeche: CGSize) -> CGSize {
        CGSize(width: min(max(flaeche.width * 0.55, 720), 1100, flaeche.width - 40), height: flaeche.height - 40)
    }

    /// Schwebend über dem Deck-Fenster oder fensterfüllend.
    let modal: Bool
    let schliessen: () -> Void

    @State private var speicher = ThemeBibliothekSpeicher.shared
    /// Geöffnetes Theme; `nil` = Galerie.
    @State private var geoeffnet: String?
    @State private var loeschen: Theme?
    @State private var umbenennen: Theme?
    @State private var neuerName = ""
    @FocusState private var fokus: Bool
    @AppStorage(Einstellung.themesEntsperrt) private var entsperrtGespeichert = false
    private var entsperrt: Bool { Einstellung.entwicklermodusMoeglich && entsperrtGespeichert }

    private var theme: Theme? {
        _ = speicher.aenderungsZaehler
        return geoeffnet.flatMap { speicher.bibliothek.theme($0) }
    }

    var body: some View {
        Group {
            if modal {
                GeometryReader { geo in
                    let groesse = Self.groesse(fuer: geo.size)
                    ZStack {
                        // Das Abdunkeln übernimmt das Deck-Fenster; ein Klick neben die Fläche schließt wie bei einem Popover.
                        Color.clear
                            .contentShape(.rect)
                            .onTapGesture { schliessen() }
                            .accessibilityHidden(true)
                        flaeche
                            .frame(width: groesse.width, height: groesse.height)
                            .background(.background, in: .rect(cornerRadius: 14))
                            .clipShape(.rect(cornerRadius: 14))
                            .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(.separator))
                            .shadow(color: .black.opacity(0.3), radius: 24, y: 8)
                            .accessibilityAddTraits(.isModal)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            } else {
                flaeche
            }
        }
        .focusable()
        .focusEffectDisabled()
        .focused($fokus)
        .onAppear { fokus = true }
        .onExitCommand { if geoeffnet != nil { geoeffnet = nil } else { schliessen() } }
        .confirmationDialog("„\(loeschen?.name ?? "")“ aus der Bibliothek löschen?",
                            isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } })) {
            Button("Löschen", role: .destructive) {
                guard let theme = loeschen else { return }
                speicher.aendere { try $0.loesche(theme.kennung) }
                if geoeffnet == theme.kennung { geoeffnet = nil }
                loeschen = nil
            }
        } message: {
            Text("Decks, die dieses Theme verwenden, behalten ihre Theme-Kopie und können sie wieder in die Bibliothek übernehmen.")
        }
        .alert("Theme umbenennen", isPresented: Binding(get: { umbenennen != nil }, set: { if !$0 { umbenennen = nil } })) {
            TextField("Name", text: $neuerName)
            Button("Umbenennen") { benenneUm() }
            Button("Abbrechen", role: .cancel) { umbenennen = nil }
        }
    }

    private var flaeche: some View {
        VStack(spacing: 0) {
            kopf
            Divider()
            if let theme {
                if entsperrt, ThemeBibliothek.istFest(theme.kennung) { entwicklerleiste(theme) }
                ThemeEditor(theme: bindung(fuer: theme), bearbeitbar: !ThemeBibliothek.istFest(theme.kennung) || entsperrt)
                    .id(theme.kennung)
            } else {
                ThemeGalerieSeite(oeffne: { geoeffnet = $0.kennung }, umbenennen: beginneUmbenennen,
                                  loeschen: { loeschen = $0 }, dupliziere: dupliziere)
            }
        }
    }

    /// Entwicklermodus (ADR 0060): Das mitgelieferte Theme ist änderbar; die Änderungen bleiben, auch wenn der Modus ausgeschaltet wird.
    private func entwicklerleiste(_ theme: Theme) -> some View {
        HStack(spacing: 12) {
            Label("Entwicklermodus: Änderungen gelten für dieses mitgelieferte Theme", systemImage: "hammer")
                .font(.callout)
            Spacer()
            Button("Änderungen kopieren") {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(ThemeUeberschreibungen.aktuell.kopiertext(), forType: .string)
                AccessibilityNotification.Announcement(String(localized: "Kopiert")).post()
            }
            .disabled(ThemeUeberschreibungen.aktuell.nachKennung.isEmpty)
            Button("Auf Original zurücksetzen") { speicher.setzeFestZurueck(theme.kennung) }
                .disabled(ThemeUeberschreibungen.aktuell.nachKennung[theme.kennung] == nil)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 8)
        .background(.orange.opacity(0.12))
    }

    /// Kopfzeile statt Titelleiste: zurück, Titel, schließen.
    private var kopf: some View {
        ZStack {
            Text(theme?.name ?? String(localized: "Themes"))
                .font(.headline)
                .accessibilityAddTraits(.isHeader)
            HStack {
                if theme != nil {
                    Button { geoeffnet = nil } label: { Label("Themes", systemImage: "chevron.left") }
                        .buttonStyle(.borderless)
                        .help("Zurück zur Übersicht (Esc)")
                }
                Spacer()
                Button("Schließen", systemImage: "xmark") { schliessen() }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Schließen")
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }


    private func dupliziere(_ theme: Theme) {
        if let kopie = speicher.aendere({ try $0.dupliziere(theme.kennung, name: "\(theme.anzeigename) Kopie") }) { geoeffnet = kopie.kennung }
    }

    private func beginneUmbenennen(_ theme: Theme) {
        guard !ThemeBibliothek.istFest(theme.kennung) else { return }
        neuerName = theme.name
        umbenennen = theme
    }

    /// Übernimmt den neuen Namen; leer oder unverändert bleibt alles, wie es war.
    private func benenneUm() {
        defer { umbenennen = nil }
        guard let theme = umbenennen else { return }
        let name = neuerName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name != theme.name else { return }
        speicher.aendere { try $0.benenne(theme.kennung, in: name) }
    }

    /// Jede Änderung im Editor wird sofort in der Bibliothek gespeichert (neue Version).
    private func bindung(fuer theme: Theme) -> Binding<Theme> {
        Binding(get: { _ = speicher.aenderungsZaehler; return speicher.bibliothek.theme(theme.kennung) ?? theme },
                set: { neu in
                    if ThemeBibliothek.istFest(neu.kennung) { speicher.aendereFest(neu) } else { speicher.aendere { try $0.speichere(neu) } }
                })
    }
}

/// Galerie der Theme-Bibliothek: Karten mit großer Vorschau, „Mitgeliefert“ und „Eigene“, dazu eine Karte für ein neues Theme.
private struct ThemeGalerieSeite: View {
    let oeffne: (Theme) -> Void
    let umbenennen: (Theme) -> Void
    let loeschen: (Theme) -> Void
    let dupliziere: (Theme) -> Void
    @State private var speicher = ThemeBibliothekSpeicher.shared

    private let spalten = [GridItem(.adaptive(minimum: 200, maximum: 260), spacing: 20)]

    var body: some View {
        let _ = speicher.aenderungsZaehler
        let alle = speicher.bibliothek.alle
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                abschnitt("Mitgeliefert", alle.filter { ThemeBibliothek.istFest($0.kennung) }, mitNeu: false)
                abschnitt("Eigene", alle.filter { !ThemeBibliothek.istFest($0.kennung) }, mitNeu: true)
            }
            .padding(24)
        }
    }

    private func abschnitt(_ titel: LocalizedStringKey, _ themes: [Theme], mitNeu: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(titel).font(.headline).foregroundStyle(.secondary)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(columns: spalten, alignment: .leading, spacing: 20) {
                ForEach(themes, id: \.kennung) { karte($0) }
                if mitNeu { neuKarte }
            }
        }
    }

    private func karte(_ theme: Theme) -> some View {
        let fest = ThemeBibliothek.istFest(theme.kennung)
        let art = theme.istDunkel ? String(localized: "Dunkel") : String(localized: "Hell")
        return Button { oeffne(theme) } label: {
            VStack(alignment: .leading, spacing: 6) {
                ThemeVorschau(theme: theme, slide: Theme.galeriefolie, medien: [:], rand: 0, klein: true)
                    .clipShape(.rect(cornerRadius: 8))
                    .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.separator))
                Text(theme.anzeigename).font(.body.weight(.medium)).lineLimit(1)
                Label(art, systemImage: fest ? "lock" : (theme.istDunkel ? "moon" : "sun.max"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(theme.anzeigename), \(art)")
        .accessibilityHint(fest ? String(localized: "Mitgeliefert. Öffnet das Theme zum Ansehen und Duplizieren.")
                                : String(localized: "Öffnet das Theme zum Bearbeiten."))
        .accessibilityAddTraits(.isButton)
        .contextMenu {
            Button("Öffnen") { oeffne(theme) }
            Button("Umbenennen …") { umbenennen(theme) }.disabled(fest)
            Button("Duplizieren") { dupliziere(theme) }
            Divider()
            Button("Löschen …", role: .destructive) { loeschen(theme) }.disabled(fest)
        }
    }

    private var neuKarte: some View {
        Button {
            if let theme = speicher.aendere({ $0.neu(name: String(localized: "Neues Theme")) }) { oeffne(theme) }
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                RoundedRectangle(cornerRadius: 8)
                    .strokeBorder(style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                    .foregroundStyle(.tertiary)
                    .aspectRatio(16 / 9, contentMode: .fit)
                    .overlay { Image(systemName: "plus").font(.title2).foregroundStyle(.secondary) }
                Text("Neues Theme").font(.body.weight(.medium)).foregroundStyle(.secondary)
                Text(verbatim: " ").font(.caption).accessibilityHidden(true)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Neues Theme")
    }
}

/// Menü Format → Themes verwalten …: im vordersten Deck als Modal, ohne Deck als Fenster.
struct ThemesVerwaltenBefehl: View {
    @Environment(\.openWindow) private var oeffneFenster
    @FocusedValue(\.deckAktionen) private var aktionen

    var body: some View {
        Button("Themes verwalten …") {
            if let aktionen { aktionen.themesVerwalten() } else { oeffneFenster(id: ThemeVerwaltung.fensterID) }
        }
        .keyboardShortcut("t", modifiers: [.command, .option])
    }
}

/// Die Theme-Bibliothek als eigenes Fenster, wenn kein Deck offen ist.
struct ThemeFenster: View {
    @Environment(\.dismissWindow) private var schliesseFenster

    var body: some View {
        ThemeVerwaltung(modal: false) { schliesseFenster(id: ThemeVerwaltung.fensterID) }
    }
}
