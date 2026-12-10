import DevDeckCore
import AppKit
import ImageIO
import SwiftUI

/// Background of a slide in the inspector (ADR 0012), as rows of a group in the Format section: at the top the fill as a pop-up menu, below it
/// only the rows of the chosen fill, label on the left and value on the right as with the other options.
struct HintergrundBereich: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumHinzufuegen: () -> Void

    enum Wahl: Hashable {
        case theme, farbe, verlauf, bild
    }

    private var hintergrund: Hintergrund? { slide.hintergrund }

    var body: some View {
        Picker("Füllung", selection: wahl) {
            Text("Wie im Theme").tag(Wahl.theme)
            Text("Farbe").tag(Wahl.farbe)
            Text("Verlauf").tag(Wahl.verlauf)
            Text("Bild").tag(Wahl.bild)
        }
        switch wahl.wrappedValue {
        case .theme:
            ThemeHintergrund(deck: deck, slide: $slide, mediumHinzufuegen: mediumHinzufuegen)
        case .farbe, .verlauf:
            FarbHintergrund(hintergrund: Binding { slide.hintergrund ?? .farbe("var(--color-surface)") }
                                                 set: { slide.hintergrund = $0 },
                            theme: deck.theme)
        case .bild:
            BildHintergrund(deck: deck, slide: $slide, mediumHinzufuegen: mediumHinzufuegen)
        }
        if deck.bilddaten(fuer: slide) != nil {
            LesbarkeitWahl(deck: deck, slide: $slide)
        }
    }

    private var wahl: Binding<Wahl> {
        Binding {
            switch hintergrund?.art {
            case nil: .theme
            case .farbe?: .farbe
            case .verlauf?: .verlauf
            case .bild?: .bild
            }
        } set: { neu in
            slide.hintergrund = vorgabe(fuer: neu)
        }
    }

    /// When the fill changes, what fits is kept: the first color, a chosen image.
    /// Defaults are Theme colors as a reference, so that they follow the Theme.
    private func vorgabe(fuer wahl: Wahl) -> Hintergrund? {
        let bisher = hintergrund?.art == .bild ? [] : (hintergrund?.farben ?? [])
        switch wahl {
        case .theme: return nil
        case .farbe: return .farbe(bisher.first ?? "var(--color-surface)")
        case .verlauf:
            if bisher.count == 2 { return .verlauf(bisher[0], bisher[1], richtung: hintergrund?.richtung ?? .nachUnten) }
            return .verlauf(bisher.first ?? "var(--color-heading)", "var(--color-accent)")
        case .bild:
            return Hintergrund(art: .bild, medium: hintergrund?.medium, darstellung: hintergrund?.darstellung ?? .fuellen)
        }
    }
}

/// Small label above a value.
private struct Beschriftung: View {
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
private struct KurzHinweis: View {
    let kurz: LocalizedStringResource
    let lang: LocalizedStringResource

    var body: some View {
        Label { Text(kurz) } icon: { Image(systemName: "info.circle") }
            .font(.callout)
            .foregroundStyle(.secondary)
            .help(String(localized: lang))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(String(localized: lang))
    }
}

/// "Wie im Theme": what the Theme provides, and if it provides an image, the choice of the image.
private struct ThemeHintergrund: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumHinzufuegen: () -> Void
    @State private var auswahlOffen = false

    var body: some View {
        LabeledContent("Aktuell") {
            Text(deck.theme.hintergrundName(fuer: slide)).foregroundStyle(.secondary)
        }
        if deck.theme.siehtBildVor(fuer: slide) {
            let mitThemeBild = deck.theme.themeBild(fuer: slide) != nil
            LabeledContent("Bild") {
                Button(mitThemeBild ? "Eigenes Bild wählen …" : "Bild wählen …") { auswahlOffen = true }
                    .popover(isPresented: $auswahlOffen, arrowEdge: .leading) {
                        HintergrundAuswahl(deck: deck, aktuell: nil) { name in
                            auswahlOffen = false
                            slide.hintergrund = .bild(name)
                        } mediumHinzufuegen: {
                            auswahlOffen = false
                            mediumHinzufuegen()
                        }
                    }
            }
            if mitThemeBild {
                KurzHinweis(kurz: "Zeigt das Bild des Themes",
                            lang: "Die Folie zeigt das Hintergrundbild aus dem Theme. Ein eigenes Bild hat Vorrang; mit „Wie im Theme“ kehrt die Folie zum Bild des Themes zurück.")
            } else {
                KurzHinweis(kurz: "Bis dahin ein Platzhalter",
                            lang: "Das Theme sieht hier ein Hintergrundbild vor, hat aber keines. Bis du eines wählst, zeigt die Bearbeitung einen Platzhalter; in Präsentation und Export steht die Hintergrundfarbe.")
            }
        }
    }
}

