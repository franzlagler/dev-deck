import DevDeckCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Einstellungen ▸ Agent: zuerst die Frage, ob man den Agenten überhaupt will. Erst dann Programm, Einrichtung und Rechte.
struct AgentEinstellungen: View {
    @AppStorage(Einstellung.agentErlaubt) private var erlaubt = false
    @AppStorage(Einstellung.agentRechte) private var rechte = AgentRechte.bearbeiten.rawValue
    @AppStorage(Einstellung.agentMarkierung) private var markierung = true
    @State private var anbindung = MCPAnbindung.shared
    @State private var kopiert: String?
    @State private var meldung: String?
    @State private var pruefung: [String] = []
    @State private var helfer = HelferInstallation.zustand
    @State private var bestaetigeZuruecksetzen = false
    @AppStorage(Einstellung.agentProgramme) private var standDaten = Data()
    @State private var offen: Set<AgentProgramm> = []
    @State private var eingetragen: Set<AgentProgramm> = Self.pruefeEintraege()

    private var stand: AgentProgrammStand { (try? AgentProgrammStand(daten: standDaten)) ?? AgentProgrammStand() }
    /// Eingerichtet heißt: Das Programm hat den Eintrag, oder es hat schon Werkzeuge aufgerufen.
    private func istEingerichtet(_ p: AgentProgramm) -> Bool { eingetragen.contains(p) || stand.gesehen(p) != nil }
    private var eingerichteteProgramme: [AgentProgramm] { AgentProgramm.allCases.filter(istEingerichtet) }
    private var verbunden: Bool { !eingerichteteProgramme.isEmpty }

    /// Liest die Konfigurationen von Claude Code und Claude Desktop (nur lesend) und sucht den Eintrag „dev-deck“.
    private static func pruefeEintraege() -> Set<AgentProgramm> {
        let heim = MCPAnbindung.heimverzeichnis()
        let dateien: [AgentProgramm: String] = [
            .claudeCode: "\(heim)/.claude.json",
            .claudeDesktop: "\(heim)/Library/Application Support/Claude/claude_desktop_config.json",
        ]
        return Set(dateien.compactMap { programm, pfad in
            guard let daten = FileManager.default.contents(atPath: pfad), ClaudeDesktopKonfiguration.hatEintrag(in: daten) else { return nil }
            return programm
        })
    }


    var body: some View {
        Form {
            Section {
                Toggle("Agent verwenden", isOn: $erlaubt)
                    .onChange(of: erlaubt) { _, neu in
                        if neu {
                            installiereHelfer()
                            anbindung.starte()
                        } else {
                            anbindung.stoppe()
                        }
                    }
            } footer: {
                Text(erlaubt
                     ? "Claude kommt über Claude Code oder Claude Desktop und liest und bearbeitet das vorderste Deck. Dev Deck selbst ruft keine KI auf."
                     : "Aus: Es läuft keine Verbindung, und kein Programm kommt an Dev Deck heran. Schalte es ein, wenn Claude mit deinen Decks arbeiten soll.")
            }

            if erlaubt {
                statuskopf
                einrichten
                Section {
                    Picker("Rechte", selection: $rechte) {
                        ForEach(AgentRechte.allCases, id: \.rawValue) { Text($0.name).tag($0.rawValue) }
                    }
                    if let stufe = AgentRechte(rawValue: rechte) {
                        Label(stufe.erklaerung, systemImage: "info.circle").font(.callout).foregroundStyle(.secondary)
                    }
                    Toggle("Fenster markieren, wenn Claude arbeitet", isOn: $markierung)
                } header: {
                    Text("Was Claude darf")
                } footer: {
                    Text("Löschen von Folien ist standardmäßig aus. Wer etwas nicht darf, bekommt eine Meldung und fragt dich.")
                }
                verbindung
            }
        }
        .formStyle(.grouped)
        .onAppear { helfer = HelferInstallation.zustand }
    }

    // MARK: Einrichten

    private var status: AgentEinrichtung.Status {
        let h: AgentEinrichtung.Helfer = switch helfer {
        case .aktuell: .bereit
        case .gesperrt: .gesperrt
        case .veraltet: .veraltet
        case .fehlt, .ohneQuelle: .fehlt
        }
        return AgentEinrichtung.status(helfer: h, anbindungLaeuft: anbindung.port != nil, verbunden: verbunden)
    }

