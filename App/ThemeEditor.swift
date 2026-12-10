import DevDeckCore
import AppKit
import SwiftUI

/// Bearbeitet ein Theme der Bibliothek. Oben eine Leiste der Gruppen; jede Gruppe hat eigene Musterfolien
/// (nur, was sie betrifft) und zeigt darunter nur ihre Tokens. Gruppen, Tokens und Folien kommen aus der Fachlogik,
/// damit Neues ohne Änderung hier erscheint.
struct ThemeEditor: View {
    @Binding var theme: Theme
    /// „Standard“ ist fest und wird nur angezeigt.
    let bearbeitbar: Bool

    enum Teil: Hashable { case gruppe(TokenGruppe), vorlagen }
    @State private var teil = Teil.gruppe(.farben)
    /// Seite der Musterfolien, wenn eine Gruppe mehrere hat.
    @State private var seite = 0
    @State private var bereich = GestaltungsSchema.bereiche[0]
    /// Nur die Vorschau der Agenda: Beispielpunkte mit oder ohne Unterzeile. Gehört nicht zum Theme.
    @State private var agendaMitUntertitel = true

    private func folien(fuer teil: Teil) -> [Slide] {
        switch teil {
        case .gruppe(let gruppe): gruppe.musterfolien(fuer: theme)
        case .vorlagen: [GestaltungsSchema.musterfolie(fuer: bereich, agendaGleichBreit: theme.gestaltung("agenda-horizontal-width") == "equal", agendaMitUntertitel: agendaMitUntertitel)]
        }
    }

    private var folien: [Slide] { folien(fuer: teil) }

    /// Werte, die Callouts betreffen – ändert sich einer, zeigt die Vorschau die Callout-Folie.
    private var calloutWerte: [String] {
        TokenGruppe.kaesten.abschnitte.last?.tokens.map { theme.wert($0.name) } ?? []
    }

    /// Werte, die Tabellen betreffen – ändert sich einer, zeigt die Vorschau die Tabellenfolie.
    private var tabellenWerte: [String] {
        TokenGruppe.diagramme.abschnitte.last?.tokens.map { theme.wert($0.name) } ?? []
    }

