import DevDeckCore
import AppKit
import Observation
import SwiftUI
import UniformTypeIdentifiers

/// Schlüssel der App-weiten Vorlieben (UserDefaults / @AppStorage).
enum Einstellung {
    static let autor = "autor"
    static let neuesDeckTheme = "neuesDeckTheme"          // Kennung aus der Theme-Bibliothek
    static let agentErlaubt = "agentErlaubt"              // „Agent verwenden“: standardmäßig aus
    static let agentRechte = "agentRechte"                // AgentRechte.rawValue; standardmäßig „bearbeiten“, Löschen aus
    static let agentMarkierung = "agentMarkierung"        // standardmäßig an
    static let agentProgramme = "agentProgramme"          // AgentProgrammStand als Daten: wer wann Werkzeuge aufgerufen hat

    static func programmStand() -> AgentProgrammStand {
        (UserDefaults.standard.data(forKey: agentProgramme)).flatMap { try? AgentProgrammStand(daten: $0) } ?? AgentProgrammStand()
    }

    /// Merkt sich, dass dieses Programm gerade Werkzeuge aufgerufen hat.
    static func merkeProgramm(_ programm: AgentProgramm?) {
        guard let programm else { return }
        var stand = programmStand()
        stand.sah(programm)
        UserDefaults.standard.set(stand.daten, forKey: agentProgramme)
    }
    static let themesEntsperrt = "themesEntsperrt"        // Entwicklermodus, nur per `defaults write` (ADR 0060)
    static let themeAenderungen = "themeAenderungen"      // ThemeAenderungen als Daten: Unterschiede der mitgelieferten Themes

    /// Den Entwicklermodus gibt es nur in Debug-Builds; in der ausgelieferten App ist er weder sichtbar noch wirksam (ADR 0069).
    static var entwicklermodusMoeglich: Bool {
        #if DEBUG
        true
        #else
        false
        #endif
    }

    static func ladeThemeAenderungen() {
        guard entwicklermodusMoeglich else {
            ThemeUeberschreibungen.setze(ThemeAenderungen())
            return
        }
        let daten = UserDefaults.standard.data(forKey: themeAenderungen)
        ThemeUeberschreibungen.setze(daten.flatMap { try? ThemeAenderungen(daten: $0) } ?? ThemeAenderungen())
    }

    static func speichereThemeAenderungen(_ neu: ThemeAenderungen) {
        UserDefaults.standard.set(neu.istLeer ? nil : neu.daten, forKey: themeAenderungen)
        ThemeUeberschreibungen.setze(neu)
    }

    static let editorSchriftgroesse = "editorSchriftgroesse"
    static let editorKlassenvorschlaege = "editorKlassenvorschlaege"          // standardmäßig an
    static let editorEinrueckenBeimVerlassen = "editorEinrueckenBeimVerlassen" // standardmäßig aus
    static let publikumBildschirm = "publikumBildschirm"  // "" = automatisch
    static let zielzeitMinuten = "zielzeitMinuten"        // 0 = keine
    static let praesentierenUhr = "praesentierenUhr"      // Uhrzeit in der Presenter-Ansicht; standardmäßig an
    static let notizenSchriftgroesse = "notizenSchriftgroesse"
    static let fernbedienungErlaubt = "fernbedienungErlaubt" // standardmäßig aus (ADR 0020)
    static let fernbedienungPIN = "fernbedienungPIN"      // vier Ziffern, von der App erzeugt

    static var autorName: String { UserDefaults.standard.string(forKey: autor) ?? "" }
    static var agentIstErlaubt: Bool { UserDefaults.standard.bool(forKey: agentErlaubt) }
    static var agentRechtestufe: AgentRechte {
        AgentRechte(rawValue: UserDefaults.standard.string(forKey: agentRechte) ?? "") ?? .bearbeiten
    }
    static var klassenvorschlaegeAn: Bool { UserDefaults.standard.object(forKey: editorKlassenvorschlaege) as? Bool ?? true }
    static var einrueckenBeimVerlassen: Bool { UserDefaults.standard.bool(forKey: editorEinrueckenBeimVerlassen) }
}

/// Reiter der Einstellungen; „Hilfe ▸ Agent einrichten …“ öffnet sie beim Agent.
enum EinstellungenSeite: Hashable { case allgemein, praesentieren, agent }

@MainActor
@Observable
final class EinstellungenZiel {
    static let shared = EinstellungenZiel()
    var seite = EinstellungenSeite.allgemein
}

/// Einstellungen (Dev Deck → Einstellungen …, ⌘,): App-weite Vorlieben – was die Person an diesem Mac mag. Was zum Deck gehört
/// (Sprache, Seitentitel), steht beim Deck, nicht hier. Die Theme-Bibliothek ist ein eigenes Fenster (Format ▸ Themes verwalten …).
struct EinstellungenView: View {
    @State private var ziel = EinstellungenZiel.shared

    var body: some View {
        TabView(selection: $ziel.seite) {
            Tab("Allgemein", systemImage: "gearshape", value: EinstellungenSeite.allgemein) { AllgemeinEinstellungen() }
            Tab("Präsentieren", systemImage: "play.rectangle", value: EinstellungenSeite.praesentieren) { PraesentierenEinstellungen() }
            Tab("Agent", systemImage: "sparkles", value: EinstellungenSeite.agent) { AgentEinstellungen() }
        }
        // Gleiche Höhe für alle Reiter: Das Fenster springt beim Wechseln nicht.
        .frame(width: 560, height: 560)
    }
}

