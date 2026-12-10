import DevDeckCore
import SwiftUI

@main
struct DevDeckApp: App {
    @NSApplicationDelegateAdaptor(DevDeckAppDelegate.self) private var appDelegate

    init() {
        // Meldungen und Namen der Fachlogik in der Sprache, in der die App läuft (ADR 0013).
        Lokalisierung.sprache = AppSprache.code
        // Änderungen an den mitgelieferten Themes (Entwicklermodus, ADR 0060) gelten von Anfang an.
        Einstellung.ladeThemeAenderungen()
        // Werkzeuge für den Agent in Claude Desktop / Claude Code bereitstellen (ADR 0005) – nur, wenn erlaubt.
        if Einstellung.agentIstErlaubt {
            // Das Hilfsprogramm am festen Ort aktuell halten, damit die Verbindung ein Update der App überlebt.
            try? HelferInstallation.installiere()
            MCPAnbindung.shared.starte()
        } else {
            MCPAnbindung.shared.stoppe()
        }
    }

    var body: some Scene {
        // Beim Start ohne geöffnete Datei: die Theme-Auswahl statt des Öffnen-Dialogs (ADR 0068).
        Window("Neue Präsentation", id: NeuesDeckFenster.fensterID) {
            NeuesDeckFenster()
                .frame(minWidth: 640, idealWidth: 760, minHeight: 460, idealHeight: 560)
        }

        DocumentGroup(newDocument: DeckDocument()) { file in
            // Änderungen über die Dokument-Bindung markieren das Deck als geändert.
            DeckView(deck: file.$document.deck, dateiURL: file.fileURL)
        }
        .commands {
            DeckBefehle()
            NeuBefehle()
            CommandGroup(replacing: .help) { HilfeBefehle() }
            // Über-Fenster mit dem Untertitel der App (ADR 0017).
            CommandGroup(replacing: .appInfo) {
                Button("Über \(Produkt.name)") {
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [
                        .credits: NSAttributedString(string: Produkt.untertitel,
                                                     attributes: [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                                                                  .foregroundColor: NSColor.secondaryLabelColor]),
                    ])
                }
            }
        }

        // Ohne offenes Deck: die Theme-Bibliothek als gewöhnliches Fenster (mit Deck: Modal im Deck-Fenster).
        Window("Dev Deck Hilfe", id: HilfeFenster.fensterID) {
            HilfeFenster()
                .frame(minWidth: 620, idealWidth: 760, minHeight: 440, idealHeight: 600)
        }

        Window("Klassen-Referenz", id: KlassenReferenz.fensterID) {
            KlassenReferenz()
                .frame(minWidth: 760, idealWidth: 900, minHeight: 520, idealHeight: 700)
        }

        Window("Regeln", id: RegelnReferenz.fensterID) {
            RegelnReferenz()
                .frame(minWidth: 520, idealWidth: 640, minHeight: 480, idealHeight: 720)
        }

        Window("Themes", id: ThemeVerwaltung.fensterID) {
            ThemeFenster()
                .frame(minWidth: 720, idealWidth: 900, minHeight: 640, idealHeight: 820)
        }

        Settings {
            EinstellungenView()
        }
    }
}
