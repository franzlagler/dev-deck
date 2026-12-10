import Foundation

/// Die Quarantäne-Markierung von macOS (`com.apple.quarantine`). Die Sandbox setzt sie auf jede Datei, die die App schreibt;
/// ein so kopiertes Hilfsprogramm startet nicht („Operation not permitted“). Die App darf sie selbst nicht entfernen (ADR 0058).
public enum Quarantaene {
    static let attribut = "com.apple.quarantine"

    public static func traegtMarkierung(_ pfad: String) -> Bool {
        getxattr(pfad, attribut, nil, 0, 0, 0) >= 0
    }

    /// Entfernt die Markierung; in der Sandbox der App schlägt das fehl.
    @discardableResult
    public static func entferne(_ pfad: String) -> Bool {
        removexattr(pfad, attribut, 0) == 0
    }

    /// Der Befehl, den die Person im Terminal ausführt.
    public static func befehl(fuer pfad: String) -> String {
        "xattr -d \(attribut) \"\(pfad)\""
    }
}
