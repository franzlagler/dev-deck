import Foundation

/// The macOS quarantine flag (`com.apple.quarantine`). The sandbox sets it on every file the app writes;
/// a helper tool copied that way does not start (“Operation not permitted”). The app may not remove it itself (ADR 0058).
public enum Quarantine {
    static let attribute = "com.apple.quarantine"

    public static func carriesMarker(_ path: String) -> Bool {
        getxattr(path, attribute, nil, 0, 0, 0) >= 0
    }

    /// Removes the flag; this fails in the app's sandbox.
    @discardableResult
    public static func remove(_ path: String) -> Bool {
        removexattr(path, attribute, 0) == 0
    }

    /// The command the person runs in the Terminal.
    public static func command(`for` path: String) -> String {
        "xattr -d \(attribute) \"\(path)\""
    }
}
