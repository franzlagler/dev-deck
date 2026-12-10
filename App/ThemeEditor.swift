import DevDeckCore
import AppKit
import SwiftUI

/// Edits a Theme of the library. At the top a bar of the groups; each group has its own sample slides
/// (only what concerns it) and below shows only its Tokens. Groups, Tokens and slides come from the domain logic
/// so that new things appear without a change here.
struct ThemeEditor: View {
    @Binding var theme: Theme
    /// "Standard" is fixed and only displayed.
    let bearbeitbar: Bool

    enum Teil: Hashable { case gruppe(TokenGruppe), vorlagen }
    @State private var teil = Teil.gruppe(.farben)
    /// Page of the sample slides when a group has several.
    @State private var seite = 0
    @State private var bereich = GestaltungsSchema.bereiche[0]
    /// Only the preview of the agenda: sample items with or without a subline. Not part of the Theme.
    @State private var agendaMitUntertitel = true

    private func folien(fuer teil: Teil) -> [Slide] {
        switch teil {
        case .gruppe(let gruppe): gruppe.musterfolien(fuer: theme)
        case .vorlagen: [GestaltungsSchema.musterfolie(fuer: bereich, agendaGleichBreit: theme.gestaltung("agenda-horizontal-width") == "equal", agendaMitUntertitel: agendaMitUntertitel)]
        }
    }

    private var folien: [Slide] { folien(fuer: teil) }

    /// Values that concern callouts – if one changes, the preview shows the callout slide.
    private var calloutWerte: [String] {
        TokenGruppe.kaesten.abschnitte.last?.tokens.map { theme.wert($0.name) } ?? []
    }

    /// Values that concern tables – if one changes, the preview shows the table slide.
    private var tabellenWerte: [String] {
        TokenGruppe.diagramme.abschnitte.last?.tokens.map { theme.wert($0.name) } ?? []
    }

