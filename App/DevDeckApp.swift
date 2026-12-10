import DevDeckCore
import SwiftUI

@main
struct DevDeckApp: App {
    @NSApplicationDelegateAdaptor(DevDeckAppDelegate.self) private var appDelegate

    init() {
        // Messages and names of the domain logic in the language the app runs in (ADR 0013).
        Localization.language = AppLanguage.code
        // Changes to the bundled Themes (developer mode, ADR 0060) apply from the start.
        Setting.loadThemeChanges()
        // Provide tools for the agent in Claude Desktop / Claude Code (ADR 0005) – only if allowed.
        if Setting.agentIsAllowed {
            // Keep the helper program at the fixed location up to date so that the connection survives an app update.
            try? HelperInstallation.install()
            MCPIntegration.shared.start()
        } else {
            MCPIntegration.shared.stop()
        }
    }

    var body: some Scene {
        // At launch without an open file: the Theme picker instead of the Open dialog (ADR 0068).
        Window("Neue Präsentation", id: NewDeckWindow.windowID) {
            NewDeckWindow()
                .frame(minWidth: 640, idealWidth: 760, minHeight: 460, idealHeight: 560)
        }

        DocumentGroup(newDocument: DeckDocument()) { file in
            // Changes via the document binding mark the deck as modified.
            DeckView(deck: file.$document.deck, fileURL: file.fileURL)
        }
        .commands {
            DeckCommands()
            NewCommands()
            CommandGroup(replacing: .help) { HelpCommands() }
            // About window with the app's subtitle (ADR 0017).
            CommandGroup(replacing: .appInfo) {
                Button("Über \(Product.name)") {
                    NSApplication.shared.orderFrontStandardAboutPanel(options: [
                        .credits: NSAttributedString(string: Product.subtitle,
                                                     attributes: [.font: NSFont.systemFont(ofSize: NSFont.smallSystemFontSize),
                                                                  .foregroundColor: NSColor.secondaryLabelColor]),
                    ])
                }
            }
        }

        // Without an open deck: the Theme library as an ordinary window (with a deck: modal in the deck window).
        Window("Dev Deck Hilfe", id: HelpWindow.windowID) {
            HelpWindow()
                .frame(minWidth: 620, idealWidth: 760, minHeight: 440, idealHeight: 600)
        }

        Window("Klassen-Referenz", id: ClassesReference.windowID) {
            ClassesReference()
                .frame(minWidth: 760, idealWidth: 900, minHeight: 520, idealHeight: 700)
        }

        Window("Regeln", id: RulesReference.windowID) {
            RulesReference()
                .frame(minWidth: 520, idealWidth: 640, minHeight: 480, idealHeight: 720)
        }

        Window("Themes", id: ThemeManagement.windowID) {
            ThemeWindow()
                .frame(minWidth: 720, idealWidth: 900, minHeight: 640, idealHeight: 820)
        }

        Settings {
            SettingsView()
        }
    }
}
