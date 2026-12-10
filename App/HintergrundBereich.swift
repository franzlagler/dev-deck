import DevDeckCore
import AppKit
import ImageIO
import SwiftUI

/// Background of a slide in the inspector (ADR 0012), as rows of a group in the Format section: at the top the fill as a pop-up menu, below it
/// only the rows of the chosen fill, label on the left and value on the right as with the other options.
struct BackgroundRange: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumAdd: () -> Void

    enum Choice: Hashable {
        case theme, color, gradient, image
    }

    private var background: Background? { slide.background }

    var body: some View {
        Picker("Füllung", selection: choice) {
            Text("Wie im Theme").tag(Choice.theme)
            Text("Farbe").tag(Choice.color)
            Text("Verlauf").tag(Choice.gradient)
            Text("Bild").tag(Choice.image)
        }
        switch choice.wrappedValue {
        case .theme:
            ThemeBackground(deck: deck, slide: $slide, mediumAdd: mediumAdd)
        case .color, .gradient:
            ColorBackground(background: Binding { slide.background ?? .color("var(--color-surface)") }
                                                 set: { slide.background = $0 },
                            theme: deck.theme)
        case .image:
            ImageBackground(deck: deck, slide: $slide, mediumAdd: mediumAdd)
        }
        if deck.imageData(for: slide) != nil {
            LegibilityChoice(deck: deck, slide: $slide)
        }
    }

    private var choice: Binding<Choice> {
        Binding {
            switch background?.kind {
            case nil: .theme
            case .color?: .color
            case .gradient?: .gradient
            case .image?: .image
            }
        } set: { new in
            slide.background = preset(for: new)
        }
    }

    /// When the fill changes, what fits is kept: the first color, a chosen image.
    /// Defaults are Theme colors as a reference, so that they follow the Theme.
    private func preset(`for` choice: Choice) -> Background? {
        let before = background?.kind == .image ? [] : (background?.colors ?? [])
        switch choice {
        case .theme: return nil
        case .color: return .color(before.first ?? "var(--color-surface)")
        case .gradient:
            if before.count == 2 { return .gradient(before[0], before[1], direction: background?.direction ?? .byBottom) }
            return .gradient(before.first ?? "var(--color-heading)", "var(--color-accent)")
        case .image:
            return Background(kind: .image, medium: background?.medium, display: background?.display ?? .fill)
        }
    }
}

/// Small label above a value.
private struct Label: View {
    let text: LocalizedStringResource
    init(_ text: LocalizedStringResource) { self.text = text }

    var body: some View {
        Text(text)
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .padding(.top, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// Short note with ⓘ; the full text is in the tooltip and for VoiceOver.
private struct ShortHint: View {
    let short: LocalizedStringResource
    let long: LocalizedStringResource

    var body: some View {
        Label { Text(short) } icon: { Image(systemName: "info.circle") }
            .font(.callout)
            .foregroundStyle(.secondary)
            .help(String(localized: long))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: long))
    }
}

/// "Wie im Theme": what the Theme provides, and if it provides an image, the choice of the image.
private struct ThemeBackground: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumAdd: () -> Void
    @State private var selectionOpen = false

    var body: some View {
        LabeledContent("Aktuell") {
            Text(deck.theme.backgroundName(for: slide)).foregroundStyle(.secondary)
        }
        if deck.theme.providesImageBefore(for: slide) {
            let withThemeImage = deck.theme.themeImage(for: slide) != nil
            LabeledContent("Bild") {
                Button(withThemeImage ? "Eigenes Bild wählen …" : "Bild wählen …") { selectionOpen = true }
                    .popover(isPresented: $selectionOpen, arrowEdge: .leading) {
                        BackgroundSelection(deck: deck, current: nil) { name in
                            selectionOpen = false
                            slide.background = .image(name)
                        } mediumAdd: {
                            selectionOpen = false
                            mediumAdd()
                        }
                    }
            }
            if withThemeImage {
                ShortHint(short: "Zeigt das Bild des Themes",
                            long: "Die Folie zeigt das Hintergrundbild aus dem Theme. Ein eigenes Bild hat Vorrang; mit „Wie im Theme“ kehrt die Folie zum Bild des Themes zurück.")
            } else {
                ShortHint(short: "Bis dahin ein Platzhalter",
                            long: "Das Theme sieht hier ein Hintergrundbild vor, hat aber keines. Bis du eines wählst, zeigt die Bearbeitung einen Platzhalter; in Präsentation und Export steht die Hintergrundfarbe.")
            }
        }
    }
}

