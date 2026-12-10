import Foundation

/// Sprache, in der die App läuft – folgt macOS (ADR 0013).
enum AppSprache {
    static var code: String { Bundle.main.preferredLocalizations.first ?? "de" }
}
