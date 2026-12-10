import Foundation

/// Language in which the app runs – follows macOS (ADR 0013).
enum AppSprache {
    static var code: String { Bundle.main.preferredLocalizations.first ?? "de" }
}