    /// Ein Satz, wo es steht: Grün verbunden, Gelb noch etwas zu tun, Rot startet nicht.
    @ViewBuilder private var statuskopf: some View {
        let s = status
        let (symbol, farbe): (String, Color) = switch s {
        case .verbunden: ("checkmark.circle.fill", .green)
        case .bereitZumVerbinden: ("sparkles", .accentColor)
        case .anbindungLaeuftNicht: ("exclamationmark.triangle.fill", .red)
        case .gesperrt, .hilfsprogrammFehlt: ("lock.fill", .orange)
        }
        Section {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.title).foregroundStyle(farbe).accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(statusTitel(s)).font(.headline)
                    Text(statusText(s)).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
    }

    private func statusTitel(_ s: AgentEinrichtung.Status) -> String {
        guard s == .verbunden else { return s.titel }
        let programme = eingerichteteProgramme
        let namen = programme.map(\.name).formatted(.list(type: .and))
        return programme.count == 1 ? String(localized: "\(namen) ist verbunden") : String(localized: "\(namen) sind verbunden")
    }

    private func statusText(_ s: AgentEinrichtung.Status) -> String {
        guard s == .verbunden else { return s.erklaerung }
        let fehlend = AgentProgramm.allCases.filter { !istEingerichtet($0) }
        return fehlend.isEmpty ? s.erklaerung : String(localized: "\(fehlend.map(\.name).formatted(.list(type: .and))) fehlt noch.")
    }

