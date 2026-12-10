import DevDeckCore
import Observation
import SwiftUI

/// Which rule the rules page should show when it is opened from a Befund.
@MainActor
@Observable
final class RulesTarget {
    static let shared = RulesTarget()
    /// Identifier of the rule (`RegelInfo.kennung`).
    var rule: String?
}

/// Help ▸ Regeln: like the class reference – on the left the topic groups with symbol and count, on the right the rules of the
/// group as cards. At the top the type of check filters; the search goes through all rules. The links to the W3C open in the browser
/// (ADR 0032); otherwise the page stays offline.
struct RulesReference: View {
    static let windowID = "rules"

    @State private var search = ""
    /// "alle" or `RegelGruppe.rawValue`; as text so that "Alle Regeln" remains selectable in the list.
    @State private var selection = "all"
    @State private var kind: CheckType?
    @State private var target = RulesTarget.shared

    private var catalog: [RuleInfo] { RuleCatalog.all }
    private var group: RuleGroup? { RuleGroup(rawValue: selection) }

    private var filtered: [RuleInfo] {
        let term = search.trimmingCharacters(in: .whitespaces).lowercased()
        return catalog.filter { info in
            (group == nil || term != "" || info.group == group)
                && (kind == nil || info.checkType == kind)
                && (term.isEmpty
                    || "\(info.title) \(info.check) \(info.fix) \(info.criteria.map { "\($0.number) \($0.name)" }.joined(separator: " "))"
                        .lowercased().contains(term))
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selection) {
                Label("Alle Regeln", systemImage: "list.bullet").badge(catalog.count).tag("all")
                ForEach(RuleGroup.allCases, id: \.self) { g in
                    Label(g.name, systemImage: g.symbol).badge(catalog.filter { $0.group == g }.count).tag(g.rawValue)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
        } detail: {
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if filtered.isEmpty { ContentUnavailableView.search(text: search) }
                        ForEach(filtered, id: \.identifier) { info in
                            if info.identifier != filtered.first?.identifier { Divider().padding(.vertical, 8) }
                            RuleEntry(info: info, target: target.rule == info.identifier).id(info.identifier)
                        }
                    }
                    .padding()
                    .frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onAppear { jump(reader) }
                .onChange(of: target.rule) { _, _ in jump(reader) }
            }
        }
        .searchable(text: $search, prompt: "Regeln durchsuchen")
        .toolbar {
            ToolbarItem {
                Picker("Prüfart", selection: $kind) {
                    Text("Alle Prüfarten").tag(CheckType?.none)
                    ForEach([CheckType.automatically, .partially, .themselves], id: \.self) { Text($0.name).tag(CheckType?.some($0)) }
                }
                .help("Regeln nach Prüfart filtern")
            }
        }
        .navigationTitle("Regeln")
    }

    /// Jumps to the rule that a Befund or link requests: choose the group, clear the filter, scroll there.
    private func jump(_ reader: ScrollViewProxy) {
        guard let identifier = target.rule, let info = catalog.first(where: { $0.identifier == identifier }) else { return }
        search = ""
        kind = nil
        selection = info.group.rawValue
        DispatchQueue.main.async { withAnimation { reader.scrollTo(identifier, anchor: .top) } }
    }
}

/// A rule in the style of documentation: heading, type of check, text, remedy and WCAG criteria – all open.
private struct RuleEntry: View {
    let info: RuleInfo
    /// The entry was requested from a Befund: subtly highlighted.
    let target: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(info.title, systemImage: info.symbol)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                Label(info.checkType.name, systemImage: info.checkType == .themselves ? "hand.point.up.left" : "checkmark.seal")
                ForEach(info.steps, id: \.self) { step in
                    Label(step.name, systemImage: step.symbol)
                        .foregroundStyle(step == .violation ? Color.red : Color.orange)
                        .help(step == .violation
                              ? String(localized: "Nachgewiesen: Der Agent wird gesperrt, vor Präsentieren und Export erscheint eine Warnung.")
                              : String(localized: "Die App kann es nicht sicher beurteilen: Du prüfst selbst. Keine Sperre, keine Warnung."))
                }
            }
            .font(.callout).foregroundStyle(.secondary)
            Text(verbatim: info.check).fixedSize(horizontal: false, vertical: true)
            (Text("So behebst du es:").foregroundStyle(.secondary) + Text(verbatim: " " + info.fix))
                .fixedSize(horizontal: false, vertical: true)
            if info.criteria.isEmpty {
                Text("Kein WCAG-Kriterium: Das ist eine Regel der App.").foregroundStyle(.secondary)
            }
            // Opens the W3C's explanation in the browser; the app itself does not connect.
            ForEach(info.criteria, id: \.number) { k in
                Link(destination: k.url) {
                    Label("\(k.number) \(k.name) (Stufe \(k.step))", systemImage: "arrow.up.right.square")
                }
                .help("Erläuterung beim W3C im Browser öffnen (englisch)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .padding(10)
        .background(target ? Color.accentColor.opacity(0.12) : .clear, in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }
}

/// Look up Hilfe ▸ Regeln.
struct RulesReferenceCommand: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Regeln nachschlagen") {
            RulesTarget.shared.rule = nil
            openWindow(id: RulesReference.windowID)
        }
    }
}