    var body: some View {
        // Bar, preview with fixed height, below it a form that fills the remaining height and scrolls.
        VStack(spacing: 0) {
            // Page and group change in one step: An `onChange` would tear the preview first with the old page
            // of the new group and then with page 1 – a visible twitch.
            GruppenLeiste(teil: Binding(get: { teil }, set: { neu in
                                            guard neu != teil else { return }
                                            seite = 0
                                            teil = neu
                                        }), theme: theme)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                // Whoever changes the color or style of a callout wants to see it: the preview jumps to the callout slide.
                .onChange(of: calloutWerte) { if teil == .gruppe(.kaesten) { seite = 1 } }
                .onChange(of: tabellenWerte) { if teil == .gruppe(.diagramme) { seite = 2 } }
            Divider()
            // The sample slide framed on a calm surface; with several slides, arrows below.
            VStack(spacing: 10) {
                let schemas = TokenGruppe.abstaende.abstandsSchemas(fuer: theme)
                if teil == .gruppe(.abstaende), !schemas.isEmpty {
                    // The spacings as a scheme as in the class reference, in the true proportion to the slide.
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
            // Still images in the background so that a change immediately shows the new slide: first the sample slides of the open group, then those
            // of all others. The pause keeps typing free, every new input aborts the work.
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
                // Only values are locked, not the form: Scrolling and area selection also work with "Standard".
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
                        // Charts: The shape of the guide lines is a choice, not a value, and sits after the chart Tokens, before the tables.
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

    /// The shape of the guide lines in charts (choice, not a value).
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

/// Bar of the groups: one symbol per group, plus "Vorlagen". A dot marks contrast problems.
private struct GruppenLeiste: View {
    @Binding var teil: ThemeEditor.Teil
    let theme: Theme

    var body: some View {
        // Symbols only; the name is in the tooltip, for VoiceOver and as the heading above the values.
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

/// Shows a slide with a Theme.
struct ThemeVorschau: View {
    let theme: Theme
    let slide: Slide
    let medien: [String: Data]
    var rand: CGFloat = 16
    /// Small preview (galleries): rendered as an image, see `FolienBild`.
    var klein = false
    /// With rounded corners and hairline, e.g. in the Theme editor.
    var gerahmt = false

    /// HTML and media of the slide in the Theme, as the preview renders them.
    static func dokument(theme: Theme, slide: Slide, medien: [String: Data]) -> (html: String, medien: [String: Data]) {
        // Previews belong to the interface: language of the app (for lang and texts of the scaffold).
        let deck = Deck(sprache: String(Lokalisierung.sprache.prefix(2)), slides: [slide], medien: medien, theme: theme)
        return (FolienGeruest.dokument(fuer: slide, in: deck, platzhalter: true), deck.medienFuerAnzeige)
    }

    var body: some View {
        let (html, anzeige) = Self.dokument(theme: theme, slide: slide, medien: medien)
        Group {
            // The preview is static: It shows an image of the slide (no swapping of two WebViews, which flickers on a change). The
            // images are created in advance in the background, see `ThemeEditor`; if one is still missing, the previous one stays briefly.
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
    /// Frame of small slide previews (Vorlagen gallery, class reference): rounded corners and a hairline on a
    /// ring of its own around the image. The hairline is semi-transparent and would otherwise look
    /// different over light and dark areas of the image.
    func folienRahmen() -> some View {
        self.clipShape(.rect(cornerRadius: 5))
            .padding(1)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
    }
}

/// Arrows for the sample slides of a group, between them "1 / 2"; VoiceOver says "Musterfolie 1 von 2".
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

/// One row per Token: edit value, show check, reset to default value.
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
                    // Tokens are internal (ADR 0019): title and description instead of name.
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
                    // Only the number is changeable, the unit is fixed behind it; empty means default again.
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
                // No lock, a notice: Projectors often crop the edge.
                Label("Unter \(Int(Theme.mindestrand)) px: Beamer können den Rand abschneiden.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if token.name == "size-code" {
                // What the number yields in the body text; the lower limit of 24 px is named by the row when it applies.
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

    /// Color picker ↔ hex value of the Token (sRGB, opaque).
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

/// Number field with stepper: You only type the number, the unit (px, em) is fixed behind it; the stepper goes in
/// the Token's steps and stays within its range. Comma works like a period. While typing, only
/// complete numbers are accepted so that "1," stays put on the way to "1,5".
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

    /// The number without unit for the field.
    private func anzeige(_ wert: String) -> String {
        token.zahl(aus: wert).map { token.formatiert($0) }.map { $0.hasSuffix(token.einheit) ? String($0.dropLast(token.einheit.count)) : $0 } ?? wert
    }

    private func uebernehmen() {
        wert = token.wert(ausEingabe: text)
        text = anzeige(wert)
    }
}

/// Contrast (rule "Kontrast im Theme") in the Token form: only if something is insufficient, a short line at the top;
/// the affected Tokens themselves carry a warning sign with tooltip (see `TokenZeile`).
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
                // Custom colors and gradients of the Vorlagen: checked at every spot (ADR 0012).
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

    /// Pairs that are too weak and in which the Token is involved – as text for the tooltip.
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

/// Gestaltungsoptionen of an area (ADR 0009): selection only, plus the contrast pairs they produce.
private struct GestaltungsFormular: View {
    @Binding var theme: Theme
    @Binding var bereich: String
    @Binding var agendaMitUntertitel: Bool
    let bearbeitbar: Bool

    var body: some View {
        Form {
            // The pop-up menu "Bereich" sits alone at the top; the options follow in groups (Layout, Text, Hintergrund …).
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
                            // Sits next to the area's image (ThemeBildWahl, ADR 0029).
                            EmptyView()
                        } else {
                            // Note in the same row as its toggle: no divider in between.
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
                        // Only for the preview above: The sizes adapt depending on whether the items have a subline.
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
                // Structure and width of the agenda apply only for the direction "Waagerecht".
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

    /// Background of a Vorlage: at the top the fill as horizontal radio buttons,
    /// below it the rows of the chosen fill (ADR 0012).
    @ViewBuilder
    private func hintergrund(_ option: GestaltungsOption) -> some View {
        // The values are on the right, flush with the values of the other rows.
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
            // An earlier selection (e.g. accent) is kept as a Theme color.
            if neu == "color", let bisher = theme.eigenerHintergrund(option), bisher.art == .farbe {
                theme.hintergruende[option] = bisher
            }
            theme.gestaltungswerte[option] = neu
        }
    }

    /// Color or gradient of a Vorlage; saved only on a change.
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


/// A scheme of the spacings in the style of the class reference, but in the Theme's colors: slide, heading, text, box and the spacing
/// in the accent color. The dimensions are shown as numbers above, the title below.
struct AbstandsSchemaVorschau: View {
    let schema: AbstandsSchema
    let theme: Theme

    private func farbe(_ token: String) -> Color { Color(hex: theme.wert(token)) }
    /// Spacings are a light surface with a border in the accent color: the accent color, mixed 80 % with the slide's background.
    private var abstandsFlaeche: Color {
        let akzent = NSColor(farbe("color-accent")), grund = NSColor(farbe("color-background"))
        return Color(nsColor: akzent.blended(withFraction: 0.8, of: grund) ?? akzent)
    }

    var body: some View {
        VStack(spacing: 6) {
            Canvas { kontext, groesse in
                // Corners as in the Theme, at the scale of the slide (1920 px wide); the slide edge stays square.
                let massstab = groesse.width / CGFloat(FolienGeruest.breite)
                func ecke(_ token: String, eckig: Bool = false) -> CGFloat {
                    // At the slide's scale the corners would be tiny: They are drawn more clearly here, zero stays zero.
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
                        break   // The slide edge is drawn as one frame below.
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
                    // The slide edge as one frame: a surface with a border inside and outside, without seams between the four sides.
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
