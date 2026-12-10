import DevDeckCore
import Foundation

/// The helper program `devdeck-mcp` at a fixed location: `~/.devdeck/devdeck-mcp`. Claude Code and Claude Desktop launch it from
/// there, not from the app – so the connection does not break when the app is moved or updated, and the instructions
/// are correct on every Mac with its own user folder. The app keeps the copy up to date.
@MainActor
enum HelperInstallation {
    static let fileName = "devdeck-mcp"

    static var folder: String { "\(MCPIntegration.homeDirectory())/\(ConnectionLog.folderName)" }
    /// The path the programs launch.
    static var target: String { "\(folder)/\(fileName)" }
    /// The path for display, with `~`.
    static var displayPath: String { "~/\(ConnectionLog.folderName)/\(fileName)" }
    private static var source: String { Bundle.main.bundleURL.appending(path: "Contents/MacOS/\(fileName)").path }

    enum State: Equatable {
        /// `gesperrt`: The copy carries the quarantine flag; macOS does not launch it (ADR 0058).
        case missing, outdated, locked, current, withoutSource
    }

    static var state: State {
        let fm = FileManager.default
        guard fm.fileExists(atPath: source) else { return .withoutSource }
        guard fm.isExecutableFile(atPath: target) else { return .missing }
        guard fm.contentsEqual(atPath: source, andPath: target) else { return .outdated }
        return Quarantine.carriesMarker(target) ? .locked : .current
    }

    /// Copies the helper program to the fixed location if it is missing or outdated.
    static func install() throws {
        guard state == .missing || state == .outdated else { return }
        let fm = FileManager.default
        try fm.createDirectory(atPath: folder, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        if fm.fileExists(atPath: target) { try fm.removeItem(atPath: target) }
        try fm.copyItem(atPath: source, toPath: target)
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: target)
    }

    /// Deletes the folder and copies the helper program again.
    static func setBack() throws {
        try? FileManager.default.removeItem(atPath: folder)
        try install()
    }

    /// The command that removes the quarantine flag.
    static var releaseCommand: String { Quarantine.command(for: target) }

    /// The command for Claude Code, with this Mac's path.
    static var claudeCodeCommand: String { #"claude mcp add --scope user dev-deck -- "\#(target)""# }
    /// The entry for Claude Desktop, to be pasted in by hand.
    static var claudeDesktopEntry: String {
        """
        "dev-deck": {
          "command": "\(target)"
        }
        """
    }
}