    var body: some View {
        // Leiste, Vorschau mit fester Höhe, darunter ein Formular, das die restliche Höhe füllt und scrollt.
        VStack(spacing: 0) {
            // Seite und Gruppe wechseln in einem Schritt: Ein `onChange` risse die Vorschau erst mit der alten Seite
            // der neuen Gruppe und dann mit Seite 1 – ein sichtbares Zucken.
            GruppenLeiste(teil: Binding(get: { teil }, set: { neu in
                                            guard neu != teil else { return }
                                            seite = 0
                                            teil = neu
                                        }), theme: theme)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                // Wer Farbe oder Stil eines Callouts ändert, will ihn sehen: die Vorschau springt zur Callout-Folie.
                .onChange(of: calloutWerte) { if teil == .gruppe(.kaesten) { seite = 1 } }
                .onChange(of: tabellenWerte) { if teil == .gruppe(.diagramme) { seite = 2 } }
            Divider()
            // Die Musterfolie gerahmt auf einer ruhigen Fläche; bei mehreren Folien Pfeile darunter.
            VStack(spacing: 10) {
                let schemas = TokenGruppe.abstaende.abstandsSchemas(fuer: theme)
                if teil == .gruppe(.abstaende), !schemas.isEmpty {
                    // Die Abstände als Schema wie in der Klassen-Referenz, im echten Verhältnis zur Folie.
                    AbstandsSchemaVorschau(schema: schemas[min(seite, schemas.count - 1)], theme: theme)
                    SeitenPfeile(anzahl: schemas.count, seite: $seite)
                } else {
                    let folie = folien[min(seite, folien.count - 1)]
                    ThemeVorschau(theme: theme, slide: folie, medien: [:], rand: 0, gerahmt: true)
                    if folien.count > 1 {
                        SeitenPfeile(anzahl: folien.count, seite: $seite)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(height: 280)
            .background(Color.primary.opacity(0.04))
            // Standbilder im Hintergrund, damit ein Wechsel sofort die neue Folie zeigt: erst die Musterfolien der offenen Gruppe, dann die
            // aller anderen. Die Pause hält das Tippen frei, jede neue Eingabe bricht die Arbeit ab.
            .task(id: folien.map { ThemeVorschau.dokument(theme: theme, slide: $0, medien: [:]).html }) {
                try? await Task.sleep(for: .milliseconds(250))
                let andere = TokenGruppe.allCases.filter { $0 != .abstaende && teil != .gruppe($0) }.flatMap { folien(fuer: .gruppe($0)) }
                for folie in folien + andere {
                    if Task.isCancelled { return }
                    let (html, anzeige) = ThemeVorschau.dokument(theme: theme, slide: folie, medien: [:])
                    _ = await FolienBilder.shared.bild(html: html, medien: anzeige)
                }
            }
            Divider()
            switch teil {
            case .vorlagen:
                // Nur Werte sind gesperrt, nicht das Formular: Scrollen und Bereichswahl gehen auch bei „Standard“.
                GestaltungsFormular(theme: $theme, bereich: $bereich, agendaMitUntertitel: $agendaMitUntertitel, bearbeitbar: bearbeitbar)
                    .frame(maxHeight: .infinity)
            case .gruppe(let gruppe):
                Form {
                    if !bearbeitbar {
                        Section {
                            Label("„\(theme.anzeigename)“ gehört fest zur App. Dupliziere es, um ein eigenes Theme daraus zu machen.",
                                  systemImage: "lock")
                                .foregroundStyle(.secondary)
                        }
                    }
                    KontrastUebersicht(theme: theme)
                    ForEach(Array(gruppe.abschnitte.enumerated()), id: \.offset) { nummer, abschnitt in
                        // Diagramme: Die Form der Hilfslinien ist eine Auswahl, kein Wert, und steht hinter den Diagramm-Tokens, vor den Tabellen.
                        if gruppe == .diagramme, nummer == 1 { hilfslinienForm }
                        Section {
                            ForEach(abschnitt.tokens, id: \.name) { token in
                                TokenZeile(token: token, theme: $theme)
                                    .disabled(!bearbeitbar)
                            }
                        } header: {
                            Text(abschnitt.titel ?? gruppe.name)
                        } footer: {
                            if let fussnote = abschnitt.fussnote {
                                Text(fussnote).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .formStyle(.grouped)
                .frame(maxHeight: .infinity)
            }
        }
    }

    /// Die Form der Hilfslinien in Diagrammen (Auswahl, kein Wert).
    @ViewBuilder private var hilfslinienForm: some View {
        if let hilfslinien = GestaltungsSchema.option("chart-grid") {
            Section {
                Picker("Form der Hilfslinien", selection: Binding(get: { theme.gestaltung(hilfslinien.name) },
                                                                  set: { theme.gestaltungswerte[hilfslinien.name] = $0 })) {
                    ForEach(hilfslinien.auswahl, id: \.wert) { Text($0.titel).tag($0.wert) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(!bearbeitbar)
            } header: {
                Text("Form der Hilfslinien")
            } footer: {
                Text("Bestimmt, wie die Linien hinter den Werten in Balken- und Donutdiagrammen aussehen: keine, gepunktet, gestrichelt oder durchgezogen. Die Linien in Tabellen sind immer durchgezogen.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    static func symbol(_ gruppe: TokenGruppe) -> String {
        switch gruppe {
        case .farben: "paintpalette"
        case .schrift: "textformat"
        case .groessen: "textformat.size"
        case .abstaende: "arrow.left.and.right"
        case .kaesten: "square.on.circle"
        case .diagramme: "chart.bar"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }
}

/// Leiste der Gruppen: ein Symbol je Gruppe, dazu „Vorlagen“. Ein Punkt markiert Kontrastprobleme.
private struct GruppenLeiste: View {
    @Binding var teil: ThemeEditor.Teil
    let theme: Theme

    var body: some View {
        // Nur Symbole; der Name steht im Tooltip, für VoiceOver und als Überschrift über den Werten.
        leiste(mitNamen: false)
            .frame(maxWidth: .infinity)
    }

    private func leiste(mitNamen: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(TokenGruppe.allCases, id: \.self) { gruppe in
                let probleme = gruppe.tokens.contains { !KontrastUebersicht.probleme(von: $0.name, in: theme).isEmpty }
                knopf(.gruppe(gruppe), name: gruppe.name, symbol: ThemeEditor.symbol(gruppe), warnung: probleme, mitNamen: mitNamen)
            }
            knopf(.vorlagen, name: String(localized: "Vorlagen"), symbol: "widget.extralarge",
                  warnung: !theme.hintergrundProbleme.isEmpty, mitNamen: mitNamen)
        }
    }

    private func knopf(_ ziel: ThemeEditor.Teil, name: String, symbol: String, warnung: Bool, mitNamen: Bool) -> some View {
        let aktiv = teil == ziel
        return Button { teil = ziel } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 17))
                    .frame(height: 20)
                    .overlay(alignment: .topTrailing) {
                        if warnung {
                            Circle().fill(.orange).frame(width: 7, height: 7).offset(x: 6, y: -3)
                        }
                    }
                if mitNamen { Text(name).font(.caption).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .foregroundStyle(aktiv ? Color.accentColor : .secondary)
            .background(aktiv ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityValue(warnung ? String(localized: "Kontrastproblem") : "")
        .accessibilityAddTraits(aktiv ? .isSelected : [])
    }
}

/// Zeigt eine Slide mit einem Theme.
struct ThemeVorschau: View {
    let theme: Theme
    let slide: Slide
    let medien: [String: Data]
    var rand: CGFloat = 16
    /// Kleine Vorschau (Galerien): als Bild gerendert, siehe `FolienBild`.
    var klein = false
    /// Mit abgerundeten Ecken und Haarlinie, z. B. im Theme-Editor.
    var gerahmt = false

    /// HTML und Medien der Folie im Theme, so wie die Vorschau sie rendert.
    static func dokument(theme: Theme, slide: Slide, medien: [String: Data]) -> (html: String, medien: [String: Data]) {
        // Vorschauen gehören zur Oberfläche: Sprache der App (für lang und Texte des Gerüsts).
        let deck = Deck(sprache: String(Lokalisierung.sprache.prefix(2)), slides: [slide], medien: medien, theme: theme)
        return (FolienGeruest.dokument(fuer: slide, in: deck, platzhalter: true), deck.medienFuerAnzeige)
    }

    var body: some View {
        let (html, anzeige) = Self.dokument(theme: theme, slide: slide, medien: medien)
        Group {
            // Die Vorschau ist statisch: Sie zeigt ein Bild der Folie (kein Tausch zweier WebViews, der beim Wechsel flackert). Die
            // Bilder entstehen vorab im Hintergrund, siehe `ThemeEditor`; fehlt eines noch, bleibt kurz das vorige stehen.
            if klein {
                FolienBild(html: html, medien: anzeige)
            } else {
                FolienBild(html: html, medien: anzeige)
                    .clipShape(.rect(cornerRadius: gerahmt ? 6 : 0))
                    .overlay {
                        if gerahmt { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                    }
            }
        }
            .padding(rand)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Vorschau mit dem Theme \(theme.anzeigename)")
    }
}

extension View {
    /// Rahmen kleiner Folienvorschauen (Vorlagen-Galerie, Klassen-Referenz): abgerundete Ecken und eine Haarlinie auf einem
    /// eigenen Ring um das Bild. Die Haarlinie ist halbtransparent und sähe sonst über hellen und dunklen Stellen des Bildes
    /// verschieden aus.
    func folienRahmen() -> some View {
        self.clipShape(.rect(cornerRadius: 5))
            .padding(1)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
    }
}

/// Pfeile für die Musterfolien einer Gruppe, dazwischen „1 / 2“; VoiceOver nennt „Musterfolie 1 von 2“.
private struct SeitenPfeile: View {
    let anzahl: Int
    @Binding var seite: Int

    var body: some View {
        HStack(spacing: 12) {
            Button("Vorige Musterfolie", systemImage: "chevron.left") { seite -= 1 }
                .disabled(seite == 0)
            Text(verbatim: "\(seite + 1) / \(anzahl)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityLabel("Musterfolie \(seite + 1) von \(anzahl)")
            Button("Nächste Musterfolie", systemImage: "chevron.right") { seite += 1 }
                .disabled(seite >= anzahl - 1)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}

/// Eine Zeile pro Token: Wert bearbeiten, Prüfung anzeigen, auf Standardwert zurücksetzen.
private struct TokenZeile: View {
    let token: TokenDefinition
    @Binding var theme: Theme

    private var eingabe: Binding<String> {
        Binding(get: { theme.werte[token.name] ?? token.standardwert },
                set: { theme.werte[token.name] = $0 })
    }

    private var meldung: String? {
        theme.werte[token.name].flatMap { token.pruefe($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    // Tokens sind intern (ADR 0019): Titel und Beschreibung statt Name.
                    Text(token.editorTitel)
                    if !token.beschreibungText.isEmpty {
                        Text(token.beschreibungText).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                let probleme = KontrastUebersicht.probleme(von: token.name, in: theme)
                if !probleme.isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help(probleme.joined(separator: "\n"))
                        .accessibilityLabel(String(localized: "Kontrastproblem"))
                        .accessibilityValue(probleme.joined(separator: ", "))
                }
                if token.art == .farbe {
                    ColorPicker("Farbe wählen", selection: farbe, supportsOpacity: false)
                        .labelsHidden()
                        .accessibilityLabel(token.titelText)
                }
                if token.art == .schriftstaerke {
                    Picker(token.titelText, selection: Binding(get: { theme.wert(token.name) },
                                                          set: { theme.werte[token.name] = $0 })) {
                        ForEach(Self.schriftstaerken, id: \.0) { wert, name in Text("\(wert) – \(name)").tag(wert) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("Schriftstärke der Überschriften")
                } else if token.art == .calloutstil {
                    BreiteSegmente(titel: token.editorTitel,
                                   segmente: CalloutStil.allCases.map { .init(wert: $0.wert, name: $0.name) },
                                   auswahl: Binding(get: { theme.wert(token.name) }, set: { theme.werte[token.name] = $0 }))
                        .frame(width: 240)
                } else if token.art == .auswahl {
                    Picker(token.editorTitel, selection: Binding(get: { theme.wert(token.name) }, set: { theme.werte[token.name] = $0 })) {
                        ForEach(TokenSchema.auswahl[token.name] ?? [], id: \.wert) { Text($0.name).tag($0.wert) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(token.titelText)
                } else if token.art == .verhaeltnis {
                    Picker(token.titelText, selection: Binding(get: { theme.wert(token.name) },
                                                          set: { theme.werte[token.name] = $0 })) {
                        ForEach(TypoSkala.verhaeltnisse, id: \.wert) { v in
                            Text(v.name).tag(v.wert)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("Verhältnis der Typo-Skala")
                } else if token.mitStepper {
                    // Nur die Zahl ist änderbar, die Einheit steht fest dahinter; leer heißt wieder Standard.
                    ZahlFeld(token: token,
                             wert: Binding(get: { theme.werte[token.name] ?? theme.wert(token.name) },
                                           set: { theme.werte[token.name] = $0.isEmpty ? nil : $0 }))
                } else {
                    TextField(token.titelText, text: eingabe)
                        .labelsHidden()
                        .font(.body.monospaced())
                        .frame(width: token.art == .schrift ? 260 : 110)
                        .accessibilityLabel(token.titelText)
                }
                Button("Standard", systemImage: "arrow.uturn.backward") { theme.werte[token.name] = nil }
                    .labelStyle(.iconOnly)
                    .disabled(theme.werte[token.name] == nil)
                    .help(token.erbtVon.map { "Wieder wie „\(TokenSchema.titelText($0))“" } ?? "Auf den Standardwert \(token.standardwert) zurücksetzen")
            }
            if token.name == "space-slide", theme.folienrandZuSchmal {
                // Keine Sperre, ein Hinweis: Beamer schneiden den Rand oft ab.
                Label("Unter \(Int(Theme.mindestrand)) px: Beamer können den Rand abschneiden.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if token.name == "size-code" {
                // Was die Zahl im Fließtext ergibt; die Untergrenze von 24 px nennt die Zeile, wenn sie greift.
                let code = theme.codegroesse
                Text(code.amMinimum ? "Untergrenze: \(Int(code.px)) px im Fließtext" : "Ergibt \(Int(code.px.rounded())) px im Fließtext")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(code.amMinimum ? Color.orange : Color.secondary)
            }
            if let meldung {
                Label("\(meldung) Es gilt der Standardwert.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private static let schriftstaerken = [("100", "Thin"), ("200", "Extra Light"), ("300", "Light"), ("400", "Regular"),
                                          ("500", "Medium"), ("600", "Semibold"), ("700", "Bold"), ("800", "Extra Bold"), ("900", "Black")]

    /// Farbwähler ↔ Hex-Wert des Tokens (sRGB, deckend).
    private var farbe: Binding<Color> {
        Binding(
            get: {
                let f = Farbe(css: theme.wert(token.name)) ?? Farbe(rot: 0, gruen: 0, blau: 0)
                return Color(.sRGB, red: Double(f.rot) / 255, green: Double(f.gruen) / 255, blue: Double(f.blau) / 255)
            },
            set: { neu in
                guard let ns = NSColor(neu).usingColorSpace(.sRGB) else { return }
                let f = Farbe(rot: Int((ns.redComponent * 255).rounded()),
                              gruen: Int((ns.greenComponent * 255).rounded()),
                              blau: Int((ns.blueComponent * 255).rounded()))
                theme.werte[token.name] = f.hex
            })
    }
}

/// Zahlenfeld mit Stepper: Man tippt nur die Zahl, die Einheit (px, em) steht fest dahinter; der Stepper geht in
/// den Schritten des Tokens und bleibt in seinem Bereich. Komma geht wie Punkt. Während des Tippens werden nur
/// vollständige Zahlen übernommen, damit „1,“ auf dem Weg zu „1,5“ stehen bleibt.
private struct ZahlFeld: View {
    let token: TokenDefinition
    @Binding var wert: String
    @State private var text = ""
    @FocusState private var fokus: Bool

    private var zahl: Binding<Double> {
        Binding(get: { token.zahl(aus: wert) ?? token.zahl(aus: token.standardwert) ?? 0 },
                set: { neu in
                    wert = token.formatiert(neu)
                    text = anzeige(wert)
                })
    }

    var body: some View {
        HStack(spacing: 4) {
            TextField(token.editorTitel, text: $text)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit())
                .focused($fokus)
                .onSubmit(uebernehmen)
                .onChange(of: text) { _, neu in
                    let neuerWert = token.wert(ausEingabe: neu)
                    if !neuerWert.isEmpty, !neu.hasSuffix(","), !neu.hasSuffix("."), neu != "-" { wert = neuerWert }
                }
                .onChange(of: fokus) { _, aktiv in if !aktiv { uebernehmen() } }
                .accessibilityLabel(token.einheit == "px" ? String(localized: "\(token.editorTitel) in Pixeln") : token.editorTitel)
            if !token.einheit.isEmpty {
                Text(verbatim: token.einheit)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            if let bereich = token.bereich, let schritt = token.schritt {
                Stepper(token.editorTitel, value: zahl, in: bereich, step: schritt)
                    .labelsHidden()
            }
        }
        .frame(width: 130)
        .onAppear { text = anzeige(wert) }
        .onChange(of: wert) { _, neu in if !fokus { text = anzeige(neu) } }
    }

    /// Die Zahl ohne Einheit für das Feld.
    private func anzeige(_ wert: String) -> String {
        token.zahl(aus: wert).map { token.formatiert($0) }.map { $0.hasSuffix(token.einheit) ? String($0.dropLast(token.einheit.count)) : $0 } ?? wert
    }

    private func uebernehmen() {
        wert = token.wert(ausEingabe: text)
        text = anzeige(wert)
    }
}

/// Kontrast (Regel „Kontrast im Theme“) im Token-Formular: nur wenn etwas nicht reicht, eine kurze Zeile oben;
/// die betroffenen Tokens tragen selbst ein Warnzeichen mit Tooltip (siehe `TokenZeile`).
struct KontrastUebersicht: View {
    let theme: Theme

    private var anzahl: Int {
        theme.kontrastpaare.filter { Self.kontrast($0, theme) < $0.minimum }.count + theme.hintergrundProbleme.count
    }

    var body: some View {
        if anzahl > 0 {
            Section {
                Label(anzahl == 1 ? String(localized: "1 Kontrastproblem – das betroffene Token ist markiert.")
                                  : String(localized: "\(anzahl) Kontrastprobleme – die betroffenen Tokens sind markiert."),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                // Eigene Farben und Verläufe der Vorlagen: an jeder Stelle geprüft (ADR 0012).
                ForEach(Array(theme.hintergrundProbleme.enumerated()), id: \.offset) { _, problem in
                    Text("\(GestaltungsSchema.bereichName(problem.bereich)): \(problem.meldung)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    static func kontrast(_ paar: Kontrastpaar, _ theme: Theme) -> Double {
        guard let v = Farbe(css: theme.wert(paar.vordergrund)), let h = Farbe(css: theme.wert(paar.hintergrund)) else { return 0 }
        return v.kontrast(zu: h)
    }

    /// Zu schwache Paare, an denen das Token beteiligt ist – als Text für den Tooltip.
    static func probleme(von token: String, in theme: Theme) -> [String] {
        theme.kontrastpaare.compactMap { paar in
            guard paar.vordergrund == token || paar.hintergrund == token else { return nil }
            let ist = kontrast(paar, theme)
            guard ist < paar.minimum else { return nil }
            let partner = paar.vordergrund == token ? paar.hintergrund : paar.vordergrund
            let text = String(localized: "Mit „\(TokenSchema.titelText(partner))“: \(String(format: "%.2f", ist)) : 1, nötig \(paar.minimum == 3 ? "3" : "4.5") : 1")
            return text + (paar.grundText.map { " (\($0))" } ?? "")
        }
    }
}

/// Gestaltungsoptionen eines Bereichs (ADR 0009): nur Auswahl, dazu die Kontrastpaare, die sie erzeugen.
private struct GestaltungsFormular: View {
    @Binding var theme: Theme
    @Binding var bereich: String
    @Binding var agendaMitUntertitel: Bool
    let bearbeitbar: Bool

    var body: some View {
        Form {
            // Das Aufklappmenü „Bereich“ steht allein oben; die Optionen folgen in Gruppen (Layout, Text, Hintergrund …).
            Section {
                Picker("Bereich", selection: $bereich) {
                    ForEach(GestaltungsSchema.bereicheInVorlagen, id: \.self) { Text(GestaltungsSchema.bereichName($0)).tag($0) }
                }
            }
            ForEach(GestaltungsSchema.gruppen(im: bereich), id: \.kennung) { gruppe in
                Section(gruppe.titel) {
                    ForEach(gruppe.optionen, id: \.name) { option in
                        if option.name.hasSuffix("-background") {
                            hintergrund(option)
                                .disabled(!bearbeitbar)
                        } else if option.istBildEinstellung {
                            // Steht beim Bild des Bereichs (ThemeBildWahl, ADR 0029).
                            EmptyView()
                        } else {
                            // Hinweis in derselben Zeile wie sein Umschalter: keine Trennlinie dazwischen.
                            VStack(alignment: .leading, spacing: 4) {
                                zeile(option)
                                    .disabled(!bearbeitbar)
                                if option.name == "agenda-horizontal-width" {
                                    Text("„Gleich breit“ passt nur, wenn die Einträge ungefähr gleich lang sind. Sonst wähle „Nach Inhalt“.")
                                        .font(.caption).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            if option.name.hasSuffix("-background-image"), theme.gestaltung(option.name) == "image" {
                                ThemeBildWahl(theme: $theme, option: option.name, bereich: bereich)
                                    .disabled(!bearbeitbar)
                            }
                        }
                    }
                    if gruppe.kennung == "anordnung" {
                        // Nur für die Vorschau oben: Die Größen passen sich an, je nachdem, ob die Punkte eine Unterzeile haben.
                        Picker("Beispiel", selection: $agendaMitUntertitel) {
                            Text("Mit Unterzeile").tag(true)
                            Text("Ohne Unterzeile").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .help("Nur die Vorschau: Eine Agenda ohne Unterzeilen zeigt größere Haupttexte.")
                    }
                }
            }
            let probleme = theme.kontrastpaare.filter { ($0.grund ?? "").hasPrefix(bereich) && !erfuellt($0) }
            let hintergrundProbleme = theme.hintergrundProbleme.filter { $0.bereich == bereich }
            if !probleme.isEmpty || !hintergrundProbleme.isEmpty {
                Section("Kontrast") {
                    ForEach(Array(probleme.enumerated()), id: \.offset) { _, paar in
                        Label("\(TokenSchema.titelText(paar.vordergrund)) auf \(TokenSchema.titelText(paar.hintergrund)): \(String(format: "%.2f", kontrast(paar))) : 1, nötig \(paar.minimum == 3 ? "3" : "4.5") : 1",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    ForEach(Array(hintergrundProbleme.enumerated()), id: \.offset) { _, problem in
                        Label(problem.meldung, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .environment(\.imFormular, true)
    }

    @ViewBuilder
    private func zeile(_ option: GestaltungsOption) -> some View {
        if let maxZeichen = option.maxZeichen {
            let aktiv = theme.gestaltung("agenda-numbers") == "custom"
            TextField(option.titel, text: Binding(
                get: { theme.gestaltungswerte[option.name] ?? option.standardwert },
                set: { theme.gestaltungswerte[option.name] = $0 }))
                .disabled(!aktiv)
                .help(aktiv ? "Bis zu \(maxZeichen) Zeichen. {n} steht für die Zahl, z. B. No. {n} oder // {n}; ohne {n} ein festes Zeichen wie → ▸ ●. Wird nicht vorgelesen."
                            : "Wähle bei „Zählweise“ „Eigenes Format“.")
        } else {
            let auswahl = Binding(get: { theme.gestaltung(option.name) },
                                  set: { theme.gestaltungswerte[option.name] = $0 })
            if option.auswahl.count <= 3 {
                // Aufbau und Breite der Agenda gelten nur bei Richtung „Waagerecht“.
                let gesperrt = ["agenda-horizontal-layout", "agenda-horizontal-width"].contains(option.name) && theme.gestaltung("agenda-direction") != "horizontal"
                Picker(option.titel, selection: auswahl) {
                    ForEach(option.auswahl, id: \.wert) { Text($0.titel).tag($0.wert) }
                }
                .pickerStyle(.segmented)
                .disabled(gesperrt)
                .help(gesperrt ? String(localized: "Wähle bei „Richtung“ „Waagerecht“.") : "")
            } else {
                Picker(option.titel, selection: auswahl) {
                    ForEach(option.auswahl, id: \.wert) { Text($0.titel).tag($0.wert) }
                }
            }
        }
    }

    /// Hintergrund einer Vorlage: oben die Füllung als waagrechte Radio Buttons,
    /// darunter die Zeilen der gewählten Füllung (ADR 0012).
    @ViewBuilder
    private func hintergrund(_ option: GestaltungsOption) -> some View {
        // Die Werte stehen rechts, bündig mit den Werten der anderen Zeilen.
        HStack {
            Text(option.titel)
            Spacer()
            Picker(option.titel, selection: hintergrundWahl(option.name)) {
                ForEach(option.auswahl, id: \.wert) { Text($0.titel).tag($0.wert) }
            }
            .labelsHidden()
            .pickerStyle(.radioGroup)
            .horizontalRadioGroupLayout()
            .fixedSize()
        }
        if theme.hintergrundWahl(option.name) == "image" {
            ThemeBildWahl(theme: $theme, option: option.name, bereich: bereich)
                .disabled(!bearbeitbar)
        } else {
            HintergrundFarben(hintergrund: eigenerHintergrund(option.name), theme: theme)
        }
    }

    private func hintergrundWahl(_ option: String) -> Binding<String> {
        Binding { theme.hintergrundWahl(option) } set: { neu in
            // Eine frühere Auswahl (z. B. Akzent) bleibt als Theme-Farbe erhalten.
            if neu == "color", let bisher = theme.eigenerHintergrund(option), bisher.art == .farbe {
                theme.hintergruende[option] = bisher
            }
            theme.gestaltungswerte[option] = neu
        }
    }

    /// Farbe oder Verlauf einer Vorlage; gespeichert wird erst bei einer Änderung.
    private func eigenerHintergrund(_ option: String) -> Binding<Hintergrund> {
        Binding {
            theme.eigenerHintergrund(option) ?? .farbe("var(--color-background)")
        } set: { theme.hintergruende[option] = $0 }
    }

    private func kontrast(_ paar: Kontrastpaar) -> Double {
        guard let v = Farbe(css: theme.wert(paar.vordergrund)), let h = Farbe(css: theme.wert(paar.hintergrund)) else { return 0 }
        return v.kontrast(zu: h)
    }

    private func erfuellt(_ paar: Kontrastpaar) -> Bool { kontrast(paar) >= paar.minimum }
}


/// Ein Schema der Abstände im Stil der Klassen-Referenz, aber in den Farben des Themes: Folie, Überschrift, Text, Kasten und der Abstand
/// in der Akzentfarbe. Die Maße stehen als Zahlen darüber, der Titel darunter.
struct AbstandsSchemaVorschau: View {
    let schema: AbstandsSchema
    let theme: Theme

    private func farbe(_ token: String) -> Color { Color(hex: theme.wert(token)) }
    /// Abstände sind eine helle Fläche mit Rand in der Akzentfarbe: die Akzentfarbe, zu 80 % mit dem Hintergrund der Folie gemischt.
    private var abstandsFlaeche: Color {
        let akzent = NSColor(farbe("color-accent")), grund = NSColor(farbe("color-background"))
        return Color(nsColor: akzent.blended(withFraction: 0.8, of: grund) ?? akzent)
    }

    var body: some View {
        VStack(spacing: 6) {
            Canvas { kontext, groesse in
                // Ecken wie im Theme, im Maßstab der Folie (1920 px breit); der Folienrand bleibt eckig.
                let massstab = groesse.width / CGFloat(FolienGeruest.breite)
                func ecke(_ token: String, eckig: Bool = false) -> CGFloat {
                    // Im Maßstab der Folie wären die Ecken winzig: Sie sind hier deutlicher gezeichnet, null bleibt null.
                    let wert = Double(theme.wert(token).dropLast(2)) ?? 0
                    return eckig || wert <= 0 ? 0 : max(3, wert * massstab * 2)
                }
                let klein = ecke("radius-small"), gross = ecke("radius"), streifen = ecke("radius-small", eckig: schema.eckig)
                for f in schema.schema.flaechen {
                    let r = CGRect(x: f.x * groesse.width, y: f.y * groesse.height, width: f.breite * groesse.width, height: f.hoehe * groesse.height)
                    switch f.art {
                    case .strich:
                        var weg = Path()
                        weg.move(to: r.origin)
                        weg.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                        kontext.stroke(weg, with: .color(farbe("color-accent")), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    case .ziel:
                        kontext.stroke(Path(r), with: .color(farbe("color-text-muted")), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    case .betont where schema.eckig:
                        break   // Der Folienrand wird unten als ein Rahmen gezeichnet.
                    case .betont:
                        let form = Path(roundedRect: r.insetBy(dx: 0.6, dy: 0.6), cornerRadius: min(streifen, r.width / 2, r.height / 2))
                        kontext.fill(form, with: .color(abstandsFlaeche))
                        kontext.stroke(form, with: .color(farbe("color-accent")), lineWidth: 1.2)
                    case .kasten:
                        let form = Path(roundedRect: r, cornerRadius: gross)
                        let (flaeche, rahmen) = ("color-surface", "color-box-border")
                        kontext.fill(form, with: .color(farbe(flaeche)))
                        kontext.stroke(form, with: .color(farbe(rahmen)), lineWidth: 1.2)
                    case .inhalt:
                        kontext.fill(Path(roundedRect: r, cornerRadius: klein), with: .color(farbe("color-text-muted")))
                    default:
                        kontext.fill(Path(roundedRect: r, cornerRadius: klein), with: .color(farbe("color-text-muted")))
                    }
                }
                if schema.eckig, let kante = schema.schema.flaechen.first(where: { $0.art == .betont && $0.breite < 1 }), let oben = schema.schema.flaechen.first(where: { $0.art == .betont && $0.breite == 1 }) {
                    // Der Folienrand als ein Rahmen: eine Fläche mit Rand innen und außen, ohne Nähte zwischen den vier Seiten.
                    let aussen = CGRect(origin: .zero, size: groesse).insetBy(dx: 0.6, dy: 0.6)
                    let innen = CGRect(x: kante.breite * groesse.width, y: oben.hoehe * groesse.height,
                                       width: groesse.width * (1 - 2 * kante.breite), height: groesse.height * (1 - 2 * oben.hoehe))
                    var rahmen = Path(aussen)
                    rahmen.addRect(innen)
                    kontext.fill(rahmen, with: .color(abstandsFlaeche), style: FillStyle(eoFill: true))
                    kontext.stroke(Path(aussen), with: .color(farbe("color-accent")), lineWidth: 1.2)
                    kontext.stroke(Path(innen), with: .color(farbe("color-accent")), lineWidth: 1.2)
                }
            }
            .aspectRatio(CGFloat(FolienGeruest.breite) / CGFloat(FolienGeruest.hoehe), contentMode: .fit)
            .background(farbe("color-background"))
            .overlay {
                GeometryReader { geo in
                    ForEach(Array(schema.masse.enumerated()), id: \.offset) { _, m in
                        Text(m.text)
                            .font(.system(size: 11, weight: .bold).monospacedDigit())
                            .foregroundStyle(farbe("color-accent"))
                            .position(x: m.x * geo.size.width, y: m.y * geo.size.height)
                    }
                }
            }
            .folienRahmen()
            Text(schema.titel).font(.callout).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(schema.titel)
    }
}
