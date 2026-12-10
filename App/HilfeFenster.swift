import DevDeckCore
import SwiftUI

/// Help ▸ Dev Deck Hilfe (⇧⌘/): chapters on the left, their content on the right – Erste Schritte, Folienarten, Kurzbefehle (ADR 0052).
/// Built like the class and rules pages: list on the left, content on the right.
struct HilfeFenster: View {
    static let fensterID = "hilfe"

    @State private var kapitel = Hilfe.kapitel.first?.id ?? ""

    var body: some View {
        NavigationSplitView {
            List(selection: $kapitel) {
                ForEach(Hilfe.kapitel) { k in
                    Label(k.titel, systemImage: k.symbol).tag(k.id)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            ScrollView {
                if let aktuell = Hilfe.kapitel.first(where: { $0.id == kapitel }) {
                    VStack(alignment: .leading, spacing: 18) {
                        if aktuell.id == "kurzbefehle" {
                            KurzbefehleListe()
                        } else {
                            ForEach(aktuell.abschnitte, id: \.ueberschrift) { abschnitt in
                                VStack(alignment: .leading, spacing: 6) {
                                    Text(abschnitt.ueberschrift).font(.headline).accessibilityAddTraits(.isHeader)
                                    Text(abschnitt.text).fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                    }
                    .padding(24)
                    .frame(maxWidth: 640, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .navigationTitle(Hilfe.kapitel.first(where: { $0.id == kapitel })?.titel ?? String(localized: "Dev Deck Hilfe"))
        }
    }
}

/// The shortcuts by group: name on the left, keys on the right. VoiceOver reads name and keys together per row.
private struct KurzbefehleListe: View {
    var body: some View {
        ForEach(Hilfe.kurzbefehle, id: \.name) { gruppe in
            VStack(alignment: .leading, spacing: 6) {
                Text(gruppe.name).font(.headline).accessibilityAddTraits(.isHeader)
                ForEach(gruppe.befehle, id: \.name) { befehl in
                    HStack {
                        Text(befehl.name)
                        Spacer()
                        Text(befehl.tasten).font(.body.monospaced()).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    Divider()
                }
            }
        }
    }
}

/// The entries of the Help menu: Help, then the two reference works, then the agent setup.
struct HilfeBefehle: View {
    @Environment(\.openWindow) private var oeffneFenster
    @Environment(\.openSettings) private var oeffneEinstellungen

    var body: some View {
        Button("Dev Deck Hilfe") { oeffneFenster(id: HilfeFenster.fensterID) }
            .keyboardShortcut("/", modifiers: [.command, .shift])
        Divider()
        KlassenReferenzBefehl()
        RegelnReferenzBefehl()
        Divider()
        Button("Agent einrichten …") {
            EinstellungenZiel.shared.seite = .agent
            oeffneEinstellungen()
        }
    }
}
