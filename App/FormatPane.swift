import DevDeckCore
import SwiftUI

/// Format of a slide in the inspector (ADR 0054): the same groups and options as in the Theme editor, in the same structure – grouped
/// sections, label on the left, value on the right –, but only those of the slide type. Each row shows what applies; whatever deviates from the Theme
/// is marked and can be reset. The background is the last group, treated like the others.
struct FormatRange: View {
    let deck: Deck
    @Binding var slide: Slide
    let mediumAdd: () -> Void

    private var theme: Theme { deck.theme }
    private var effective: Theme { deck.theme.`for`(slide) }
    private var overwritten: [String: String] { slide.effectiveFormat }
    private var groups: [(title: String, options: [DesignOption])] {
        let allowed = Set(DesignSchema.overridable(for: slide.effectiveSlideType).map(\.name))
        return DesignSchema.groups(in: range)
            .map { (title: $0.title, options: $0.options.filter { allowed.contains($0.name) }) }
            .filter { !$0.options.isEmpty }
    }

    /// Area of the Theme to which the slide's slide type belongs.
    private var range: String {
        switch slide.effectiveSlideType {
        case .titleSlide: "Title slide"
        case .section: "Section"
        case .statement: "Statement"
        case .agenda: "Agenda"
        case .standard, .fullscreen: ""
        }
    }

    var body: some View {
        Form {
            ForEach(groups, id: \.title) { group in
                Section(group.title) {
                    ForEach(group.options, id: \.name) { line($0) }
                }
            }
            if !overwritten.isEmpty {
                Section {
                    Button("Reset all", systemImage: "arrow.uturn.backward") { slide.design = [:] }
                        .help("Remove all differences from the theme")
                }
            }
            Section("Background") {
                BackgroundRange(deck: deck, slide: $slide, mediumAdd: mediumAdd)
            }
        }
        .formStyle(.grouped)
    }

    private func locked(_ option: DesignOption) -> Bool {
        switch option.name {
        case "agenda-horizontal-layout", "agenda-horizontal-width": effective.design("agenda-direction") != "horizontal"
        case "agenda-marker": effective.design("agenda-numbers") != "custom"
        default: false
        }
    }

    @ViewBuilder
    private func line(_ option: DesignOption) -> some View {
        let deviating = overwritten[option.name] != nil
        let value = Binding(get: { effective.design(option.name) }, set: { set($0, option) })
        HStack(spacing: 6) {
            if option.maxCharacter != nil {
                TextField(option.title, text: value)
                    .help("Up to 12 characters. {n} stands for the number, e.g. No. {n}; without {n} a fixed character such as → ▸ ●.")
            } else {
                Picker(selection: value) {
                    ForEach(option.selection, id: \.value) { Text($0.title).tag($0.value) }
                } label: {
                    HStack(spacing: 6) {
                        Text(option.title)
                        // A deviation from the Theme: dot in the accent color.
                        if deviating { Circle().fill(Color.accentColor).frame(width: 6, height: 6).accessibilityHidden(true) }
                    }
                }
            }
            if deviating {
                Button("As in Theme", systemImage: "arrow.uturn.backward") { slide.design[option.name] = nil }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("As in Theme")
            }
        }
        .disabled(locked(option))
        .help(locked(option) ? (option.name == "agenda-marker" ? String(localized: "Choose “Custom format” under “Numbering”.")
                                                                    : String(localized: "Choose “Horizontal” under “Direction”.")) : "")
        .accessibilityValue(deviating ? String(localized: "differs from the theme") : "")
    }

    /// If the value equals that of the Theme, the deviation lapses: The slide follows the Theme again.
    private func set(_ value: String, _ option: DesignOption) {
        guard DesignSchema.valid(value, for: option) else { return }
        if value == theme.design(option.name) {
            slide.design[option.name] = nil
        } else {
            slide.design[option.name] = value
        }
    }
}