/// Color or gradient: contrast, then per color a grid of the Theme colors including a custom color.
private struct FarbHintergrund: View {
    @Binding var hintergrund: Hintergrund
    let theme: Theme

    var body: some View {
        KontrastStatus(hintergrund: hintergrund, theme: theme)
        if hintergrund.art == .verlauf {
            // The colors are a grid that wraps: The label sits above, the rest are rows like the others.
            VStack(alignment: .leading, spacing: 8) {
                Text("Von").foregroundStyle(.secondary)
                FarbRaster(wert: farbe(0), theme: theme)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Bis").foregroundStyle(.secondary)
                    Spacer()
                    // Swapping belongs to the colors: to the right of "Bis".
                    Button("Tauschen", systemImage: "arrow.up.arrow.down") { hintergrund.farben.reverse() }
                        .buttonStyle(.borderless)
                        .help("Von- und Bis-Farbe tauschen")
                        .accessibilityLabel("Farben tauschen")
                }
                FarbRaster(wert: farbe(1), theme: theme)
            }
            Picker("Richtung", selection: $hintergrund.richtung) {
                ForEach(Hintergrund.Richtung.allCases, id: \.self) { Label($0.name, systemImage: Self.symbol($0)).tag($0) }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                Text("Farbe").foregroundStyle(.secondary)
                FarbRaster(wert: farbe(0), theme: theme)
            }
        }
    }

    static func symbol(_ richtung: Hintergrund.Richtung) -> String {
        switch richtung {
        case .nachUnten: "arrow.down"
        case .nachRechts: "arrow.right"
        case .diagonal: "arrow.down.right"
        case .kreis: "circle.circle"
        }
    }

    private func farbe(_ index: Int) -> Binding<String> {
        Binding {
            hintergrund.farben.indices.contains(index) ? hintergrund.farben[index] : "#ffffff"
        } set: { neu in
            if hintergrund.farben.indices.contains(index) { hintergrund.farben[index] = neu }
        }
    }
}

/// Theme colors as dots that wrap onto the next line; below them the custom color with the color picker.
private struct FarbRaster: View {
    @Binding var wert: String
    let theme: Theme

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 22, maximum: 22), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(Hintergrund.vorschlaege(fuer: theme), id: \.self) { vorschlag in
                let gewaehlt = vorschlag.wert == wert
                Button { wert = vorschlag.wert } label: {
                    Circle()
                        .fill(Color(hex: vorschlag.hex))
                        .frame(width: 20, height: 20)
                        .overlay { Circle().strokeBorder(.separator) }
                        .overlay {
                            if gewaehlt { Circle().strokeBorder(Color.accentColor, lineWidth: 2).padding(-3) }
                        }
                }
                .buttonStyle(.plain)
                .help("Theme-Farbe \(vorschlag.name) – zieht mit dem Theme mit")
                .accessibilityLabel("Theme-Farbe \(vorschlag.name)")
                .accessibilityAddTraits(gewaehlt ? .isSelected : [])
            }
        }
        HStack(spacing: 8) {
            ColorPicker("Eigene Farbe", selection: farbe, supportsOpacity: false)
                .labelsHidden()
                .help("Eigene Farbe wählen")
            Text(Hintergrund.name(von: wert, theme: theme))
                .font(.callout.monospaced()).foregroundStyle(.secondary)
                .lineLimit(1).truncationMode(.middle)
                .accessibilityHidden(true)
        }
    }

    private var farbe: Binding<Color> {
        Binding { Color(hex: Hintergrund.farbe(wert, theme: theme)?.hex ?? "#808080") } set: { neu in
            if let hex = neu.hex, hex != Hintergrund.farbe(wert, theme: theme)?.hex { wert = hex }
        }
    }
}

