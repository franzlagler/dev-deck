import DevDeckCore
import AppKit
import SwiftUI

/// Edits a Theme of the library. At the top a bar of the groups; each group has its own sample slides
/// (only what concerns it) and below shows only its Tokens. Groups, Tokens and slides come from the domain logic
/// so that new things appear without a change here.
struct ThemeEditor: View {
    @Binding var theme: Theme
    /// "Standard" is fixed and only displayed.
    let editable: Bool

    enum Part: Hashable { case group(TokenGroup), layouts }
    @State private var part = Part.group(.colors)
    /// Page of the sample slides when a group has several.
    @State private var page = 0
    @State private var range = DesignSchema.ranges[0]
    /// Only the preview of the agenda: sample items with or without a subline. Not part of the Theme.
    @State private var agendaWithSubtitle = true

    private func slides(`for` part: Part) -> [Slide] {
        switch part {
        case .group(let group): group.masterSlides(for: theme)
        case .layouts: [DesignSchema.sampleSlide(for: range, agendaEqualWide: theme.design("agenda-horizontal-width") == "equal", agendaWithSubtitle: agendaWithSubtitle)]
        }
    }

    private var slides: [Slide] { slides(for: part) }

    /// Values that concern callouts – if one changes, the preview shows the callout slide.
    private var calloutValues: [String] {
        TokenGroup.boxes.sections.last?.tokens.map { theme.value($0.name) } ?? []
    }

    /// Values that concern tables – if one changes, the preview shows the table slide.
    private var tablesValues: [String] {
        TokenGroup.charts.sections.last?.tokens.map { theme.value($0.name) } ?? []
    }