/// Color or gradient: contrast, then per color a grid of the Theme colors including a custom color.
private struct ColorBackground: View {
    @Binding var background: Background
    let theme: Theme

    var body: some View {
        ContrastStatus(background: background, theme: theme)
        if background.kind == .gradient {
            // The colors are a grid that wraps: The label sits above, the rest are rows like the others.
            VStack(alignment: .leading, spacing: 8) {
                Text("Von").foregroundStyle(.secondary)
                ColorGrid(value: color(0), theme: theme)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Bis").foregroundStyle(.secondary)
                    Spacer()
                    // Swapping belongs to the colors: to the right of "Bis".
                    Button("Tauschen", systemImage: "arrow.up.arrow.down") { background.colors.reverse() }
                        .buttonStyle(.borderless)
                        .help("Von- und Bis-Farbe tauschen")
                        .accessibilityLabel("Farben tauschen")
                }
                ColorGrid(value: color(1), theme: theme)
            }
            Picker("Richtung", selection: $background.direction) {
                ForEach(Background.Direction.allCases, id: \.self) { Label($0.name, systemImage: Self.symbol($0)).tag($0) }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("Farbe").foregroundStyle(.secondary)
                ColorGrid(value: color(0), theme: theme)
            }
        }
    }

    static func symbol(_ direction: Background.Direction) -> String {
        switch direction {
        case .byBottom: "arrow.down"
        case .byRight: "arrow.right"
        case .diagonal: "arrow.down.right"
        case .circle: "circle.circle"
        }
    }

    private func color(_ index: Int) -> Binding<String> {
        Binding {
            background.colors.indices.contains(index) ? background.colors[index] : "#ffffff"
        } set: { new in
            if background.colors.indices.contains(index) { background.colors[index] = new }
        }
    }
}

/// Theme colors as dots that wrap onto the next line; below them the custom color with the color picker.
private struct ColorGrid: View {
    @Binding var value: String
    let theme: Theme

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 22, maximum: 22), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(Background.suggestions(for: theme), id: \.self) { suggestion in
                let selected = suggestion.value == value
                Button { value = suggestion.value } label: {
                    Circle()
                        .fill(Color(hex: suggestion.hex))
                        .frame(width: 20, height: 20)
                        .overlay { Circle().strokeBorder(.separator) }
                        .overlay {
                            if selected { Circle().strokeBorder(Color.accentColor, lineWidth: 2).padding(-3) }
                        }
                }
                .buttonStyle(.plain)
                .help("Theme-Farbe \(suggestion.name) – zieht mit dem Theme mit")
                .accessibilityLabel("Theme-Farbe \(suggestion.name)")
                .accessibilityAddTraits(selected ? .isSelected : [])
            }
        }
        HStack(spacing: 8) {
            ColorPicker("Eigene Farbe", selection: color, supportsOpacity: false)
                .labelsHidden()
                .help("Eigene Farbe wählen")
            Text(Background.name(of: value, theme: theme))
                .font(.callout.monospaced()).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
                .accessibilityHidden(true)
        }
    }

    private var color: Binding<Color> {
        Binding { Color(hex: Background.color(value, theme: theme)?.hex ?? "#808080") } set: { new in
            if let hex = new.hex, hex != Background.color(value, theme: theme)?.hex { value = hex }
        }
    }
}

/// No value for a gradient: The app only sees samples, not every spot – it asks to check for yourself.
private struct GradientHint: View {
    var body: some View {
        Label("Prüfe selbst, ob der Text überall gut lesbar ist.", systemImage: "circle.lefthalf.striped.horizontal")
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .help("Bei einem Verlauf kann die App nicht jede Stelle sicher beurteilen. Wähle im Zweifel hellere oder dunklere Farben.")
    }
}

/// Contrast as one row: green with the smallest value and the text, otherwise orange.
private struct ContrastStatus: View {
    let background: Background
    let theme: Theme

