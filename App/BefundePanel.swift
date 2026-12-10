import DevDeckCore
import SwiftUI

/// "Befunde" tab in the inspector (ADR 0031): violations on top, then "Hinweis", then reference and step errors of the slide,
/// last the Befunde that concern the whole deck. Level in color, symbol and word – never color alone.
struct FindingsPanel: View {
    let slidesTitle: String
    let findings: [Finding]
    let referenceErrors: [ReferenceErrors]
    let stepError: [StepError]
    /// Switches to the overall overview.
    let showOverview: () -> Void
    /// Opens the "Hintergrund" tab, where legibility is set.
    let showBackground: () -> Void
    @Environment(\.openWindow) private var openWindow

    /// Opens the rules page, on request at a specific rule.
    private func showRule(_ identifier: String?) {
        RulesTarget.shared.rule = identifier
        openWindow(id: RulesReference.windowID)
    }

    private var hasViolation: Bool { findings.contains { $0.step == .violation } }
    private var hasToCheck: Bool { findings.contains { $0.step == .toCheck } }
    private var hasError: Bool { !referenceErrors.isEmpty || !stepError.isEmpty }
    private var empty: Bool { findings.isEmpty && referenceErrors.isEmpty && stepError.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: showOverview) {
                    Label("Gesamtübersicht", systemImage: "chevron.left")
                }
                .buttonStyle(.link)
                if !slidesTitle.isEmpty {
                    Text(slidesTitle).font(.callout).foregroundStyle(.secondary)
                }
                if empty {
                    Label("Keine Befunde auf dieser Folie", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                step(.violation, in: findings)
                if hasViolation && hasToCheck { Divider() }
                step(.toCheck, in: findings)
                if (hasViolation || hasToCheck) && hasError { Divider() }
                if hasError {
                    group(title: Text("Verweise und Schritte"), symbol: "link.badge.plus", color: .secondary,
                           count: referenceErrors.count + stepError.count) {
                        ForEach(Array(referenceErrors.enumerated()), id: \.offset) { _, error in
                            line(symbol: "photo.badge.exclamationmark", color: .red,
                                  text: Text("Verweisfehler: \(error.message)"), rule: nil)
                        }
                        ForEach(Array(stepError.enumerated()), id: \.offset) { _, error in
                            line(symbol: "list.number", color: .orange,
                                  text: Text("Code-Schritte: \(error.message)"), rule: nil)
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Alle Regeln …", systemImage: "book") { showRule(nil) }
                .buttonStyle(.link)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)
        }
        .accessibilityLabel("Befunde")
    }

    @ViewBuilder
    private func step(_ step: Finding.Step, in list: [Finding]) -> some View {
        let filtered = list.filter { $0.step == step }
        if !filtered.isEmpty {
            let color: Color = step == .violation ? .red : .orange
            group(title: Text(step.name), symbol: step.symbol, color: color, count: filtered.count,
                   counterReason: color, counterFont: step == .violation ? .white : .black) {
                ForEach(Array(filtered.enumerated()), id: \.offset) { _, finding in
                    line(symbol: finding.rule.info.symbol, color: color, text: Text(verbatim: finding.message),
                          rule: finding.rule, step: step)
                    if finding.rule == .textOnImage {
                        Button("Lesbarkeit öffnen", systemImage: "arrow.right", action: showBackground)
                            .controlSize(.small)
                            .padding(.leading, 24)
                    }
                }
            }
        }
    }

    private func group(title: Text, symbol: String, color: Color, count: Int, counterReason: Color? = nil,
                        counterFont: Color = .primary, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: symbol).foregroundStyle(color).font(.headline).accessibilityHidden(true)
                title.font(.headline)
                Spacer(minLength: 8)
                // Counter as in the slide bar: red with a white number, orange with a black number.
                Text("\(count)")
                    .font(.callout.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(counterFont)
                    .padding(.horizontal, 8).padding(.vertical, 1)
                    .background(counterReason ?? Color.secondary.opacity(0.2), in: .capsule)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(title), \(count)"))
            .accessibilityAddTraits(.isHeader)
            content()
        }
    }

    private func line(symbol: String, color: Color, text: Text, rule: RuleID?,
                       step: Finding.Step? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(color).frame(width: 16).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                text.fixedSize(horizontal: false, vertical: true)
                if let rule, RuleCatalog.isListed(rule) {
                    Button(rule.info.title) { showRule(rule.rawValue) }
                        .buttonStyle(.link).font(.caption)
                        .help("Regel in der Regelseite zeigen")
                        .accessibilityLabel("Regel: \(rule.info.title)")
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Overall overview in the "Befunde" tab: counter, slides with Befunde and Befunde of the whole deck.
struct FindingsOverview: View {
    let overview: FindingsOverview
    let currentSlide: Slide.ID?
    let select: (Slide.ID) -> Void
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Befunde im Deck").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                if overview.isEmpty {
                    Label("Keine Befunde im Deck", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                }
                HStack(spacing: 8) {
                    counter(overview.violations, Text("Verstöße"), .red, symbol: Finding.Step.violation.symbol)
                    counter(overview.toCheck, Text("Hinweis"), .orange, symbol: Finding.Step.toCheck.symbol)
                    counter(overview.slidesWithFindings, Text("von \(overview.slidesTotal) Folien"), .secondary, symbol: nil)
                }
                if !overview.slides.isEmpty {
                    Text("Folien mit Befunden").font(.headline).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 6) {
                        ForEach(overview.slides, id: \.slideID) { slide in line(slide) }
                    }
                }
                if !overview.deck.isEmpty {
                    Divider()
                    Text("Im ganzen Deck").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(Array(overview.deck.enumerated()), id: \.offset) { _, finding in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: finding.rule.info.symbol)
                                .foregroundStyle(finding.step == .violation ? Color.red : .orange)
                                .frame(width: 16).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: finding.message).fixedSize(horizontal: false, vertical: true)
                                if RuleCatalog.isListed(finding.rule) {
                                    Button(finding.rule.info.title) {
                                        RulesTarget.shared.rule = finding.rule.rawValue
                                        openWindow(id: RulesReference.windowID)
                                    }
                                    .buttonStyle(.link).font(.caption)
                                }
                            }
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Alle Regeln …", systemImage: "book") {
                RulesTarget.shared.rule = nil
                openWindow(id: RulesReference.windowID)
            }
            .buttonStyle(.link).padding(8).frame(maxWidth: .infinity, alignment: .leading).background(.bar)
        }
        .accessibilityLabel("Befunde im Deck")
    }

    /// Counter in the color of the level: tinted surface, border and symbol – text stays in the primary color so that contrast holds.
    private func counter(_ count: Int, _ text: Text, _ color: Color, symbol: String?) -> some View {
        let active = count > 0 && symbol != nil
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                if let symbol {
                    Image(systemName: symbol).font(.callout).foregroundStyle(active ? color : .secondary).accessibilityHidden(true)
                }
                Text("\(count)").font(.title2.weight(.medium)).monospacedDigit()
            }
            text.font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(active ? color.opacity(0.15) : Color.secondary.opacity(0.12), in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(active ? color : .clear, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func line(_ slide: FindingsOverview.SlideInfo) -> some View {
        Button { select(slide.slideID) } label: {
            HStack(spacing: 8) {
                Text("Folie \(slide.number)").monospacedDigit()
                Spacer(minLength: 4)
                if slide.violations > 0 { capsule(slide.violations, .red, .white, "xmark.octagon.fill") }
                if slide.toCheck > 0 { capsule(slide.toCheck, .orange, .black, "exclamationmark.triangle.fill") }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(slide.slideID == currentSlide ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.separator))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Folie \(slide.number), \(slide.title ?? String(localized: "Without Title")), \(slide.violations) Verstöße, \(slide.toCheck) Hinweise"))
    }

    private func capsule(_ count: Int, _ reason: Color, _ font: Color, _ symbol: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.caption2).accessibilityHidden(true)
            Text("\(count)").font(.caption.weight(.semibold)).monospacedDigit()
        }
        .foregroundStyle(font).padding(.horizontal, 7).padding(.vertical, 1)
        .background(reason, in: .capsule)
    }
}
