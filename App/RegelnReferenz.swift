import DevDeckCore
import Observation
import SwiftUI

/// Which rule the rules page should show when it is opened from a Befund.
@MainActor
@Observable
final class RegelnZiel {
    static let shared = RegelnZiel()
    /// Identifier of the rule (`RegelInfo.kennung`).
    var regel: String?
}

/// Help ▸ Regeln: like the class reference – on the left the topic groups with symbol and count, on the right the rules of the
/// group as cards. At the top the type of check filters; the search goes through all rules. The links to the W3C open in the browser
/// (ADR 0032); otherwise the page stays offline.
struct RegelnReferenz: View {
    static let fensterID = "regeln"

    @State private var suche = ""
    /// "alle" or `RegelGruppe.rawValue`; as text so that "Alle Regeln" remains selectable in the list.
    @State private var auswahl = "alle"
    @State private var art: Pruefart?
    @State private var ziel = RegelnZiel.shared

    private var katalog: [RegelInfo] { Regelkatalog.alle }
    private var gruppe: RegelGruppe? { RegelGruppe(rawValue: auswahl) }

    private var gefiltert: [RegelInfo] {
        let begriff = suche.trimmingCharacters(in: .whitespaces).lowercased()
        return katalog.filter { info in
            (gruppe == nil || begriff != "" || info.gruppe == gruppe)
                && (art == nil || info.pruefart == art)
                && (begriff.isEmpty
                    || "\(info.titel) \(info.pruefung) \(info.behebung) \(info.kriterien.map { "\($0.nummer) \($0.name)" }.joined(separator: " "))"
                        .lowercased().contains(begriff))
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $auswahl) {
                Label("Alle Regeln", systemImage: "list.bullet").badge(katalog.count).tag("alle")
                ForEach(RegelGruppe.allCases, id: \.self) { g in
                    Label(g.name, systemImage: g.symbol).badge(katalog.filter { $0.gruppe == g }.count).tag(g.rawValue)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 230, max: 280)
        } detail: {
            ScrollViewReader { leser in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if gefiltert.isEmpty { ContentUnavailableView.search(text: suche) }
                        ForEach(gefiltert, id: \.kennung) { info in
                            if info.kennung != gefiltert.first?.kennung { Divider().padding(.vertical, 8) }
                            RegelEintrag(info: info, ziel: ziel.regel == info.kennung).id(info.kennung)
                        }
                    }
                    .padding()
                    .frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .onAppear { springe(leser) }
                .onChange(of: ziel.regel) { _, _ in springe(leser) }
            }
        }
        .searchable(text: $suche, prompt: "Regeln durchsuchen")
        .toolbar {
            ToolbarItem {
                Picker("Prüfart", selection: $art) {
                    Text("Alle Prüfarten").tag(Pruefart?.none)
                    ForEach([Pruefart.automatisch, .teilweise, .selbst], id: \.self) { Text($0.name).tag(Pruefart?.some($0)) }
                }
                .help("Regeln nach Prüfart filtern")
            }
        }
        .navigationTitle("Regeln")
    }

    /// Jumps to the rule that a Befund or link requests: choose the group, clear the filter, scroll there.
    private func springe(_ leser: ScrollViewProxy) {
        guard let kennung = ziel.regel, let info = katalog.first(where: { $0.kennung == kennung }) else { return }
        suche = ""
        art = nil
        auswahl = info.gruppe.rawValue
        DispatchQueue.main.async { withAnimation { leser.scrollTo(kennung, anchor: .top) } }
    }
}

/// A rule in the style of documentation: heading, type of check, text, remedy and WCAG criteria – all open.
private struct RegelEintrag: View {
    let info: RegelInfo
    /// The entry was requested from a Befund: subtly highlighted.
    let ziel: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(info.titel, systemImage: info.symbol)
                .font(.title3.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: 10) {
                Label(info.pruefart.name, systemImage: info.pruefart == .selbst ? "hand.point.up.left" : "checkmark.seal")
                ForEach(info.stufen, id: \.self) { stufe in
                    Label(stufe.name, systemImage: stufe.symbol)
                        .foregroundStyle(stufe == .verstoss ? Color.red : Color.orange)
                        .help(stufe == .verstoss
                              ? String(localized: "Nachgewiesen: Der Agent wird gesperrt, vor Präsentieren und Export erscheint eine Warnung.")
                              : String(localized: "Die App kann es nicht sicher beurteilen: Du prüfst selbst. Keine Sperre, keine Warnung."))
                }
            }
            .font(.callout).foregroundStyle(.secondary)
            Text(verbatim: info.pruefung).fixedSize(horizontal: false, vertical: true)
            (Text("So behebst du es:").foregroundStyle(.secondary) + Text(verbatim: " " + info.behebung))
                .fixedSize(horizontal: false, vertical: true)
            if info.kriterien.isEmpty {
                Text("Kein WCAG-Kriterium: Das ist eine Regel der App.").foregroundStyle(.secondary)
            }
            // Opens the W3C's explanation in the browser; the app itself does not connect.
            ForEach(info.kriterien, id: \.nummer) { k in
                Link(destination: k.url) {
                    Label("\(k.nummer) \(k.name) (Stufe \(k.stufe))", systemImage: "arrow.up.right.square")
                }
                .help("Erläuterung beim W3C im Browser öffnen (englisch)")
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .textSelection(.enabled)
        .padding(10)
        .background(ziel ? Color.accentColor.opacity(0.12) : .clear, in: .rect(cornerRadius: 8))
        .accessibilityElement(children: .contain)
    }
}

/// Look up Hilfe ▸ Regeln.
struct RegelnReferenzBefehl: View {
    @Environment(\.openWindow) private var oeffneFenster

    var body: some View {
        Button("Regeln nachschlagen") {
            RegelnZiel.shared.regel = nil
            oeffneFenster(id: RegelnReferenz.fensterID)
        }
    }
}