    var body: some View {
        let font = background.fontColors(for: theme)
        let contrast = background.contrast(for: theme).map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–"
        Group {
            if background.kind == .gradient {
                GradientHint()
            } else if let font {
                Label(font == .theme ? "\(contrast) : 1 · Schrift wie im Theme" : "\(contrast) : 1 · Schrift wie auf Akzent",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label("Zu wenig Kontrast (bestenfalls \(contrast) : 1)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(background.kind == .gradient
                          ? "Keine Schriftfarbe des Themes erreicht an jeder Stelle des Verlaufs 4,5 : 1. Wähle hellere oder dunklere Farben."
                          : "Keine Schriftfarbe des Themes erreicht 4,5 : 1. Wähle eine hellere oder dunklere Farbe.")
            }
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Image: protection of the text, the chosen medium, presentation.
private struct ImageBackground: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumAdd: () -> Void
    @State private var selectionOpen = false

    private var medium: String? { slide.background?.medium }

    var body: some View {
        LabeledContent("Bild") {
          HStack(spacing: 8) {
            Group {
                if let medium, let data = deck.media[medium], let image = NSImage(data: data) {
                    Image(nsImage: image).resizable().scaledToFill()
                } else {
                    Image(systemName: "photo").foregroundStyle(.tertiary).accessibilityHidden(true)
                }
            }
            .frame(width: 48, height: 27)
            .clipShape(.rect(cornerRadius: 4))
            .background(.quaternary, in: .rect(cornerRadius: 4))
            .accessibilityHidden(true)
            Text(medium ?? String(localized: "Keines"))
                .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
            Button(medium == nil ? "Wählen …" : "Ändern …") { selectionOpen = true }
                .popover(isPresented: $selectionOpen, arrowEdge: .leading) {
                    BackgroundSelection(deck: deck, current: medium) { name in
                        selectionOpen = false
                        slide.background?.medium = name
                    } mediumAdd: {
                        selectionOpen = false
                        mediumAdd()
                    }
                }
          }
        }
        Picker("Darstellung", selection: display) {
            ForEach(Background.Display.allCases, id: \.self) { Text($0.name).tag($0) }
        }
        ShortHint(short: "Immer dekorativ",
                    long: "Das Bild ist immer dekorativ. Den Kontrast zum Text sichert die App: auf Titelfolie, Section und Statement mit Kasten oder Schleier, auf allen anderen Folien mit einem Schleier über die ganze Folie. Ein Medium lässt sich auch auf die Vorschau ziehen.")
    }

    private var display: Binding<Background.Display> {
        Binding { slide.background?.display ?? .fill } set: { slide.background?.display = $0 }
    }
}

/// Color or gradient of a Vorlage in the Theme editor (form with label on the left).
struct BackgroundColors: View {
    @Binding var background: Background
    let theme: Theme

    var body: some View {
        // For a gradient the note comes before the colors, without a divider between them; the "Kontrast" row with a value exists only
        // for a solid-color surface.
        if background.kind == .gradient {
            GradientHint().listRowSeparator(.hidden)
        }
        if background.kind == .gradient {
            ColorLine(title: "Von", value: color(0), theme: theme)
            ColorLine(title: "Bis", value: color(1), theme: theme)
            Line("Richtung") {
                Picker("Richtung", selection: $background.direction) {
                    ForEach(Background.Direction.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
                Button("Farben tauschen", systemImage: "arrow.left.arrow.right") { background.colors.reverse() }
                    .labelStyle(.iconOnly)
                    .help("Farben tauschen")
            }
        } else {
            ColorLine(title: "Farbe", value: color(0), theme: theme)
        }
        if background.kind != .gradient { ContrastLine(background: background, theme: theme) }
    }

    private func color(_ index: Int) -> Binding<String> {
        Binding {
            background.colors.indices.contains(index) ? background.colors[index] : "#ffffff"
        } set: { new in
            if background.colors.indices.contains(index) { background.colors[index] = new }
        }
    }
}

// MARK: - Rows

/// A row of the description list: label on the left with a fixed width, value on the right.
/// In a form (Theme editor), `LabeledContent` takes care of the columns.
struct Line<Content: View>: View {
    let title: String
    let content: Content
    @Environment(\.inForm) private var inForm

    /// Label in the app language (is extracted and translated).
    init(_ title: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.title = String(localized: title)
        self.content = content()
    }

    /// Already translated label, e.g. from the domain logic.
    @_disfavoredOverload
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    /// Row without a label, flush with the values (e.g. a note).
    init(@ViewBuilder content: () -> Content) {
        self.title = ""
        self.content = content()
    }

    var body: some View {
        if inForm {
            LabeledContent(title) { HStack(spacing: 10) { content } }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(title)
                    .foregroundStyle(.secondary)
                    .frame(width: 80, alignment: .leading)
                    .accessibilityHidden(title.isEmpty)
                HStack(spacing: 10) { content }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(title)
        }
    }
}

extension EnvironmentValues {
    /// Is the view inside a `Form`? Then the form lays out label and value.
    @Entry var inForm = false
}

/// Explanatory text below the values.
struct Hint: View {
    let text: String
    init(_ text: LocalizedStringResource) { self.text = String(localized: text) }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Color

/// One color: Theme colors as suggestions (stored as a reference, identical values only once)
/// and the macOS color picker for a custom color (fixed value).
struct ColorLine: View {
    let title: LocalizedStringResource
    @Binding var value: String
    let theme: Theme

    var body: some View {
        Line(title) {
            HStack(spacing: 8) {
                ForEach(Background.suggestions(for: theme), id: \.self) { suggestion in
                    let selected = suggestion.value == value
                    Button { value = suggestion.value } label: {
                        Circle()
                            .fill(Color(hex: suggestion.hex))
                            .frame(width: 20, height: 20)
                            .overlay { Circle().strokeBorder(.separator) }
                            .overlay {
                                if selected { Circle().strokeBorder(Color.accentColor, lineWidth: 2).padding(-3) }
                            }
                    }
                    .buttonStyle(.plain)
                    .help("Theme-Farbe \(suggestion.name) – zieht mit dem Theme mit")
                    .accessibilityLabel("Theme-Farbe \(suggestion.name)")
                    .accessibilityAddTraits(selected ? .isSelected : [])
                }
                Divider().frame(height: 18)
                ColorPicker(String(localized: title), selection: color, supportsOpacity: false)
                    .labelsHidden()
                    .help("Eigene Farbe wählen")
                Text(Background.name(of: value, theme: theme))
                    .font(.callout.monospaced()).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
    }

    private var color: Binding<Color> {
        Binding { Color(hex: Background.color(value, theme: theme)?.hex ?? "#808080") } set: { new in
            if let hex = new.hex, hex != Background.color(value, theme: theme)?.hex { value = hex }
        }
    }
}

/// Shows the smallest contrast of the body text on the background – live, checked at every spot.
struct ContrastLine: View {
    let background: Background
    let theme: Theme

    var body: some View {
        let font = background.fontColors(for: theme)
        let contrast = background.contrast(for: theme).map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–"
        Line("Kontrast") {
            if let font {
                Label(font == .theme ? "\(contrast) : 1 · Schrift wie im Theme" : "\(contrast) : 1 · Schrift wie auf Akzent",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label("Zu wenig (bestenfalls \(contrast) : 1)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(background.kind == .gradient
                          ? "Keine Schriftfarbe des Themes erreicht an jeder Stelle des Verlaufs 4,5 : 1. Wähle hellere oder dunklere Farben."
                          : "Keine Schriftfarbe des Themes erreicht 4,5 : 1. Wähle eine hellere oder dunklere Farbe.")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Image

/// Media of the deck to choose from as a background image.
struct BackgroundSelection: View {
    let deck: Deck
    let current: String?
    let select: (String) -> Void
    let mediumAdd: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hintergrundbild").font(.headline)
            if deck.media.isEmpty {
                Text("Noch keine Medien im Deck.").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(110), spacing: 8), count: 3), spacing: 8) {
                        ForEach(deck.media.keys.sorted(), id: \.self) { name in
                            Button { select(name) } label: {
                                VStack(spacing: 4) {
                                    Group {
                                        if let image = NSImage(data: deck.media[name] ?? Data()) {
                                            Image(nsImage: image).resizable().scaledToFill()
                                        } else {
                                            Image(systemName: "photo").foregroundStyle(.tertiary)
                                        }
                                    }
                                    .frame(width: 110, height: 62)
                                    .clipShape(.rect(cornerRadius: 5))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 5)
                                            .strokeBorder(name == current ? Color.accentColor : Color.secondary.opacity(0.3),
                                                          lineWidth: name == current ? 3 : 1)
                                    }
                                    Text(name).font(.caption).lineLimit(1).truncationMode(.middle)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name + (name == current ? ", aktuell" : ""))
                        }
                    }
                }
                .frame(maxHeight: 300)
            }
            Divider()
            Button("Medium hinzufügen …", systemImage: "plus", action: mediumAdd)
                .buttonStyle(.borderless)
        }
        .padding(14)
        .frame(width: 380)
    }
}

// MARK: - Converting colors

extension Color {
    /// Opaque sRGB color from `#rrggbb`; gray if the value is invalid.
    init(hex: String) {
        let f = Color(css: hex) ?? Color(red: 128, green: 128, blue: 128)
        self.init(.sRGB, red: Double(f.red) / 255, green: Double(f.green) / 255, blue: Double(f.blue) / 255)
    }

    /// `#rrggbb` in sRGB.
    var hex: String? {
        guard let srgb = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        func k(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return Color(red: k(srgb.redComponent), green: k(srgb.greenComponent), blue: k(srgb.blueComponent)).hex
    }
}

// MARK: - Full-width pop-up menu

/// Native pop-up menu that fills the offered width completely – SwiftUI's `Picker` keeps
/// its own width on the Mac. For narrow inspectors as in Keynote.
struct WideMenu<Value: Hashable>: NSViewRepresentable {
    let title: String
    let entries: [(value: Value, name: String)]
    @Binding var selection: Value

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let button = NSPopUpButton(frame: .zero, pullsDown: false)
        button.target = context.coordinator
        button.action = #selector(Coordinator.selected(_:))
        button.setAccessibilityLabel(title)
        button.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // May become narrower than the longest entry: The bar has a fixed width.
        button.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return button
    }

    func updateNSView(_ button: NSPopUpButton, context: Context) {
        context.coordinator.menu = self
        let names = entries.map(\.name)
        if button.itemTitles != names {
            button.removeAllItems()
            button.addItems(withTitles: names)
        }
        if let index = entries.firstIndex(where: { $0.value == selection }), button.indexOfSelectedItem != index {
            button.selectItem(at: index)
        }
    }

    func sizeThatFits(_ suggestion: ProposedViewSize, nsView button: NSPopUpButton, context: Context) -> CGSize? {
        CGSize(width: suggestion.width ?? button.intrinsicContentSize.width, height: button.intrinsicContentSize.height)
    }

    @MainActor
    final class Coordinator: NSObject {
        var menu: WideMenu

        init(_ menu: WideMenu) { self.menu = menu }

        @objc func selected(_ button: NSPopUpButton) {
            let index = button.indexOfSelectedItem
            guard menu.entries.indices.contains(index) else { return }
            menu.selection = menu.entries[index].value
        }
    }
}

/// Native segmented control across the full width, segments of equal width – with text or symbol.
/// Symbols get their name as a description for VoiceOver and as a tooltip.
struct WidthSegments<Value: Hashable>: NSViewRepresentable {
    struct Segment {
        let value: Value
        let name: String
        var symbol: String? = nil
    }

    let title: String
    let segments: [Segment]
    @Binding var selection: Value

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let toggle = NSSegmentedControl()
        toggle.trackingMode = .selectOne
        toggle.segmentDistribution = .fillEqually
        toggle.target = context.coordinator
        toggle.action = #selector(Coordinator.selected(_:))
        toggle.setAccessibilityLabel(title)
        toggle.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return toggle
    }

    func updateNSView(_ toggle: NSSegmentedControl, context: Context) {
        context.coordinator.toggle = self
        if toggle.segmentCount != segments.count {
            toggle.segmentCount = segments.count
            for (i, segment) in segments.enumerated() {
                if let symbol = segment.symbol, let image = NSImage(systemSymbolName: symbol, accessibilityDescription: segment.name) {
                    toggle.setImage(image, forSegment: i)
                    toggle.setToolTip(segment.name, forSegment: i)
                } else {
                    toggle.setLabel(segment.name, forSegment: i)
                }
            }
        }
        if let index = segments.firstIndex(where: { $0.value == selection }), toggle.selectedSegment != index {
            toggle.selectedSegment = index
        }
    }

    func sizeThatFits(_ suggestion: ProposedViewSize, nsView toggle: NSSegmentedControl, context: Context) -> CGSize? {
        CGSize(width: suggestion.width ?? toggle.intrinsicContentSize.width, height: toggle.intrinsicContentSize.height)
    }

    @MainActor
    final class Coordinator: NSObject {
        var toggle: WidthSegments

        init(_ toggle: WidthSegments) { self.toggle = toggle }

        @objc func selected(_ control: NSSegmentedControl) {
            let index = control.selectedSegment
            guard toggle.segments.indices.contains(index) else { return }
            toggle.selection = toggle.segments[index].value
        }
    }
}

/// On slides with a background image (ADR 0029, ADR 0030): the legibility of the text as a choice of tiles –
/// toned down, light or dark text, title in a box –, the deviation from the Theme with reset, and the
/// note to check for yourself. The image of the tiles is that of the slide.
private struct LegibilityChoice: View {
    let deck: Deck
    @Binding var slide: Slide
    @State private var thumbnail: NSImage?

    private var current: Legibility? { deck.legibility(for: slide) }
    private var imageSize: Int? { deck.imageData(for: slide)?.count }

    var body: some View {
        Label("Lesbarkeit")
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(slide.offer, id: \.self) { tile($0) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Lesbarkeit")
        if slide.deviatesFromTheThemeFrom {
            HStack(spacing: 6) {
                Circle().fill(.orange).frame(width: 6, height: 6).accessibilityHidden(true)
                Text("Weicht vom Theme ab").font(.callout).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Button {
                    slide = slide.withLegibilityOfTheThemes()
                    AccessibilityNotification.Announcement(String(localized: "Lesbarkeit wie im Theme")).post()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(.borderless)
                .help("Wie im Theme zurücksetzen")
                .accessibilityLabel("Wie im Theme zurücksetzen")
            }
        }
        result
            .task(id: imageSize) { thumbnail = deck.imageData(for: slide).flatMap(Self.shrunk) }
    }

    /// Result of the rule "Text auf Bild" or the note to check for yourself; legibility is only established when toning down.
    @ViewBuilder private var result: some View {
        let finding = Rules.standard.check(deck).first { $0.rule == .textOnImage && $0.slideID == slide.id }
        if let finding {
            checkHint(finding.message)
        } else if current == .faded {
            Label("Abgeschwächt – Text überall lesbar", systemImage: "checkmark.circle.fill")
                .font(.callout).foregroundStyle(.green)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            // The app does not know exactly where the text sits: It does not guarantee legibility.
            checkHint(String(localized: "Prüfe selbst, ob der Text auf dem Bild gut lesbar ist. Die App kann das nicht sicher beurteilen."))
        }
    }

    private func checkHint(_ text: String) -> some View {
        Label {
            Text(text).fixedSize(horizontal: false, vertical: true)
        } icon: {
            Image(systemName: "circle.lefthalf.striped.horizontal").foregroundStyle(.orange)
        }
        .font(.callout)
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.orange.opacity(0.14), in: .rect(cornerRadius: 6))
    }

    private func tile(_ choice: Legibility) -> some View {
        let selected = current == choice
        return Button {
            slide = slide.withLegibility(choice, in: deck.theme)
            AccessibilityNotification.Announcement(String(localized: "\(choice.name) ausgewählt")).post()
        } label: {
            VStack(spacing: 5) {
                preview(choice)
                Text(choice.name).font(.caption).foregroundStyle(selected ? .primary : .secondary).lineLimit(1)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(selected ? Color.accentColor.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .strokeBorder(selected ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: selected ? 2 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice.name)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    /// The slide's image with an "Aa" as the choice shows it.
    private func preview(_ choice: Legibility) -> some View {
        let theme = deck.theme
        let (light, dark) = theme.lightAndDark
        let background = Color(hex: theme.value("color-background"))
        let text = Color(hex: theme.value("color-text"))
        return Color.clear
            .frame(height: 34)
            .overlay {
                ZStack {
                    if let thumbnail {
                        Image(nsImage: thumbnail).resizable().scaledToFill()
                    } else {
                        Color.secondary.opacity(0.25)
                    }
                    if choice == .faded { background.opacity(0.7) }
                    switch choice {
                    case .faded: Text(verbatim: "Aa").foregroundStyle(text)
                    case .light: Text(verbatim: "Aa").foregroundStyle(Color(hex: light))
                    case .dark: Text(verbatim: "Aa").foregroundStyle(Color(hex: dark))
                    case .box:
                        Text(verbatim: "Aa").foregroundStyle(text)
                            .padding(.horizontal, 8).padding(.vertical, 1)
                            .background(Color(hex: theme.value("color-surface")), in: .rect(cornerRadius: 3))
                    }
                }
                .font(.system(size: 13, weight: .semibold))
            }
            .clipShape(.rect(cornerRadius: 4))
            .accessibilityHidden(true)
    }

    private static func shrunk(_ data: Data) -> NSImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 200,
              ] as CFDictionary) else { return nil }
        return NSImage(cgImage: image, size: NSSize(width: image.width, height: image.height))
    }
}