private struct AllgemeinEinstellungen: View {
    @AppStorage(Einstellung.autor) private var autor = ""
    @AppStorage(Einstellung.neuesDeckTheme) private var theme = ThemeBibliothek.standardKennung
    @AppStorage(Einstellung.editorSchriftgroesse) private var groesse = 13.0
    @AppStorage(Einstellung.editorKlassenvorschlaege) private var vorschlaege = true
    @AppStorage(Einstellung.editorEinrueckenBeimVerlassen) private var einruecken = false
    @State private var speicher = ThemeBibliothekSpeicher.shared

    var body: some View {
        Form {
            Section("Decks") {
                TextField("Autorenname", text: $autor, prompt: Text("z. B. Vor- und Nachname"))
                    .help("Steht in den Metadaten von HTML- und PDF-Exporten.")
                Picker("Theme neuer Decks", selection: $theme) {
                    ForEach(speicher.bibliothek.alle, id: \.kennung) { Text($0.name).tag($0.kennung) }
                }
            }
            Section("Editor") {
                VStack(alignment: .leading, spacing: 6) {
                    Slider(value: $groesse, in: 11...24, step: 1) {
                        Text("Schriftgröße")
                    } minimumValueLabel: {
                        Text("11")
                    } maximumValueLabel: {
                        Text("24")
                    }
                    .accessibilityValue("\(Int(groesse)) Punkt")
                    Text("<h2>Schriftgröße \(Int(groesse)) pt</h2>")
                        .font(.system(size: groesse, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                Toggle("Klassenvorschläge in class=\"…\"", isOn: $vorschlaege)
                    .help("Beim Tippen in einem class-Attribut erscheint eine Liste der Klassen.")
                Toggle("HTML beim Verlassen der Folie einrücken", isOn: $einruecken)
                    .help("Rückt das HTML nach seiner Verschachtelung ein, sobald du zu einer anderen Folie wechselst. Ändert sonst nichts.")
            }
        }
        .formStyle(.grouped)
    }
}

private struct PraesentierenEinstellungen: View {
    @AppStorage(Einstellung.publikumBildschirm) private var bildschirm = ""
    @AppStorage(Einstellung.zielzeitMinuten) private var zielzeit = 0
    @AppStorage(Einstellung.praesentierenUhr) private var uhr = true
    @AppStorage(Einstellung.notizenSchriftgroesse) private var notizen = 28.0

    var body: some View {
        Form {
            Section("Presenter-Ansicht") {
                VStack(alignment: .leading, spacing: 4) {
                    Picker("Folie fürs Publikum auf", selection: $bildschirm) {
                        Text("Automatisch (externer Bildschirm)").tag("")
                        ForEach(NSScreen.screens, id: \.localizedName) { Text($0.localizedName).tag($0.localizedName) }
                    }
                    Text("Mit einem Bildschirm zeigt P die Presenter-Ansicht, mit zweien S die Bildschirme getauscht.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 4) {
                    Stepper(zielzeit == 0 ? "Zielzeit: keine" : "Zielzeit: \(zielzeit) min", value: $zielzeit, in: 0...240, step: 5)
                    Text("Die Presenter-Ansicht zeigt dann die verbleibende Zeit und meldet, wenn sie überschritten ist.")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Toggle("Uhrzeit anzeigen", isOn: $uhr)
                Stepper("Schriftgröße der Notizen: \(Int(notizen)) pt", value: $notizen, in: 16...48, step: 2)
            }
            FernbedienungEinstellungen()
        }
        .formStyle(.grouped)
    }
}

/// iPhone als Fernbedienung (ADR 0020): standardmäßig aus; die PIN erzeugt die App, neu erzeugbar.
private struct FernbedienungEinstellungen: View {
    @AppStorage(Einstellung.fernbedienungErlaubt) private var erlaubt = false
    @AppStorage(Einstellung.fernbedienungPIN) private var pin = ""

    private var gesprochen: String { pin.map(String.init).joined(separator: " ") }

    var body: some View {
        Section {
            Toggle("iPhone als Fernbedienung", isOn: $erlaubt)
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("PIN")
                    Text("Auf dem iPhone einzugeben").font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Text(pin)
                    .font(.title2.monospacedDigit())
                    .textSelection(.enabled)
                    .accessibilityLabel("PIN \(gesprochen)")
                Button {
                    pin = FernbedienungsPIN.erneuere()
                    AccessibilityNotification.Announcement(String(localized: "Neue PIN \(gesprochen)")).post()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help("Neue PIN erzeugen")
                .accessibilityLabel("Neue PIN erzeugen")
            }
        } header: {
            Text("Fernbedienung")
        } footer: {
            Text("Während des Präsentierens zeigt die Presenter-Ansicht einen QR-Code. Das iPhone muss im selben Netz sein – im fremden WLAN den Mac mit dem persönlichen Hotspot des iPhones verbinden. Steuern darf nur, wer die PIN eingibt.")
        }
        .onAppear { pin = FernbedienungsPIN.aktuell }
    }
}
