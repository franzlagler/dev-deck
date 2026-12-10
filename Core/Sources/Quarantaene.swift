import Foundation

/// The macOS quarantine flag (`com.apple.quarantine`). The sandbox sets it on every file the app writes;
/// a helper tool copied that way does not start („Operation not permitted“). The app may not remove it itself (ADR 0058).
public enum Quarantaene {
    static let attribut = "com.apple.quarantine"

    public static func traegtMarkierung(_ pfad: String) -> Bool {
        getxattr(pfad, attribut, nil, 0, 0, 0) >= 0
    }

    /// Removes the flag; this fails in the app's sandbox.
    @discardableResult
    public static func entferne(_ pfad: String) -> Bool {
        removexattr(pfad, attribut, 0) == 0
    }

    /// The command the person runs in the Terminal.
    public static func befehl(fuer pfad: String) -> String {
        "xattr -d \(attribut) \"\(pfad)\""
    }
}
