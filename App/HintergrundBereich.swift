import DevDeckCore
import AppKit
import ImageIO
import SwiftUI

/// Hintergrund einer Folie im Inspektor (ADR 0012), als Zeilen einer Gruppe im Format: oben die Füllung als Aufklappmenü, darunter
/// nur die Zeilen der gewählten Füllung, Beschriftung links und Wert rechts wie bei den anderen Optionen.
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

    /// Beim Wechsel der Füllung bleibt, was passt: die erste Farbe, ein gewähltes Bild.
    /// Vorgaben sind Theme-Farben als Verweis, damit sie mit dem Theme mitziehen.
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

/// Kleine Beschriftung über einem Wert.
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

/// Kurzer Hinweis mit ⓘ; der ganze Text steht im Tooltip und für VoiceOver.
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

/// „Wie im Theme“: was das Theme vorsieht, und falls es ein Bild vorsieht, die Wahl des Bilds.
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

/// Farbe oder Verlauf: Kontrast, dann je Farbe ein Raster der Theme-Farben samt eigener Farbe.
private struct FarbHintergrund: View {
    @Binding var hintergrund: Hintergrund
    let theme: Theme

    var body: some View {
        KontrastStatus(hintergrund: hintergrund, theme: theme)
        if hintergrund.art == .verlauf {
            // Die Farben sind ein Raster, das umbricht: Die Beschriftung steht darüber, der Rest sind Zeilen wie die anderen.
            VStack(alignment: .leading, spacing: 8) {
                Text("Von").foregroundStyle(.secondary)
                FarbRaster(wert: farbe(0), theme: theme)
            }
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text("Bis").foregroundStyle(.secondary)
                    Spacer()
                    // Tauschen gehört zu den Farben: rechts neben „Bis“.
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

/// Theme-Farben als Punkte, die in die nächste Zeile umbrechen; darunter die eigene Farbe mit dem Farbwähler.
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

/// Bei einem Verlauf kein Wert: Die App sieht nur Stichproben, nicht jede Stelle – sie bittet, selbst zu prüfen.
private struct VerlaufHinweis: View {
    var body: some View {
        Label("Prüfe selbst, ob der Text überall gut lesbar ist.", systemImage: "circle.lefthalf.striped.horizontal")
            .foregroundStyle(.orange)
            .fixedSize(horizontal: false, vertical: true)
            .help("Bei einem Verlauf kann die App nicht jede Stelle sicher beurteilen. Wähle im Zweifel hellere oder dunklere Farben.")
    }
}

/// Kontrast als eine Zeile: grün mit dem kleinsten Wert und der Schrift, sonst orange.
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

/// Bild: Schutz des Texts, das gewählte Medium, Darstellung.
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

/// Farbe oder Verlauf einer Vorlage im Theme-Editor (Formular mit Beschriftung links).
struct HintergrundFarben: View {
    @Binding var hintergrund: Hintergrund
    let theme: Theme

    var body: some View {
        // Bei einem Verlauf steht der Hinweis vor den Farben, ohne Trennlinie zu ihnen; die Zeile „Kontrast“ mit Wert gibt es nur
        // für eine einfarbige Fläche.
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

// MARK: - Zeilen

/// Eine Zeile der Description List: Beschriftung links in fester Breite, Wert rechts.
/// In einem Formular (Theme-Editor) übernimmt `LabeledContent` die Spalten.
struct Zeile<Inhalt: View>: View {
    let titel: String
    let inhalt: Inhalt
    @Environment(\.imFormular) private var imFormular

    /// Beschriftung in der App-Sprache (wird extrahiert und übersetzt).
    init(_ titel: LocalizedStringResource, @ViewBuilder inhalt: () -> Inhalt) {
        self.titel = String(localized: titel)
        self.inhalt = inhalt()
    }

    /// Bereits übersetzte Beschriftung, z. B. aus der Fachlogik.
    @_disfavoredOverload
    init(_ titel: String, @ViewBuilder inhalt: () -> Inhalt) {
        self.titel = titel
        self.inhalt = inhalt()
    }

    /// Zeile ohne Beschriftung, bündig mit den Werten (z. B. ein Hinweis).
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
    /// Steht die Ansicht in einem `Form`? Dann ordnet das Formular Beschriftung und Wert an.
    @Entry var imFormular = false
}

/// Erklärender Text unter den Werten.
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

// MARK: - Farbe

/// Eine Farbe: Theme-Farben als Vorschläge (gespeichert als Verweis, gleiche Werte nur einmal)
/// und der Farbwähler von macOS für eine eigene Farbe (fester Wert).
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

/// Zeigt den kleinsten Kontrast des Fließtexts auf dem Hintergrund – live, an jeder Stelle geprüft.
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

// MARK: - Bild

/// Medien des Decks zur Auswahl als Hintergrundbild.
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

// MARK: - Farben umrechnen

extension Color {
    /// Deckende sRGB-Farbe aus `#rrggbb`; Grau, wenn der Wert ungültig ist.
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

// MARK: - Aufklappmenü über die volle Breite

/// Natives Aufklappmenü, das die angebotene Breite ganz ausfüllt – SwiftUIs `Picker` behält auf dem Mac
/// seine eigene Breite. Für schmale Inspektoren wie bei Keynote.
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
        // Darf schmaler werden als der längste Eintrag: Die Leiste hat eine feste Breite.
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

/// Nativer Segment-Schalter über die volle Breite, die Segmente gleich breit – mit Text oder Symbol.
/// Symbole bekommen ihren Namen als Beschreibung für VoiceOver und als Tooltip.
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

/// Auf Folien mit Hintergrundbild (ADR 0029, ADR 0030): die Lesbarkeit des Textes als eine Wahl aus Kacheln –
/// abgeschwächt, helle oder dunkle Schrift, Titel im Kasten –, die Abweichung vom Theme mit Zurücksetzen und der
/// Hinweis, selbst zu prüfen. Das Bild der Kacheln ist das der Folie.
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

    /// Ergebnis von Regel „Text auf Bild“ oder der Hinweis, selbst zu prüfen; nur beim Abschwächen steht Lesbarkeit fest.
    @ViewBuilder private var ergebnis: some View {
        let befund = Regelwerk.standard.pruefe(deck).first { $0.regel == .textAufBild && $0.slideID == slide.id }
        if let befund {
            pruefHinweis(befund.meldung)
        } else if aktuell == .abgeschwaecht {
            Label("Abgeschwächt – Text überall lesbar", systemImage: "checkmark.circle.fill")
                .font(.callout).foregroundStyle(.green)
                .fixedSize(horizontal: false, vertical: true)
        } else {
            // Wo der Text steht, weiß die App nicht genau: Sie sichert keine Lesbarkeit zu.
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

    /// Das Bild der Folie mit einem „Aa“ so, wie die Wahl es zeigt.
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
