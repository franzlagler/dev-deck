import DevDeckCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Settings ▸ Agent: first the question of whether you want the agent at all. Only then program, setup and permissions.
struct AgentSettings: View {
    @AppStorage(Setting.agentAllowed) private var allowed = false
    @AppStorage(Setting.agentPermissions) private var permissions = AgentPermissions.edit.rawValue
    @AppStorage(Setting.agentMarker) private var marker = true
    @State private var integration = MCPIntegration.shared
    @State private var copied: String?
    @State private var message: String?
    @State private var checkLines: [String] = []
    @State private var helper = HelperInstallation.state
    @State private var confirmReset = false
    @AppStorage(Setting.agentPrograms) private var stateData = Data()
    @State private var open: Set<AgentProgram> = []
    @State private var entered: Set<AgentProgram> = Self.checkEntries()

    private var state: AgentProgramState { (try? AgentProgramState(data: stateData)) ?? AgentProgramState() }
    /// Set up means: The program has the entry, or it has already called tools.
    private func isConfigured(_ p: AgentProgram) -> Bool { entered.contains(p) || state.seen(p) != nil }
    private var configuredPrograms: [AgentProgram] { AgentProgram.allCases.filter(isConfigured) }
    private var connected: Bool { !configuredPrograms.isEmpty }

    /// Reads the configurations of Claude Code and Claude Desktop (read-only) and looks for the entry "dev-deck".
    private static func checkEntries() -> Set<AgentProgram> {
        let home = MCPIntegration.homeDirectory()
        let files: [AgentProgram: String] = [
            .claudeCode: "\(home)/.claude.json",
            .claudeDesktop: "\(home)/Library/Application Support/Claude/claude_desktop_config.json",
        ]
        return Set(files.compactMap { program, path in
            guard let data = FileManager.default.contents(atPath: path), ClaudeDesktopConfiguration.hasEntry(in: data) else { return nil }
            return program
        })
    }


    var body: some View {
        Form {
            Section {
                Toggle("Use the agent", isOn: $allowed)
                    .onChange(of: allowed) { _, new in
                        if new {
                            installHelper()
                            integration.start()
                        } else {
                            integration.stop()
                        }
                    }
            } footer: {
                Text(allowed
                     ? "Claude comes through Claude Code or Claude Desktop and reads and edits the frontmost deck. Dev Deck itself calls no AI."
                     : "Off: no connection runs, and no program can reach Dev Deck. Turn it on when Claude should work with your decks.")
            }

            if allowed {
                statusHeader
                setUp
                Section {
                    Picker("Permissions", selection: $permissions) {
                        ForEach(AgentPermissions.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) }
                    }
                    if let step = AgentPermissions(rawValue: permissions) {
                        Label(step.explanation, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
                    }
                    Toggle("Highlight the window while Claude is working", isOn: $marker)
                } header: {
                    Text("What Claude may do")
                } footer: {
                    Text("Deleting slides is off by default. Whatever Claude may not do returns a message, and it asks you.")
                }
                connection
            }
        }
        .formStyle(.grouped)
        .onAppear { helper = HelperInstallation.state }
    }

    // MARK: Setup

    private var status: AgentSetup.Status {
        let h: AgentSetup.Helper = switch helper {
        case .current: .ready
        case .locked: .locked
        case .outdated: .outdated
        case .missing, .withoutSource: .missing
        }
        return AgentSetup.status(helper: h, integrationRuns: integration.port != nil, connected: connected)
    }

    /// One sentence on where it stands: green connected, yellow something still to do, red does not start.
    @ViewBuilder private var statusHeader: some View {
        let s = status
        let (symbol, color): (String, Color) = switch s {
        case .connected: ("checkmark.circle.fill", .green)
        case .readyToTheConnect: ("sparkles", .accentColor)
        case .integrationRunsNot: ("exclamationmark.triangle.fill", .red)
        case .locked, .helperToolMissing: ("lock.fill", .orange)
        }
        Section {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title).foregroundStyle(color).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitle(s)).font(.headline)
                    Text(statusText(s)).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private func statusTitle(_ s: AgentSetup.Status) -> String {
        guard s == .connected else { return s.title }
        let programs = configuredPrograms
        let names = programs.map(\.name).formatted(.list(type: .and))
        return programs.count == 1 ? String(localized: "\(names) is connected") : String(localized: "\(names) are connected")
    }

    private func statusText(_ s: AgentSetup.Status) -> String {
        guard s == .connected else { return s.explanation }
        let missing = AgentProgram.allCases.filter { !isConfigured($0) }
        return missing.isEmpty ? s.explanation : String(localized: "\(missing.map(\.name).formatted(.list(type: .and))) is still missing.")
    }