/// No value for a gradient: The app only sees samples, not every spot – it asks to check for yourself.
private struct VerlaufHinweis: View {
    var body: some View {
        Label("Prüfe selbst, ob der Text überall gut lesbar ist.", systemImage: "circle.lefthalf.striped.horizontal")
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .help("Bei einem Verlauf kann die App nicht jede Stelle sicher beurteilen. Wähle im Zweifel hellere oder dunklere Farben.")
    }
}

/// Contrast as one row: green with the smallest value and the text, otherwise orange.
private struct KontrastStatus: View {
    let hintergrund: Hintergrund
    let theme: Theme

    var body: some View {
        let schrift = hintergrund.schriftfarben(fuer: theme)
        let kontrast = hintergrund.kontrast(fuer: theme).map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–"
        Group {
            if hintergrund.art == .verlauf {
                VerlaufHinweis()
            } else if let schrift {
                Label(schrift == .theme ? "\(kontrast) : 1 · Schrift wie im Theme" : "\(kontrast) : 1 · Schrift wie auf Akzent",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label("Zu wenig Kontrast (bestenfalls \(kontrast) : 1)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(hintergrund.art == .verlauf
                          ? "Keine Schriftfarbe des Themes erreicht an jeder Stelle des Verlaufs 4,5 : 1. Wähle hellere oder dunklere Farben."
                          : "Keine Schriftfarbe des Themes erreicht 4,5 : 1. Wähle eine hellere oder dunklere Farbe.")
            }
        }
        .font(.callout)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// Image: protection of the text, the chosen medium, presentation.
private struct BildHintergrund: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumHinzufuegen: () -> Void
    @State private var auswahlOffen = false

    private var medium: String? { slide.hintergrund?.medium }

    var body: some View {
        LabeledContent("Bild") {
          HStack(spacing: 8) {
            Group {
                if let medium, let daten = deck.medien[medium], let bild = NSImage(data: daten) {
                    Image(nsImage: bild).resizable().scaledToFill()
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
            Button(medium == nil ? "Wählen …" : "Ändern …") { auswahlOffen = true }
                .popover(isPresented: $auswahlOffen, arrowEdge: .leading) {
                    HintergrundAuswahl(deck: deck, aktuell: medium) { name in
                        auswahlOffen = false
                        slide.hintergrund?.medium = name
                    } mediumHinzufuegen: {
                        auswahlOffen = false
                        mediumHinzufuegen()
                    }
                }
          }
        }
        Picker("Darstellung", selection: darstellung) {
            ForEach(Hintergrund.Darstellung.allCases, id: \.self) { Text($0.name).tag($0) }
        }
        KurzHinweis(kurz: "Immer dekorativ",
                    lang: "Das Bild ist immer dekorativ. Den Kontrast zum Text sichert die App: auf Titelfolie, Section und Statement mit Kasten oder Schleier, auf allen anderen Folien mit einem Schleier über die ganze Folie. Ein Medium lässt sich auch auf die Vorschau ziehen.")
    }

    private var darstellung: Binding<Hintergrund.Darstellung> {
        Binding { slide.hintergrund?.darstellung ?? .fuellen } set: { slide.hintergrund?.darstellung = $0 }
    }
}

/// Color or gradient of a Vorlage in the Theme editor (form with label on the left).
struct HintergrundFarben: View {
    @Binding var hintergrund: Hintergrund
    let theme: Theme

    var body: some View {
        // For a gradient the note comes before the colors, without a divider between them; the "Kontrast" row with a value exists only
        // for a solid-color surface.
        if hintergrund.art == .verlauf {
            VerlaufHinweis().listRowSeparator(.hidden)
        }
        if hintergrund.art == .verlauf {
            FarbZeile(titel: "Von", wert: farbe(0), theme: theme)
            FarbZeile(titel: "Bis", wert: farbe(1), theme: theme)
            Zeile("Richtung") {
                Picker("Richtung", selection: $hintergrund.richtung) {
                    ForEach(Hintergrund.Richtung.allCases, id: \.self) { Text($0.name).tag($0) }
                }
                .labelsHidden()
                .fixedSize()
                Button("Farben tauschen", systemImage: "arrow.left.arrow.right") { hintergrund.farben.reverse() }
                    .labelStyle(.iconOnly)
                    .help("Farben tauschen")
            }
        } else {
            FarbZeile(titel: "Farbe", wert: farbe(0), theme: theme)
        }
        if hintergrund.art != .verlauf { KontrastZeile(hintergrund: hintergrund, theme: theme) }
    }

    private func farbe(_ index: Int) -> Binding<String> {
        Binding {
            hintergrund.farben.indices.contains(index) ? hintergrund.farben[index] : "#ffffff"
        } set: { neu in
            if hintergrund.farben.indices.contains(index) { hintergrund.farben[index] = neu }
        }
    }
}

// MARK: - Rows

/// A row of the description list: label on the left with a fixed width, value on the right.
/// In a form (Theme editor), `LabeledContent` takes care of the columns.
struct Zeile<Inhalt: View>: View {
    let titel: String
    let inhalt: Inhalt
    @Environment(\.imFormular) private var imFormular

    /// Label in the app language (is extracted and translated).
    init(_ titel: LocalizedStringResource, @ViewBuilder inhalt: () -> Inhalt) {
        self.titel = String(localized: titel)
        self.inhalt = inhalt()
    }

    /// Already translated label, e.g. from the domain logic.
    @_disfavoredOverload
    init(_ titel: String, @ViewBuilder inhalt: () -> Inhalt) {
        self.titel = titel
        self.inhalt = inhalt()
    }

    /// Row without a label, flush with the values (e.g. a note).
    init(@ViewBuilder inhalt: () -> Inhalt) {
        self.titel = ""
        self.inhalt = inhalt()
    }

    var body: some View {
        if imFormular {
            LabeledContent(titel) { HStack(spacing: 10) { inhalt } }
        } else {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(titel)
                    .foregroundStyle(.secondary)
                    .frame(width: 80, alignment: .leading)
                    .accessibilityHidden(titel.isEmpty)
                HStack(spacing: 10) { inhalt }
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(titel)
        }
    }
}

extension EnvironmentValues {
    /// Is the view inside a `Form`? Then the form lays out label and value.
    @Entry var imFormular = false
}

/// Explanatory text below the values.
struct Hinweis: View {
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
struct FarbZeile: View {
    let titel: LocalizedStringResource
    @Binding var wert: String
    let theme: Theme

    var body: some View {
        Zeile(titel) {
            HStack(spacing: 8) {
                ForEach(Hintergrund.vorschlaege(fuer: theme), id: \.self) { vorschlag in
                    let gewaehlt = vorschlag.wert == wert
                    Button { wert = vorschlag.wert } label: {
                        Circle()
                            .fill(Color(hex: vorschlag.hex))
                            .frame(width: 20, height: 20)
                            .overlay { Circle().strokeBorder(.separator) }
                            .overlay {
                                if gewaehlt { Circle().strokeBorder(Color.accentColor, lineWidth: 2).padding(-3) }
                            }
                    }
                    .buttonStyle(.plain)
                    .help("Theme-Farbe \(vorschlag.name) – zieht mit dem Theme mit")
                    .accessibilityLabel("Theme-Farbe \(vorschlag.name)")
                    .accessibilityAddTraits(gewaehlt ? .isSelected : [])
                }
                Divider().frame(height: 18)
                ColorPicker(String(localized: titel), selection: farbe, supportsOpacity: false)
                    .labelsHidden()
                    .help("Eigene Farbe wählen")
                Text(Hintergrund.name(von: wert, theme: theme))
                    .font(.callout.monospaced()).foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
    }

    private var farbe: Binding<Color> {
        Binding { Color(hex: Hintergrund.farbe(wert, theme: theme)?.hex ?? "#808080") } set: { neu in
            if let hex = neu.hex, hex != Hintergrund.farbe(wert, theme: theme)?.hex { wert = hex }
        }
    }
}

/// Shows the smallest contrast of the body text on the background – live, checked at every spot.
struct KontrastZeile: View {
    let hintergrund: Hintergrund
    let theme: Theme

    var body: some View {
        let schrift = hintergrund.schriftfarben(fuer: theme)
        let kontrast = hintergrund.kontrast(fuer: theme).map { $0.formatted(.number.precision(.fractionLength(1))) } ?? "–"
        Zeile("Kontrast") {
            if let schrift {
                Label(schrift == .theme ? "\(kontrast) : 1 · Schrift wie im Theme" : "\(kontrast) : 1 · Schrift wie auf Akzent",
                      systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
            } else {
                Label("Zu wenig (bestenfalls \(kontrast) : 1)", systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .help(hintergrund.art == .verlauf
                          ? "Keine Schriftfarbe des Themes erreicht an jeder Stelle des Verlaufs 4,5 : 1. Wähle hellere oder dunklere Farben."
                          : "Keine Schriftfarbe des Themes erreicht 4,5 : 1. Wähle eine hellere oder dunklere Farbe.")
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Image

/// Media of the deck to choose from as a background image.
struct HintergrundAuswahl: View {
    let deck: Deck
    let aktuell: String?
    let waehle: (String) -> Void
    let mediumHinzufuegen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Hintergrundbild").font(.headline)
            if deck.medien.isEmpty {
                Text("Noch keine Medien im Deck.").foregroundStyle(.secondary)
            } else {
                ScrollView {
                    LazyVGrid(columns: Array(repeating: GridItem(.fixed(110), spacing: 8), count: 3), spacing: 8) {
                        ForEach(deck.medien.keys.sorted(), id: \.self) { name in
                            Button { waehle(name) } label: {
                                VStack(spacing: 4) {
                                    Group {
                                        if let bild = NSImage(data: deck.medien[name] ?? Data()) {
                                            Image(nsImage: bild).resizable().scaledToFill()
                                        } else {
                                            Image(systemName: "photo").foregroundStyle(.tertiary)
                                        }
                                    }
                                    .frame(width: 110, height: 62)
                                    .clipShape(.rect(cornerRadius: 5))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 5)
                                            .strokeBorder(name == aktuell ? Color.accentColor : Color.secondary.opacity(0.3),
                                                          lineWidth: name == aktuell ? 3 : 1)
                                    }
                                    Text(name).font(.caption).lineLimit(1).truncationMode(.middle)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(name + (name == aktuell ? ", aktuell" : ""))
                        }
                    }
                }
                .frame(maxHeight: 300)
            }
            Divider()
            Button("Medium hinzufügen …", systemImage: "plus", action: mediumHinzufuegen)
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
        let f = Farbe(css: hex) ?? Farbe(rot: 128, gruen: 128, blau: 128)
        self.init(.sRGB, red: Double(f.rot) / 255, green: Double(f.gruen) / 255, blue: Double(f.blau) / 255)
    }

    /// `#rrggbb` in sRGB.
    var hex: String? {
        guard let srgb = NSColor(self).usingColorSpace(.sRGB) else { return nil }
        func k(_ x: CGFloat) -> Int { Int((min(max(x, 0), 1) * 255).rounded()) }
        return Farbe(rot: k(srgb.redComponent), gruen: k(srgb.greenComponent), blau: k(srgb.blueComponent)).hex
    }
}

// MARK: - Full-width pop-up menu

/// Native pop-up menu that fills the offered width completely – SwiftUI's `Picker` keeps
/// its own width on the Mac. For narrow inspectors as in Keynote.
struct BreitesMenue<Wert: Hashable>: NSViewRepresentable {
    let titel: String
    let eintraege: [(wert: Wert, name: String)]
    @Binding var auswahl: Wert

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSPopUpButton {
        let knopf = NSPopUpButton(frame: .zero, pullsDown: false)
        knopf.target = context.coordinator
        knopf.action = #selector(Coordinator.gewaehlt(_:))
        knopf.setAccessibilityLabel(titel)
        knopf.setContentHuggingPriority(.defaultLow, for: .horizontal)
        // May become narrower than the longest entry: The bar has a fixed width.
        knopf.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return knopf
    }

    func updateNSView(_ knopf: NSPopUpButton, context: Context) {
        context.coordinator.menue = self
        let namen = eintraege.map(\.name)
        if knopf.itemTitles != namen {
            knopf.removeAllItems()
            knopf.addItems(withTitles: namen)
        }
        if let index = eintraege.firstIndex(where: { $0.wert == auswahl }), knopf.indexOfSelectedItem != index {
            knopf.selectItem(at: index)
        }
    }

    func sizeThatFits(_ vorschlag: ProposedViewSize, nsView knopf: NSPopUpButton, context: Context) -> CGSize? {
        CGSize(width: vorschlag.width ?? knopf.intrinsicContentSize.width, height: knopf.intrinsicContentSize.height)
    }

    @MainActor
    final class Coordinator: NSObject {
        var menue: BreitesMenue

        init(_ menue: BreitesMenue) { self.menue = menue }

        @objc func gewaehlt(_ knopf: NSPopUpButton) {
            let index = knopf.indexOfSelectedItem
            guard menue.eintraege.indices.contains(index) else { return }
            menue.auswahl = menue.eintraege[index].wert
        }
    }
}

/// Native segmented control across the full width, segments of equal width – with text or symbol.
/// Symbols get their name as a description for VoiceOver and as a tooltip.
struct BreiteSegmente<Wert: Hashable>: NSViewRepresentable {
    struct Segment {
        let wert: Wert
        let name: String
        var symbol: String? = nil
    }

    let titel: String
    let segmente: [Segment]
    @Binding var auswahl: Wert

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> NSSegmentedControl {
        let schalter = NSSegmentedControl()
        schalter.trackingMode = .selectOne
        schalter.segmentDistribution = .fillEqually
        schalter.target = context.coordinator
        schalter.action = #selector(Coordinator.gewaehlt(_:))
        schalter.setAccessibilityLabel(titel)
        schalter.setContentHuggingPriority(.defaultLow, for: .horizontal)
        return schalter
    }

    func updateNSView(_ schalter: NSSegmentedControl, context: Context) {
        context.coordinator.schalter = self
        if schalter.segmentCount != segmente.count {
            schalter.segmentCount = segmente.count
            for (i, segment) in segmente.enumerated() {
                if let symbol = segment.symbol, let bild = NSImage(systemSymbolName: symbol, accessibilityDescription: segment.name) {
                    schalter.setImage(bild, forSegment: i)
                    schalter.setToolTip(segment.name, forSegment: i)
                } else {
                    schalter.setLabel(segment.name, forSegment: i)
                }
            }
        }
        if let index = segmente.firstIndex(where: { $0.wert == auswahl }), schalter.selectedSegment != index {
            schalter.selectedSegment = index
        }
    }

    func sizeThatFits(_ vorschlag: ProposedViewSize, nsView schalter: NSSegmentedControl, context: Context) -> CGSize? {
        CGSize(width: vorschlag.width ?? schalter.intrinsicContentSize.width, height: schalter.intrinsicContentSize.height)
    }

    @MainActor
    final class Coordinator: NSObject {
        var schalter: BreiteSegmente

        init(_ schalter: BreiteSegmente) { self.schalter = schalter }

        @objc func gewaehlt(_ control: NSSegmentedControl) {
            let index = control.selectedSegment
            guard schalter.segmente.indices.contains(index) else { return }
            schalter.auswahl = schalter.segmente[index].wert
        }
    }
}

/// On slides with a background image (ADR 0029, ADR 0030): the legibility of the text as a choice of tiles –
/// toned down, light or dark text, title in a box –, the deviation from the Theme with reset, and the
/// note to check for yourself. The image of the tiles is that of the slide.
private struct LesbarkeitWahl: View {
    let deck: Deck
    @Binding var slide: Slide
    @State private var vorschaubild: NSImage?

    private var aktuell: Lesbarkeit? { deck.lesbarkeit(fuer: slide) }
    private var bildGroesse: Int? { deck.bilddaten(fuer: slide)?.count }

    var body: some View {
        Beschriftung("Lesbarkeit")
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
            ForEach(slide.angebot, id: \.self) { kachel($0) }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Lesbarkeit")
        if slide.weichtVomThemeAb {
            HStack(spacing: 6) {
                Circle().fill(.orange).frame(width: 6, height: 6).accessibilityHidden(true)
                Text("Weicht vom Theme ab").font(.callout).foregroundStyle(.secondary)
                Spacer(minLength: 4)
                Button {
                    slide = slide.mitLesbarkeitDesThemes()
                    AccessibilityNotification.Announcement(String(localized: "Lesbarkeit wie im Theme")).post()
                } label: {
                    Image(systemName: "arrow.uturn.backward")
                }
                .buttonStyle(.borderless)
                .help("Wie im Theme zurücksetzen")
                .accessibilityLabel("Wie im Theme zurücksetzen")
            }
        }
        ergebnis
            .task(id: bildGroesse) { vorschaubild = deck.bilddaten(fuer: slide).flatMap(Self.verkleinert) }
    }

    /// Result of the rule "Text auf Bild" or the note to check for yourself; legibility is only established when toning down.
    @ViewBuilder private var ergebnis: some View {
        let befund = Regelwerk.standard.pruefe(deck).first { $0.regel == .textAufBild && $0.slideID == slide.id }
        if let befund {
            pruefHinweis(befund.meldung)
        } else if aktuell == .abgeschwaecht {
            Label("Abgeschwächt – Text überall lesbar", systemImage: "checkmark.circle.fill")
                .font(.callout).foregroundStyle(.green)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            // The app does not know exactly where the text sits: It does not guarantee legibility.
            pruefHinweis(String(localized: "Prüfe selbst, ob der Text auf dem Bild gut lesbar ist. Die App kann das nicht sicher beurteilen."))
        }
    }

    private func pruefHinweis(_ text: String) -> some View {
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

    private func kachel(_ wahl: Lesbarkeit) -> some View {
        let gewaehlt = aktuell == wahl
        return Button {
            slide = slide.mitLesbarkeit(wahl, in: deck.theme)
            AccessibilityNotification.Announcement(String(localized: "\(wahl.name) ausgewählt")).post()
        } label: {
            VStack(spacing: 5) {
                vorschau(wahl)
                Text(wahl.name).font(.caption).foregroundStyle(gewaehlt ? .primary : .secondary).lineLimit(1)
            }
            .padding(6)
            .frame(maxWidth: .infinity)
            .background(gewaehlt ? Color.accentColor.opacity(0.12) : Color.clear, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8)
                .strokeBorder(gewaehlt ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: gewaehlt ? 2 : 1))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(wahl.name)
        .accessibilityAddTraits(gewaehlt ? .isSelected : [])
    }

    /// The slide's image with an "Aa" as the choice shows it.
    private func vorschau(_ wahl: Lesbarkeit) -> some View {
        let theme = deck.theme
        let (hell, dunkel) = theme.hellUndDunkel
        let hintergrund = Color(hex: theme.wert("color-background"))
        let text = Color(hex: theme.wert("color-text"))
        return Color.clear
            .frame(height: 34)
            .overlay {
                ZStack {
                    if let vorschaubild {
                        Image(nsImage: vorschaubild).resizable().scaledToFill()
                    } else {
                        Color.secondary.opacity(0.25)
                    }
                    if wahl == .abgeschwaecht { hintergrund.opacity(0.7) }
                    switch wahl {
                    case .abgeschwaecht: Text(verbatim: "Aa").foregroundStyle(text)
                    case .hell: Text(verbatim: "Aa").foregroundStyle(Color(hex: hell))
                    case .dunkel: Text(verbatim: "Aa").foregroundStyle(Color(hex: dunkel))
                    case .kasten:
                        Text(verbatim: "Aa").foregroundStyle(text)
                            .padding(.horizontal, 8).padding(.vertical, 1)
                            .background(Color(hex: theme.wert("color-surface")), in: .rect(cornerRadius: 3))
                    }
                }
                .font(.system(size: 13, weight: .semibold))
            }
            .clipShape(.rect(cornerRadius: 4))
            .accessibilityHidden(true)
    }

    private static func verkleinert(_ daten: Data) -> NSImage? {
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, nil),
              let bild = CGImageSourceCreateThumbnailAtIndex(quelle, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: 200,
              ] as CFDictionary) else { return nil }
        return NSImage(cgImage: bild, size: NSSize(width: bild.width, height: bild.height))
    }
}