    @ViewBuilder private var einrichten: some View {
        let gesperrt = helfer == .gesperrt
        let bereit = helfer == .aktuell
        Section {
            schritt(1, bereit || gesperrt ? "Verbindung installiert" : "Verbindung installieren", erledigt: bereit || gesperrt) {
                LabeledContent("Hilfsprogramm") {
                    Label(helferText, systemImage: bereit ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                        .foregroundStyle(bereit ? Color.green : Color.orange)
                }
                .help("Claude startet es von diesem festen Ort, nicht aus der App: So bleibt die Verbindung, wenn du die App verschiebst oder aktualisierst.")
                if helfer == .fehlt || helfer == .veraltet {
                    Button("Hilfsprogramm installieren") { installiereHelfer() }
                }
            }
            if gesperrt {
                schritt(2, "Freigeben", erledigt: false) {
                    Text("macOS hält die kopierte Datei zurück, weil sie aus der Sandbox der App stammt. Führe einmal im Terminal aus:")
                        .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    Text(HelferInstallation.freigabeBefehl).font(.callout.monospaced()).textSelection(.enabled)
                    HStack {
                        Button(kopiert == "freigabe" ? "Kopiert" : "Befehl kopieren") { kopiere(HelferInstallation.freigabeBefehl, "freigabe") }
                        Button("Erneut prüfen") { helfer = HelferInstallation.zustand }
                    }
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Label {
                    Text("Mit Claude verbinden").font(.headline)
                } icon: {
                    Image(systemName: "\(gesperrt ? 3 : 2).circle").foregroundStyle(.secondary)
                }
                kette(gesperrt: gesperrt)
                ForEach(AgentProgramm.allCases, id: \.self) { programmKarte($0) }
            }
            .padding(.vertical, 4)
            .disabled(gesperrt)
            .opacity(gesperrt ? 0.5 : 1)
            if bereit || gesperrt {
                Button("Zurücksetzen …", role: .destructive) { bestaetigeZuruecksetzen = true }
                    .help("Löscht ~/.devdeck und installiert das Hilfsprogramm neu.")
            }
        } header: {
            Text("Einrichten")
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            helfer = HelferInstallation.zustand
            eingetragen = Self.pruefeEintraege()
        }
        .confirmationDialog("Hilfsprogramm zurücksetzen?", isPresented: $bestaetigeZuruecksetzen) {
            Button("Zurücksetzen", role: .destructive) { setzeZurueck() }
        } message: {
            Text("Der Ordner ~/.devdeck wird gelöscht und neu angelegt. Einträge in Claude Code oder Claude Desktop bleiben bestehen.")
        }
    }

    /// Ein Schritt der Einrichtung mit Nummer; erledigte Schritte zeigen einen Haken.
    private func schritt<Inhalt: View>(_ nummer: Int, _ titel: LocalizedStringKey, erledigt: Bool, @ViewBuilder inhalt: () -> Inhalt) -> some View {
        let kopf = Label {
            Text(titel).font(.headline)
        } icon: {
            Image(systemName: erledigt ? "checkmark.circle.fill" : "\(nummer).circle")
                .foregroundStyle(erledigt ? Color.green : Color.secondary)
        }
        let koerper = inhalt()
        return Group {
            if erledigt {
                // Erledigte Schritte klappen zu; die Einzelheiten bleiben einen Klick entfernt.
                DisclosureGroup { VStack(alignment: .leading, spacing: 8) { koerper }.padding(.top, 4) } label: { kopf }
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    kopf
                    koerper
                }
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .contain)
    }

    // MARK: Programme

    /// Dev Deck → Verbindung → die beiden Programme, jedes mit eigenem Zustand.
    private func kette(gesperrt: Bool) -> some View {
        HStack(alignment: .center, spacing: 0) {
            knoten("sparkles.rectangle.stack", "Dev Deck", farbe: .green)
            linie
            knoten(gesperrt ? "lock.fill" : "powerplug.fill", "Verbindung", farbe: gesperrt ? .orange : .green)
            linie
            VStack(alignment: .leading, spacing: 8) {
                ForEach(AgentProgramm.allCases, id: \.self) { p in
                    knoten(p == .claudeCode ? "terminal" : "macwindow", p.name, farbe: istEingerichtet(p) ? .green : .secondary, waagerecht: true)
                }
            }
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Dev Deck, Verbindung, \(AgentProgramm.allCases.map { "\($0.name): " + (istEingerichtet($0) ? String(localized: "verbunden") : String(localized: "nicht eingerichtet")) }.joined(separator: ", "))"))
    }

    private var linie: some View {
        Rectangle().fill(.secondary.opacity(0.4)).frame(width: 24, height: 2)
    }

    private func knoten(_ symbol: String, _ titel: String, farbe: Color, waagerecht: Bool = false) -> some View {
        let kachel = Image(systemName: symbol)
            .font(.title3)
            .foregroundStyle(farbe)
            .frame(width: 36, height: 36)
            .background(farbe.opacity(0.14), in: RoundedRectangle(cornerRadius: 9))
        return Group {
            if waagerecht {
                HStack(spacing: 8) { kachel; Text(titel).font(.callout) }
            } else {
                VStack(spacing: 4) { kachel; Text(titel).font(.caption) }
            }
        }
    }

    private func programmKarte(_ p: AgentProgramm) -> some View {
        let ok = istEingerichtet(p)
        let aufgeklappt = Binding(
            get: { !ok || offen.contains(p) },
            set: { if $0 { offen.insert(p) } else { offen.remove(p) } }
        )
        return DisclosureGroup(isExpanded: aufgeklappt) {
            VStack(alignment: .leading, spacing: 8) { programmInhalt(p, ok: ok) }.padding(.top, 6)
        } label: {
            HStack {
                Image(systemName: ok ? "checkmark.circle.fill" : "circle.dashed").foregroundStyle(ok ? Color.green : Color.secondary)
                Text(p.name).font(.headline)
                Spacer()
                Text(zustandText(p, ok: ok)).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(10)
        .background(.quaternary.opacity(0.5), in: RoundedRectangle(cornerRadius: 10))
    }

    private func zustandText(_ p: AgentProgramm, ok: Bool) -> String {
        guard ok else { return String(localized: "noch nicht eingerichtet") }
        if let datum = stand.gesehen(p) {
            return String(localized: "zuletzt gesehen \(datum.formatted(.relative(presentation: .named)))")
        }
        return String(localized: "eingetragen")
    }

    @ViewBuilder private func programmInhalt(_ p: AgentProgramm, ok: Bool) -> some View {
        switch p {
        case .claudeCode:
            Text("Einmal im Terminal ausführen:").foregroundStyle(.secondary)
            Text(HelferInstallation.claudeCodeBefehl).font(.callout.monospaced()).textSelection(.enabled)
            Button(kopiert == "code" ? "Kopiert" : "Befehl kopieren") { kopiere(HelferInstallation.claudeCodeBefehl, "code") }
        case .claudeDesktop:
            Button("In Claude Desktop eintragen …") { traeteEin() }
            if let meldung {
                Text(meldung).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            DisclosureGroup("Eintrag selbst einfügen") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(HelferInstallation.claudeDesktopEintrag).font(.callout.monospaced()).textSelection(.enabled)
                    Button(kopiert == "desktop" ? "Kopiert" : "Eintrag kopieren") { kopiere(HelferInstallation.claudeDesktopEintrag, "desktop") }
                    Text("In ~/Library/Application Support/Claude/claude_desktop_config.json unter „mcpServers“ einfügen, Claude Desktop beenden (⌘Q) und neu starten.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }

    private func setzeZurueck() {
        do { try HelferInstallation.setzeZurueck() } catch {
            meldung = String(localized: "Das Hilfsprogramm ließ sich nicht installieren: \(error.localizedDescription)")
        }
        helfer = HelferInstallation.zustand
    }

    private var helferText: String {
        switch helfer {
        case .aktuell: HelferInstallation.anzeigePfad
        case .fehlt: String(localized: "Nicht installiert")
        case .veraltet: String(localized: "Veraltet")
        case .gesperrt: String(localized: "Von macOS gesperrt")
        case .ohneQuelle: String(localized: "In dieser App nicht gefunden")
        }
    }

    private func installiereHelfer() {
        do { try HelferInstallation.installiere() } catch {
            meldung = String(localized: "Das Hilfsprogramm ließ sich nicht installieren: \(error.localizedDescription)")
        }
        helfer = HelferInstallation.zustand
    }

    private func kopiere(_ text: String, _ art: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(text, forType: .string)
        kopiert = art
        AccessibilityNotification.Announcement(String(localized: "Kopiert")).post()
    }

    /// Trägt Dev Deck in `claude_desktop_config.json` ein: Die Person wählt die Datei (oder den Ordner von Claude) selbst – die App
    /// liegt in der Sandbox und darf nicht von sich aus dorthin. Andere Einträge der Datei bleiben.
    private func traeteEin() {
        installiereHelfer()
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "\(MCPAnbindung.heimverzeichnis())/Library/Application Support/Claude")
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = String(localized: "Eintragen")
        panel.message = String(localized: "Wähle claude_desktop_config.json oder den Ordner „Claude“. Dev Deck ergänzt nur seinen eigenen Eintrag.")
        guard panel.runModal() == .OK, var url = panel.url else { return }
        var istOrdner: ObjCBool = false
        if FileManager.default.fileExists(atPath: url.path, isDirectory: &istOrdner), istOrdner.boolValue {
            url = url.appending(path: "claude_desktop_config.json")
        }
        do {
            let neu = try ClaudeDesktopKonfiguration.mitEintrag(in: try? Data(contentsOf: url), befehl: HelferInstallation.ziel)
            try neu.write(to: url)
            meldung = String(localized: "Eingetragen. Beende Claude Desktop (⌘Q) und starte es neu.")
            eingetragen = Self.pruefeEintraege()
            AccessibilityNotification.Announcement(String(localized: "Eingetragen")).post()
        } catch let fehler as ClaudeDesktopKonfiguration.Fehler {
            meldung = fehler.meldung
        } catch {
            meldung = String(localized: "Das Eintragen schlug fehl: \(error.localizedDescription)")
        }
    }

    // MARK: Verbindung

    @ViewBuilder private var verbindung: some View {
        Section("Verbindung") {
            LabeledContent("Status") {
                if let port = anbindung.port {
                    Label("Bereit, nur auf diesem Mac (Port \(String(port)))", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                } else {
                    Label("Startet nicht – siehe Protokoll", systemImage: "exclamationmark.triangle.fill").foregroundStyle(.orange)
                }
            }
            Button("Prüfen") { pruefe() }
            ForEach(pruefung, id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
        }
    }

    /// Was fehlen kann, benennt die Prüfung einzeln, statt nur „geht nicht“ zu sagen.
    private func pruefe() {
        helfer = HelferInstallation.zustand
        var zeilen: [String] = []
        zeilen.append(helfer == .aktuell ? String(localized: "Hilfsprogramm: vorhanden und aktuell") : helfer == .gesperrt ? String(localized: "Hilfsprogramm: von macOS gesperrt – führe den Befehl unter „Freigeben“ aus") : String(localized: "Hilfsprogramm: \(helferText) – installiere es oben"))
        zeilen.append(anbindung.port != nil ? String(localized: "Anbindung: läuft") : String(localized: "Anbindung: läuft nicht – schalte „Agent verwenden“ aus und wieder ein"))
        zeilen.append(String(localized: "Starte Claude danach neu; es lädt die Werkzeuge beim Start."))
        pruefung = zeilen
    }
}
