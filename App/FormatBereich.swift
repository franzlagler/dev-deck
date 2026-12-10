import DevDeckCore
import SwiftUI

/// Format of a slide in the inspector (ADR 0054): the same groups and options as in the Theme editor, in the same structure – grouped
/// sections, label on the left, value on the right –, but only those of the Folienart. Each row shows what applies; whatever deviates from the Theme
/// is marked and can be reset. The background is the last group, treated like the others.
struct FormatBereich: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumHinzufuegen: () -> Void

    private var theme: Theme { deck.theme }
    private var wirksam: Theme { deck.theme.fuer(slide) }
    private var ueberschrieben: [String: String] { slide.wirksamesFormat }
    private var gruppen: [(titel: String, optionen: [GestaltungsOption])] {
        let erlaubt = Set(GestaltungsSchema.ueberschreibbar(fuer: slide.wirksameFolienart).map(\.name))
        return GestaltungsSchema.gruppen(im: bereich)
            .map { (titel: $0.titel, optionen: $0.optionen.filter { erlaubt.contains($0.name) }) }
            .filter { !$0.optionen.isEmpty }
    }

    /// Area of the Theme to which the slide's Folienart belongs.
    private var bereich: String {
        switch slide.wirksameFolienart {
        case .titelfolie: "Titelfolie"
        case .section: "Section"
        case .statement: "Statement"
        case .agenda: "Agenda"
        case .standard, .vollbild: ""
        }
    }

    var body: some View {
        Form {
            ForEach(gruppen, id: \.titel) { gruppe in
                Section(gruppe.titel) {
                    ForEach(gruppe.optionen, id: \.name) { zeile($0) }
                }
            }
            if !ueberschrieben.isEmpty {
                Section {
                    Button("Alle zurücksetzen", systemImage: "arrow.uturn.backward") { slide.gestaltung = [:] }
                        .help("Alle Abweichungen vom Theme entfernen")
                }
            }
            Section("Hintergrund") {
                HintergrundBereich(deck: deck, slide: $slide, mediumHinzufuegen: mediumHinzufuegen)
            }
        }
        .formStyle(.grouped)
    }

    private func gesperrt(_ option: GestaltungsOption) -> Bool {
        switch option.name {
        case "agenda-horizontal-layout", "agenda-horizontal-width": wirksam.gestaltung("agenda-direction") != "horizontal"
        case "agenda-marker": wirksam.gestaltung("agenda-numbers") != "custom"
        default: false
        }
    }

    @ViewBuilder
    private func zeile(_ option: GestaltungsOption) -> some View {
        let abweichend = ueberschrieben[option.name] != nil
        let wert = Binding(get: { wirksam.gestaltung(option.name) }, set: { setze($0, option) })
        HStack(spacing: 6) {
            if option.maxZeichen != nil {
                TextField(option.titel, text: wert)
                    .help("Bis zu 12 Zeichen. {n} steht für die Zahl, z. B. No. {n}; ohne {n} ein festes Zeichen wie → ▸ ●.")
            } else {
                Picker(selection: wert) {
                    ForEach(option.auswahl, id: \.wert) { Text($0.titel).tag($0.wert) }
                } label: {
                    HStack(spacing: 6) {
                        Text(option.titel)
                        // A deviation from the Theme: dot in the accent color.
                        if abweichend { Circle().fill(Color.accentColor).frame(width: 6, height: 6).accessibilityHidden(true) }
                    }
                }
            }
            if abweichend {
                Button("Wie im Theme", systemImage: "arrow.uturn.backward") { slide.gestaltung[option.name] = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Wie im Theme")
            }
        }
        .disabled(gesperrt(option))
        .help(gesperrt(option) ? (option.name == "agenda-marker" ? String(localized: "Wähle bei „Zählweise“ „Eigenes Format“.")
                                                                    : String(localized: "Wähle bei „Richtung“ „Waagerecht“.")) : "")
        .accessibilityValue(abweichend ? String(localized: "weicht vom Theme ab") : "")
    }

    /// If the value equals that of the Theme, the deviation lapses: The slide follows the Theme again.
    private func setze(_ wert: String, _ option: GestaltungsOption) {
        guard GestaltungsSchema.gueltig(wert, fuer: option) else { return }
        if wert == theme.gestaltung(option.name) {
            slide.gestaltung[option.name] = nil
        } else {
            slide.gestaltung[option.name] = wert
        }
    }
}