    var body: some View {
        // Bar, preview with fixed height, below it a form that fills the remaining height and scrolls.
        VStack(spacing: 0) {
            // Page and group change in one step: An `onChange` would tear the preview first with the old page
            // of the new group and then with page 1 – a visible twitch.
            GroupsBar(part: Binding(get: { part }, set: { new in
                                            guard new != part else { return }
                                            page = 0
                                            part = new
                                        }), theme: theme)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                // Whoever changes the color or style of a callout wants to see it: the preview jumps to the callout slide.
                .onChange(of: calloutValues) { if part == .group(.boxes) { page = 1 } }
                .onChange(of: tablesValues) { if part == .group(.charts) { page = 2 } }
            Divider()
            // The sample slide framed on a calm surface; with several slides, arrows below.
            VStack(spacing: 10) {
                let schemes = TokenGroup.spacing.spacingSchemes(for: theme)
                if part == .group(.spacing), !schemes.isEmpty {
                    // The spacings as a scheme as in the class reference, in the true proportion to the slide.
                    SpacingSchemaPreview(schema: schemes[min(page, schemes.count - 1)], theme: theme)
                    PagesArrows(count: schemes.count, page: $page)
                } else {
                    let slide = slides[min(page, slides.count - 1)]
                    ThemePreview(theme: theme, slide: slide, media: [:], margin: 0, framed: true)
                    if slides.count > 1 {
                        PagesArrows(count: slides.count, page: $page)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
            .frame(height: 280)
            .background(Color.primary.opacity(0.04))
            // Still images in the background so that a change immediately shows the new slide: first the sample slides of the open group, then those
            // of all others. The pause keeps typing free, every new input aborts the work.
            .task(id: slides.map { ThemePreview.document(theme: theme, slide: $0, media: [:]).html }) {
                try? await Task.sleep(for: .milliseconds(250))
                let other = TokenGroup.allCases.filter { $0 != .spacing && part != .group($0) }.flatMap { slides(for: .group($0)) }
                for slide in slides + other {
                    if Task.isCancelled { return }
                    let (html, display) = ThemePreview.document(theme: theme, slide: slide, media: [:])
                    _ = await SlidesImages.shared.image(html: html, media: display)
                }
            }
            Divider()
            switch part {
            case .layouts:
                // Only values are locked, not the form: Scrolling and area selection also work with "Standard".
                DesignForm(theme: $theme, range: $range, agendaWithSubtitle: $agendaWithSubtitle, editable: editable)
                    .frame(maxHeight: .infinity)
            case .group(let group):
                Form {
                    if !editable {
                        Section {
                            Label("„\(theme.displayName)“ gehört fest zur App. Dupliziere es, um ein eigenes Theme daraus zu machen.",
                                  systemImage: "lock")
                                .foregroundStyle(.secondary)
                        }
                    }
                    ContrastOverview(theme: theme)
                    ForEach(Array(group.sections.enumerated()), id: \.offset) { number, section in
                        // Charts: The shape of the guide lines is a choice, not a value, and sits after the chart Tokens, before the tables.
                        if group == .charts, number == 1 { guidesForm }
                        Section {
                            ForEach(section.tokens, id: \.name) { token in
                                TokenLine(token: token, theme: $theme)
                                    .disabled(!editable)
                            }
                        } header: {
                            Text(section.title ?? group.name)
                        } footer: {
                            if let footnote = section.footnote {
                                Text(footnote).font(.caption).foregroundStyle(.secondary)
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
    @ViewBuilder private var guidesForm: some View {
        if let guides = DesignSchema.option("chart-grid") {
            Section {
                Picker("Form der Hilfslinien", selection: Binding(get: { theme.design(guides.name) },
                                                                  set: { theme.designValues[guides.name] = $0 })) {
                    ForEach(guides.selection, id: \.value) { Text($0.title).tag($0.value) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(!editable)
            } header: {
                Text("Form der Hilfslinien")
            } footer: {
                Text("Bestimmt, wie die Linien hinter den Werten in Balken- und Donutdiagrammen aussehen: keine, gepunktet, gestrichelt oder durchgezogen. Die Linien in Tabellen sind immer durchgezogen.")
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
    }

    static func symbol(_ group: TokenGroup) -> String {
        switch group {
        case .colors: "paintpalette"
        case .font: "textformat"
        case .sizes: "textformat.size"
        case .spacing: "arrow.left.and.right"
        case .boxes: "square.on.circle"
        case .charts: "chart.bar"
        case .code: "chevron.left.forwardslash.chevron.right"
        }
    }
}

/// Bar of the groups: one symbol per group, plus "Vorlagen". A dot marks contrast problems.
private struct GroupsBar: View {
    @Binding var part: ThemeEditor.Part
    let theme: Theme

    var body: some View {
        // Symbols only; the name is in the tooltip, for VoiceOver and as the heading above the values.
        bar(withNames: false)
            .frame(maxWidth: .infinity)
    }

    private func bar(withNames: Bool) -> some View {
        HStack(spacing: 2) {
            ForEach(TokenGroup.allCases, id: \.self) { group in
                let problems = group.tokens.contains { !ContrastOverview.problems(of: $0.name, in: theme).isEmpty }
                button(.group(group), name: group.name, symbol: ThemeEditor.symbol(group), warning: problems, withNames: withNames)
            }
            button(.layouts, name: String(localized: "Vorlagen"), symbol: "widget.extralarge",
                  warning: !theme.backgroundProblems.isEmpty, withNames: withNames)
        }
    }

    private func button(_ target: ThemeEditor.Part, name: String, symbol: String, warning: Bool, withNames: Bool) -> some View {
        let active = part == target
        return Button { part = target } label: {
            VStack(spacing: 3) {
                Image(systemName: symbol)
                    .font(.system(size: 17))
                    .frame(height: 20)
                    .overlay(alignment: .topTrailing) {
                        if warning {
                            Circle().fill(.orange).frame(width: 7, height: 7).offset(x: 6, y: -3)
                        }
                    }
                if withNames { Text(name).font(.caption).lineLimit(1).fixedSize() }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .foregroundStyle(active ? Color.accentColor : .secondary)
            .background(active ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 7))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(name)
        .accessibilityLabel(name)
        .accessibilityValue(warning ? String(localized: "Kontrastproblem") : "")
        .accessibilityAddTraits(active ? .isSelected : [])
    }
}

/// Shows a slide with a Theme.
struct ThemePreview: View {
    let theme: Theme
    let slide: Slide
    let media: [String: Data]
    var margin: CGFloat = 16
    /// Small preview (galleries): rendered as an image, see `FolienBild`.
    var lowercase = false
    /// With rounded corners and hairline, e.g. in the Theme editor.
    var framed = false

    /// HTML and media of the slide in the Theme, as the preview renders them.
    static func document(theme: Theme, slide: Slide, media: [String: Data]) -> (html: String, media: [String: Data]) {
        // Previews belong to the interface: language of the app (for lang and texts of the scaffold).
        let deck = Deck(language: String(Localization.language.prefix(2)), slides: [slide], media: media, theme: theme)
        return (SlidesScaffold.document(for: slide, in: deck, placeholder: true), deck.mediaForDisplay)
    }

    var body: some View {
        let (html, display) = Self.document(theme: theme, slide: slide, media: media)
        Group {
            // The preview is static: It shows an image of the slide (no swapping of two WebViews, which flickers on a change). The
            // images are created in advance in the background, see `ThemeEditor`; if one is still missing, the previous one stays briefly.
            if lowercase {
                SlidesImage(html: html, media: display)
            } else {
                SlidesImage(html: html, media: display)
                    .clipShape(.rect(cornerRadius: framed ? 6 : 0))
                    .overlay {
                        if framed { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                    }
            }
        }
            .padding(margin)
            .frame(maxWidth: .infinity)
            .accessibilityLabel("Vorschau mit dem Theme \(theme.displayName)")
    }
}

extension View {
    /// Frame of small slide previews (Vorlagen gallery, class reference): rounded corners and a hairline on a
    /// ring of its own around the image. The hairline is semi-transparent and would otherwise look
    /// different over light and dark areas of the image.
    func slidesFrame() -> some View {
        self.clipShape(.rect(cornerRadius: 5))
            .padding(1)
            .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .controlBackgroundColor)))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
    }
}

/// Arrows for the sample slides of a group, between them "1 / 2"; VoiceOver says "Musterfolie 1 von 2".
private struct PagesArrows: View {
    let count: Int
    @Binding var page: Int

    var body: some View {
        HStack(spacing: 12) {
            Button("Vorige Musterfolie", systemImage: "chevron.left") { page -= 1 }
                .disabled(page == 0)
            Text(verbatim: "\(page + 1) / \(count)")
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .accessibilityLabel("Musterfolie \(page + 1) von \(count)")
            Button("Nächste Musterfolie", systemImage: "chevron.right") { page += 1 }
                .disabled(page >= count - 1)
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}

/// One row per Token: edit value, show check, reset to default value.
private struct TokenLine: View {
    let token: TokenDefinition
    @Binding var theme: Theme

    private var input: Binding<String> {
        Binding(get: { theme.values[token.name] ?? token.defaultValue },
                set: { theme.values[token.name] = $0 })
    }

    private var message: String? {
        theme.values[token.name].flatMap { token.check($0) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    // Tokens are internal (ADR 0019): title and description instead of name.
                    Text(token.editorTitle)
                    if !token.descriptionText.isEmpty {
                        Text(token.descriptionText).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                let problems = ContrastOverview.problems(of: token.name, in: theme)
                if !problems.isEmpty {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .foregroundStyle(.orange)
                        .help(problems.joined(separator: "\n"))
                        .accessibilityLabel(String(localized: "Kontrastproblem"))
                        .accessibilityValue(problems.joined(separator: ", "))
                }
                if token.kind == .color {
                    ColorPicker("Farbe wählen", selection: color, supportsOpacity: false)
                        .labelsHidden()
                        .accessibilityLabel(token.titleText)
                }
                if token.kind == .fontWeight {
                    Picker(token.titleText, selection: Binding(get: { theme.value(token.name) },
                                                          set: { theme.values[token.name] = $0 })) {
                        ForEach(Self.fontWeights, id: \.0) { value, name in Text("\(value) – \(name)").tag(value) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("Schriftstärke der Überschriften")
                } else if token.kind == .calloutStyle {
                    WidthSegments(title: token.editorTitle,
                                   segments: CalloutStyle.allCases.map { .init(value: $0.value, name: $0.name) },
                                   selection: Binding(get: { theme.value(token.name) }, set: { theme.values[token.name] = $0 }))
                        .frame(width: 240)
                } else if token.kind == .selection {
                    Picker(token.editorTitle, selection: Binding(get: { theme.value(token.name) }, set: { theme.values[token.name] = $0 })) {
                        ForEach(TokenSchema.selection[token.name] ?? [], id: \.value) { Text($0.name).tag($0.value) }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel(token.titleText)
                } else if token.kind == .ratio {
                    Picker(token.titleText, selection: Binding(get: { theme.value(token.name) },
                                                          set: { theme.values[token.name] = $0 })) {
                        ForEach(TypoScale.ratios, id: \.value) { v in
                            Text(v.name).tag(v.value)
                        }
                    }
                    .labelsHidden()
                    .fixedSize()
                    .accessibilityLabel("Verhältnis der Typo-Skala")
                } else if token.withStepper {
                    // Only the number is changeable, the unit is fixed behind it; empty means default again.
                    NumberField(token: token,
                             value: Binding(get: { theme.values[token.name] ?? theme.value(token.name) },
                                           set: { theme.values[token.name] = $0.isEmpty ? nil : $0 }))
                } else {
                    TextField(token.titleText, text: input)
                        .labelsHidden()
                        .font(.body.monospaced())
                        .frame(width: token.kind == .font ? 260 : 110)
                        .accessibilityLabel(token.titleText)
                }
                Button("Standard", systemImage: "arrow.uturn.backward") { theme.values[token.name] = nil }
                    .labelStyle(.iconOnly)
                    .disabled(theme.values[token.name] == nil)
                    .help(token.inheritsOf.map { "Wieder wie „\(TokenSchema.titleText($0))“" } ?? "Auf den Standardwert \(token.defaultValue) zurücksetzen")
            }
            if token.name == "space-slide", theme.slideMarginToNarrow {
                // No lock, a notice: Projectors often crop the edge.
                Label("Unter \(Int(Theme.minimumMargin)) px: Beamer können den Rand abschneiden.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if token.name == "size-code" {
                // What the number yields in the body text; the lower limit of 24 px is named by the row when it applies.
                let code = theme.codeSize
                Text(code.atMinimum ? "Untergrenze: \(Int(code.px)) px im Fließtext" : "Ergibt \(Int(code.px.rounded())) px im Fließtext")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(code.atMinimum ? Color.orange : Color.secondary)
            }
            if let message {
                Label("\(message) Es gilt der Standardwert.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
    }

    private static let fontWeights = [("100", "Thin"), ("200", "Extra Light"), ("300", "Light"), ("400", "Regular"),
                                          ("500", "Medium"), ("600", "Semibold"), ("700", "Bold"), ("800", "Extra Bold"), ("900", "Black")]

    /// Color picker ↔ hex value of the Token (sRGB, opaque).
    private var color: Binding<Color> {
        Binding(
            get: {
                let f = Color(css: theme.value(token.name)) ?? Color(red: 0, green: 0, blue: 0)
                return Color(.sRGB, red: Double(f.red) / 255, green: Double(f.green) / 255, blue: Double(f.blue) / 255)
            },
            set: { new in
                guard let ns = NSColor(new).usingColorSpace(.sRGB) else { return }
                let f = Color(red: Int((ns.redComponent * 255).rounded()),
                              green: Int((ns.greenComponent * 255).rounded()),
                              blue: Int((ns.blueComponent * 255).rounded()))
                theme.values[token.name] = f.hex
            })
    }
}

/// Number field with stepper: You only type the number, the unit (px, em) is fixed behind it; the stepper goes in
/// the Token's steps and stays within its range. Comma works like a period. While typing, only
/// complete numbers are accepted so that "1," stays put on the way to "1,5".
private struct NumberField: View {
    let token: TokenDefinition
    @Binding var value: String
    @State private var text = ""
    @FocusState private var focus: Bool

    private var number: Binding<Double> {
        Binding(get: { token.number(from: value) ?? token.number(from: token.defaultValue) ?? 0 },
                set: { new in
                    value = token.formatted(new)
                    text = display(value)
                })
    }

    var body: some View {
        HStack(spacing: 4) {
            TextField(token.editorTitle, text: $text)
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .font(.body.monospacedDigit())
                .focused($focus)
                .onSubmit(adopt)
                .onChange(of: text) { _, new in
                    let newValue = token.value(fromInput: new)
                    if !newValue.isEmpty, !new.hasSuffix(","), !new.hasSuffix("."), new != "-" { value = newValue }
                }
                .onChange(of: focus) { _, active in if !active { adopt() } }
                .accessibilityLabel(token.unit == "px" ? String(localized: "\(token.editorTitle) in Pixeln") : token.editorTitle)
            if !token.unit.isEmpty {
                Text(verbatim: token.unit)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            if let range = token.range, let step = token.step {
                Stepper(token.editorTitle, value: number, in: range, step: step)
                    .labelsHidden()
            }
        }
        .frame(width: 130)
        .onAppear { text = display(value) }
        .onChange(of: value) { _, new in if !focus { text = display(new) } }
    }

    /// The number without unit for the field.
    private func display(_ value: String) -> String {
        token.number(from: value).map { token.formatted($0) }.map { $0.hasSuffix(token.unit) ? String($0.dropLast(token.unit.count)) : $0 } ?? value
    }

    private func adopt() {
        value = token.value(fromInput: text)
        text = display(value)
    }
}

/// Contrast (rule "Kontrast im Theme") in the Token form: only if something is insufficient, a short line at the top;
/// the affected Tokens themselves carry a warning sign with tooltip (see `TokenZeile`).
struct ContrastOverview: View {
    let theme: Theme

    private var count: Int {
        theme.contrastPairs.filter { Self.contrast($0, theme) < $0.minimum }.count + theme.backgroundProblems.count
    }

    var body: some View {
        if count > 0 {
            Section {
                Label(count == 1 ? String(localized: "1 Kontrastproblem – das betroffene Token ist markiert.")
                                  : String(localized: "\(count) Kontrastprobleme – die betroffenen Tokens sind markiert."),
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                // Custom colors and gradients of the Vorlagen: checked at every spot (ADR 0012).
                ForEach(Array(theme.backgroundProblems.enumerated()), id: \.offset) { _, problem in
                    Text("\(DesignSchema.rangeName(problem.range)): \(problem.message)")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
        }
    }

    static func contrast(_ pair: ContrastPair, _ theme: Theme) -> Double {
        guard let v = Color(css: theme.value(pair.foreground)), let h = Color(css: theme.value(pair.background)) else { return 0 }
        return v.contrast(to: h)
    }

    /// Pairs that are too weak and in which the Token is involved – as text for the tooltip.
    static func problems(of token: String, in theme: Theme) -> [String] {
        theme.contrastPairs.compactMap { pair in
            guard pair.foreground == token || pair.background == token else { return nil }
            let `is` = contrast(pair, theme)
            guard `is` < pair.minimum else { return nil }
            let partner = pair.foreground == token ? pair.background : pair.foreground
            let text = String(localized: "Mit „\(TokenSchema.titleText(partner))“: \(String(format: "%.2f", `is`)) : 1, nötig \(pair.minimum == 3 ? "3" : "4.5") : 1")
            return text + (pair.reasonText.map { " (\($0))" } ?? "")
        }
    }
}

/// Gestaltungsoptionen of an area (ADR 0009): selection only, plus the contrast pairs they produce.
private struct DesignForm: View {
    @Binding var theme: Theme
    @Binding var range: String
    @Binding var agendaWithSubtitle: Bool
    let editable: Bool

    var body: some View {
        Form {
            // The pop-up menu "Bereich" sits alone at the top; the options follow in groups (Layout, Text, Hintergrund …).
            Section {
                Picker("Bereich", selection: $range) {
                    ForEach(DesignSchema.rangesInLayouts, id: \.self) { Text(DesignSchema.rangeName($0)).tag($0) }
                }
            }
            ForEach(DesignSchema.groups(in: range), id: \.identifier) { group in
                Section(group.title) {
                    ForEach(group.options, id: \.name) { option in
                        if option.name.hasSuffix("-background") {
                            background(option)
                                .disabled(!editable)
                        } else if option.isImageSetting {
                            // Sits next to the area's image (ThemeBildWahl, ADR 0029).
                            EmptyView()
                        } else {
                            // Note in the same row as its toggle: no divider in between.
                            VStack(alignment: .leading, spacing: 4) {
                                line(option)
                                    .disabled(!editable)
                                if option.name == "agenda-horizontal-width" {
                                    Text("„Gleich breit“ passt nur, wenn die Einträge ungefähr gleich lang sind. Sonst wähle „Nach Inhalt“.")
                                        .font(.caption).foregroundStyle(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                            if option.name.hasSuffix("-background-image"), theme.design(option.name) == "image" {
                                ThemeImageChoice(theme: $theme, option: option.name, range: range)
                                    .disabled(!editable)
                            }
                        }
                    }
                    if group.identifier == "arrangement" {
                        // Only for the preview above: The sizes adapt depending on whether the items have a subline.
                        Picker("Beispiel", selection: $agendaWithSubtitle) {
                            Text("Mit Unterzeile").tag(true)
                            Text("Ohne Unterzeile").tag(false)
                        }
                        .pickerStyle(.segmented)
                        .help("Nur die Vorschau: Eine Agenda ohne Unterzeilen zeigt größere Haupttexte.")
                    }
                }
            }
            let problems = theme.contrastPairs.filter { ($0.reason ?? "").hasPrefix(range) && !satisfies($0) }
            let backgroundProblems = theme.backgroundProblems.filter { $0.range == range }
            if !problems.isEmpty || !backgroundProblems.isEmpty {
                Section("Kontrast") {
                    ForEach(Array(problems.enumerated()), id: \.offset) { _, pair in
                        Label("\(TokenSchema.titleText(pair.foreground)) auf \(TokenSchema.titleText(pair.background)): \(String(format: "%.2f", contrast(pair))) : 1, nötig \(pair.minimum == 3 ? "3" : "4.5") : 1",
                              systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                    ForEach(Array(backgroundProblems.enumerated()), id: \.offset) { _, problem in
                        Label(problem.message, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(.orange)
                    }
                }
            }
        }
        .formStyle(.grouped)
        .environment(\.inForm, true)
    }

    @ViewBuilder
    private func line(_ option: DesignOption) -> some View {
        if let maxCharacter = option.maxCharacter {
            let active = theme.design("agenda-numbers") == "custom"
            TextField(option.title, text: Binding(
                get: { theme.designValues[option.name] ?? option.defaultValue },
                set: { theme.designValues[option.name] = $0 }))
                .disabled(!active)
                .help(active ? "Bis zu \(maxCharacter) Zeichen. {n} steht für die Zahl, z. B. No. {n} oder // {n}; ohne {n} ein festes Zeichen wie → ▸ ●. Wird nicht vorgelesen."
                            : "Wähle bei „Zählweise“ „Eigenes Format“.")
        } else {
            let selection = Binding(get: { theme.design(option.name) },
                                  set: { theme.designValues[option.name] = $0 })
            if option.selection.count <= 3 {
                // Structure and width of the agenda apply only for the direction "Waagerecht".
                let locked = ["agenda-horizontal-layout", "agenda-horizontal-width"].contains(option.name) && theme.design("agenda-direction") != "horizontal"
                Picker(option.title, selection: selection) {
                    ForEach(option.selection, id: \.value) { Text($0.title).tag($0.value) }
                }
                .pickerStyle(.segmented)
                .disabled(locked)
                .help(locked ? String(localized: "Wähle bei „Richtung“ „Waagerecht“.") : "")
            } else {
                Picker(option.title, selection: selection) {
                    ForEach(option.selection, id: \.value) { Text($0.title).tag($0.value) }
                }
            }
        }
    }

    /// Background of a Vorlage: at the top the fill as horizontal radio buttons,
    /// below it the rows of the chosen fill (ADR 0012).
    @ViewBuilder
    private func background(_ option: DesignOption) -> some View {
        // The values are on the right, flush with the values of the other rows.
        HStack {
            Text(option.title)
            Spacer()
            Picker(option.title, selection: backgroundChoice(option.name)) {
                ForEach(option.selection, id: \.value) { Text($0.title).tag($0.value) }
            }
            .labelsHidden()
            .pickerStyle(.radioGroup)
            .horizontalRadioGroupLayout()
            .fixedSize()
        }
        if theme.backgroundChoice(option.name) == "image" {
            ThemeImageChoice(theme: $theme, option: option.name, range: range)
                .disabled(!editable)
        } else {
            BackgroundColors(background: ownBackground(option.name), theme: theme)
        }
    }

    private func backgroundChoice(_ option: String) -> Binding<String> {
        Binding { theme.backgroundChoice(option) } set: { new in
            // An earlier selection (e.g. accent) is kept as a Theme color.
            if new == "color", let before = theme.ownBackground(option), before.kind == .color {
                theme.backgrounds[option] = before
            }
            theme.designValues[option] = new
        }
    }

    /// Color or gradient of a Vorlage; saved only on a change.
    private func ownBackground(_ option: String) -> Binding<Background> {
        Binding {
            theme.ownBackground(option) ?? .color("var(--color-background)")
        } set: { theme.backgrounds[option] = $0 }
    }

    private func contrast(_ pair: ContrastPair) -> Double {
        guard let v = Color(css: theme.value(pair.foreground)), let h = Color(css: theme.value(pair.background)) else { return 0 }
        return v.contrast(to: h)
    }

    private func satisfies(_ pair: ContrastPair) -> Bool { contrast(pair) >= pair.minimum }
}


/// A scheme of the spacings in the style of the class reference, but in the Theme's colors: slide, heading, text, box and the spacing
/// in the accent color. The dimensions are shown as numbers above, the title below.
struct SpacingSchemaPreview: View {
    let schema: SpacingSchema
    let theme: Theme

    private func color(_ token: String) -> Color { Color(hex: theme.value(token)) }
    /// Spacings are a light surface with a border in the accent color: the accent color, mixed 80 % with the slide's background.
    private var spacingArea: Color {
        let accent = NSColor(color("color-accent")), reason = NSColor(color("color-background"))
        return Color(nsColor: accent.blended(withFraction: 0.8, of: reason) ?? accent)
    }

    var body: some View {
        VStack(spacing: 6) {
            Canvas { context, size in
                // Corners as in the Theme, at the scale of the slide (1920 px wide); the slide edge stays square.
                let scale = size.width / CGFloat(SlidesScaffold.width)
                func corner(_ token: String, angular: Bool = false) -> CGFloat {
                    // At the slide's scale the corners would be tiny: They are drawn more clearly here, zero stays zero.
                    let value = Double(theme.value(token).dropLast(2)) ?? 0
                    return angular || value <= 0 ? 0 : max(3, value * scale * 2)
                }
                let lowercase = corner("radius-small"), upper = corner("radius"), stripe = corner("radius-small", angular: schema.angular)
                for f in schema.schema.areas {
                    let r = CGRect(x: f.x * size.width, y: f.y * size.height, width: f.width * size.width, height: f.height * size.height)
                    switch f.kind {
                    case .strich:
                        var out = Path()
                        out.move(to: r.origin)
                        out.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
                        context.stroke(out, with: .color(color("color-accent")), style: StrokeStyle(lineWidth: 1.8, lineCap: .round))
                    case .target:
                        context.stroke(Path(r), with: .color(color("color-text-muted")), style: StrokeStyle(lineWidth: 1.2, dash: [4, 3]))
                    case .emphasized where schema.angular:
                        break   // The slide edge is drawn as one frame below.
                    case .emphasized:
                        let form = Path(roundedRect: r.insetBy(dx: 0.6, dy: 0.6), cornerRadius: min(stripe, r.width / 2, r.height / 2))
                        context.fill(form, with: .color(spacingArea))
                        context.stroke(form, with: .color(color("color-accent")), lineWidth: 1.2)
                    case .box:
                        let form = Path(roundedRect: r, cornerRadius: upper)
                        let (area, frame) = ("color-surface", "color-box-border")
                        context.fill(form, with: .color(color(area)))
                        context.stroke(form, with: .color(color(frame)), lineWidth: 1.2)
                    case .content:
                        context.fill(Path(roundedRect: r, cornerRadius: lowercase), with: .color(color("color-text-muted")))
                    default:
                        context.fill(Path(roundedRect: r, cornerRadius: lowercase), with: .color(color("color-text-muted")))
                    }
                }
                if schema.angular, let edge = schema.schema.areas.first(where: { $0.kind == .emphasized && $0.width < 1 }), let up = schema.schema.areas.first(where: { $0.kind == .emphasized && $0.width == 1 }) {
                    // The slide edge as one frame: a surface with a border inside and outside, without seams between the four sides.
                    let outer = CGRect(origin: .zero, size: size).insetBy(dx: 0.6, dy: 0.6)
                    let inside = CGRect(x: edge.width * size.width, y: up.height * size.height,
                                       width: size.width * (1 - 2 * edge.width), height: size.height * (1 - 2 * up.height))
                    var frame = Path(outer)
                    frame.addRect(inside)
                    context.fill(frame, with: .color(spacingArea), style: FillStyle(eoFill: true))
                    context.stroke(Path(outer), with: .color(color("color-accent")), lineWidth: 1.2)
                    context.stroke(Path(inside), with: .color(color("color-accent")), lineWidth: 1.2)
                }
            }
            .aspectRatio(CGFloat(SlidesScaffold.width) / CGFloat(SlidesScaffold.height), contentMode: .fit)
            .background(color("color-background"))
            .overlay {
                GeometryReader { geo in
                    ForEach(Array(schema.dimensions.enumerated()), id: \.offset) { _, m in
                        Text(m.text)
                            .font(.system(size: 11, weight: .bold).monospacedDigit())
                            .foregroundStyle(color("color-accent"))
                            .position(x: m.x * geo.size.width, y: m.y * geo.size.height)
                    }
                }
            }
            .slidesFrame()
            Text(schema.title).font(.callout).foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(schema.title)
    }
}