    @ViewBuilder private var setUp: some View {
        let locked = helper == .locked
        let ready = helper == .current
        Section {
            step(1, ready || locked ? "Connection installed" : "Install connection", done: ready || locked) {
                LabeledContent("Helper") {
                    Label(helperText, systemImage: ready ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(ready ? Color.green : Color.orange)
                }
                .help("Claude starts it from this fixed place, not from the app, so the connection survives when you move or update the app.")
                if helper == .missing || helper == .outdated {
                    Button("Install helper") { installHelper() }
                }
            }
            if locked {
                step(2, "Allow", done: false) {
                    Text("macOS holds back the copied file because it comes from the app's sandbox. Run this once in Terminal:")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Text(HelperInstallation.releaseCommand).font(.callout.monospaced()).textSelection(.enabled)
                    HStack {
                        Button(copied == "release" ? "Copied" : "Copy Command") { copy(HelperInstallation.releaseCommand, "release") }
                        Button("Check again") { helper = HelperInstallation.state }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Label {
                    Text("Connect to Claude").font(.headline)
                } icon: {
                    Image(systemName: "\(locked ? 3 : 2).circle").foregroundStyle(.secondary)
                }
                chain(locked: locked)
                ForEach(AgentProgram.allCases, id: \.self) { programCard($0) }
            }
            .padding(.vertical, 4)
            .disabled(locked)
            .opacity(locked ? 0.5 : 1)
            if ready || locked {
                Button("Reset …", role: .destructive) { confirmReset = true }
                    .help("Deletes ~/.devdeck and installs the helper again.")
            }
        } header: {
            Text("Set up")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            helper = HelperInstallation.state
            entered = Self.checkEntries()
        }
        .confirmationDialog("Reset helper?", isPresented: $confirmReset) {
            Button("Reset", role: .destructive) { setBack() }
        } message: {
            Text("The ~/.devdeck folder is deleted and created again. Entries in Claude Code or Claude Desktop stay.")
        }
    }

    /// A step of the setup with a number; completed steps show a checkmark.
    private func step<Content: View>(_ number: Int, _ title: LocalizedStringKey, done: Bool, @ViewBuilder content: () -> Content) -> some View {
        let header = Label {
            Text(title).font(.headline)
        } icon: {
            Image(systemName: done ? "checkmark.circle.fill" : "\(number).circle")
                .foregroundStyle(done ? Color.green : Color.secondary)
        }
        let body = content()
        return Group {
            if done {
                // Completed steps collapse; the details remain one click away.
                DisclosureGroup { VStack(alignment: .leading, spacing: 8) { body }.padding(.top, 4) } label: { header }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    header
                    body
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    // MARK: Programs

    /// Dev Deck → connection → the two programs, each with its own state.
    private func chain(locked: Bool) -> some View {
        HStack(alignment: .center, spacing: 0) {
            node("sparkles.rectangle.stack", "Dev Deck", color: .green)
            line
            node(locked ? "lock.fill" : "powerplug.fill", "Connection", color: locked ? .orange : .green)
            line
            VStack(alignment: .leading, spacing: 8) {
                ForEach(AgentProgram.allCases, id: \.self) { p in
                    node(p == .claudeCode ? "terminal" : "macwindow", p.name, color: isConfigured(p) ? .green : .secondary, horizontal: true)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Dev Deck, connection, \(AgentProgram.allCases.map { "\($0.name): " + (isConfigured($0) ? String(localized: "connected") : String(localized: "not configured")) }.joined(separator: ", "))"))
    }

    private var line: some View {
        Rectangle().fill(.secondary.opacity(0.4)).frame(width: 24, height: 2)
    }

    private func node(_ symbol: String, _ title: String, color: Color, horizontal: Bool = false) -> some View {
        let tile = Image(systemName: symbol)
            .font(.title3)
            .foregroundStyle(color)
            .frame(width: 36, height: 36)
            .background(color.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
        return Group {
            if horizontal {
                HStack(spacing: 8) { tile; Text(title).font(.callout) }
            } else {
                VStack(spacing: 4) { tile; Text(title).font(.caption) }
            }
        }
    }

    private func programCard(_ p: AgentProgram) -> some View {
        let ok = isConfigured(p)
        let expanded = Binding(
            get: { !ok || open.contains(p) },
            set: { if $0 { open.insert(p) } else { open.remove(p) } }
        )
        return DisclosureGroup(isExpanded: expanded) {
            VStack(alignment: .leading, spacing: 8) { programContent(p, ok: ok) }.padding(.top, 6)
        } label: {
            HStack {
                Image(systemName: ok ? "checkmark.circle.fill" : "circle.dashed").foregroundStyle(ok ? Color.green : Color.secondary)
                Text(p.name).font(.headline)
                Spacer()
                Text(stateText(p, ok: ok)).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private func stateText(_ p: AgentProgram, ok: Bool) -> String {
        guard ok else { return String(localized: "not set up yet") }
        if let date = state.seen(p) {
            return String(localized: "last seen \(date.formatted(.relative(presentation: .named)))")
        }
        return String(localized: "set up")
    }

    @ViewBuilder private func programContent(_ p: AgentProgram, ok: Bool) -> some View {
        switch p {
        case .claudeCode:
            Text("Run once in the terminal:").foregroundStyle(.secondary)
            Text(HelperInstallation.claudeCodeCommand).font(.callout.monospaced()).textSelection(.enabled)
            Button(copied == "code" ? "Copied" : "Copy Command") { copy(HelperInstallation.claudeCodeCommand, "code") }
        case .claudeDesktop:
            Button("Add to Claude Desktop…") { wouldA() }
            if let message {
                Text(message).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            DisclosureGroup("Add the entry yourself") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(HelperInstallation.claudeDesktopEntry).font(.callout.monospaced()).textSelection(.enabled)
                    Button(copied == "desktop" ? "Copied" : "Copy Entry") { copy(HelperInstallation.claudeDesktopEntry, "desktop") }
                    Text("Add it to ~/Library/Application Support/Claude/claude_desktop_config.json under “mcpServers”, quit Claude Desktop (⌘Q) and start it again.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func setBack() {
        do { try HelperInstallation.setBack() } catch {
            message = String(localized: "The helper could not be installed: \(error.localizedDescription)")
        }
        helper = HelperInstallation.state
    }

    private var helperText: String {
        switch helper {
        case .current: HelperInstallation.displayPath
        case .missing: String(localized: "Not installed")
        case .outdated: String(localized: "Out of date")
        case .locked: String(localized: "Blocked by macOS")
        case .withoutSource: String(localized: "Not found in this app")
        }
    }

    private func installHelper() {
        do { try HelperInstallation.install() } catch {
            message = String(localized: "The helper could not be installed: \(error.localizedDescription)")
        }
        helper = HelperInstallation.state
    }

    private func copy(_ text: String, _ kind: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        copied = kind
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
    }

    /// Enters Dev Deck into `claude_desktop_config.json`: The person picks the file (or Claude's folder) themselves – the app
    /// lives in the sandbox and may not go there on its own. Other entries in the file are kept.
    private func wouldA() {
        installHelper()
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "\(MCPIntegration.homeDirectory())/Library/Application Support/Claude")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Add")
        panel.message = String(localized: "Choose claude_desktop_config.json or the “Claude” folder. Dev Deck only adds its own entry.")
        guard panel.runModal() == .OK, var url = panel.url else { return }
        var isFolder: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue {
            url = url.appending(path: "claude_desktop_config.json")
        }
        do {
            let new = try ClaudeDesktopConfiguration.withEntry(in: try? Data(contentsOf: url), command: HelperInstallation.target)
            try new.write(to: url)
            message = String(localized: "Added. Quit Claude Desktop (⌘Q) and start it again.")
            entered = Self.checkEntries()
            AccessibilityNotification.Announcement(String(localized: "Added")).post()
        } catch let error as ClaudeDesktopConfiguration.Failure {
            message = error.message
        } catch {
            message = String(localized: "Adding the entry failed: \(error.localizedDescription)")
        }
    }

    // MARK: Connection

    @ViewBuilder private var connection: some View {
        Section("Connection") {
            LabeledContent("Status") {
                if let port = integration.port {
                    Label("Ready, on this Mac only (port \(String(port)))", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Label("Does not start – see log", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
            Button("Check") { check() }
            ForEach(checkLines, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
        }
    }

    /// What may be missing is named individually by the check, instead of just saying "does not work".
    private func check() {
        helper = HelperInstallation.state
        var lines: [String] = []
        lines.append(helper == .current ? String(localized: "Helper: present and up to date") : helper == .locked ? String(localized: "Helper: blocked by macOS – run the command under “Allow”") : String(localized: "Helper: \(helperText) – install it above"))
        lines.append(integration.port != nil ? String(localized: "Connection: running") : String(localized: "Connection: not running – turn “Use the agent” off and on again"))
        lines.append(String(localized: "Restart Claude afterwards; it loads the tools when it starts."))
        checkLines = lines
    }
}
