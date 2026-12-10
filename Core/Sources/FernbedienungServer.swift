import Foundation
import Network

/// Liefert die Fernbedienung im lokalen Netz aus (ADR 0020): reines HTTP/1.1 über Network.framework.
/// Lauscht nur, verbindet sich nie selbst. Läuft nur während eines Vortrags; `beende()` schließt alles.
public final class FernbedienungServer: @unchecked Sendable {
    public typealias BefehlAusfuehren = @Sendable (Fernbedienung.Befehl) -> Void

    private let warteschlange = DispatchQueue(label: "com.example.devdeck.fernbedienung")
    private let listener: NWListener
    private let befehl: BefehlAusfuehren
    // Alles Folgende nur auf `warteschlange`.
    private var kopplung: Fernbedienung.Kopplung
    private var zustand: Fernbedienung.Zustand?
    private var stroeme: [ObjectIdentifier: NWConnection] = [:]
    private var lebenszeichen: DispatchSourceTimer?
    private var gestartet: CheckedContinuation<UInt16?, Never>?
    /// Meldet die Zahl verbundener Geräte (auf beliebigem Thread).
    public var geraeteGeaendert: (@Sendable (Int) -> Void)?

    public init(kopplung: Fernbedienung.Kopplung, befehl: @escaping BefehlAusfuehren) throws {
        let parameter = NWParameters.tcp
        parameter.allowLocalEndpointReuse = true
        listener = try NWListener(using: parameter)
        self.kopplung = kopplung
        self.befehl = befehl
    }

    /// Startet den Server; liefert den Port oder `nil`, wenn das Lauschen scheitert.
    public func starte() async -> UInt16? {
        await withCheckedContinuation { (fortsetzung: CheckedContinuation<UInt16?, Never>) in
            gestartet = fortsetzung
            listener.stateUpdateHandler = { [weak self] status in
                guard let self, let fortsetzung = self.gestartet else { return }
                switch status {
                case .ready: self.gestartet = nil; fortsetzung.resume(returning: self.listener.port?.rawValue)
                case .failed, .cancelled: self.gestartet = nil; fortsetzung.resume(returning: nil)
                default: break
                }
            }
            listener.newConnectionHandler = { [weak self] verbindung in self?.nimmAn(verbindung) }
            listener.start(queue: warteschlange)
            let timer = DispatchSource.makeTimerSource(queue: warteschlange)
            timer.schedule(deadline: .now() + 15, repeating: 15)
            timer.setEventHandler { [weak self] in self?.sendeAnAlle(Fernbedienung.lebenszeichen) }
            timer.resume()
            lebenszeichen = timer
        }
    }

    /// Neuer Stand des Vortrags: geht sofort an alle verbundenen Geräte.
    public func melde(_ neu: Fernbedienung.Zustand) {
        warteschlange.async {
            guard neu != self.zustand else { return }
            self.zustand = neu
            self.sendeAnAlle(Fernbedienung.ereignis(neu))
        }
    }

    public var geraete: Int { warteschlange.sync { stroeme.count } }

    public func beende() {
        warteschlange.async {
            self.lebenszeichen?.cancel()
            self.lebenszeichen = nil
            self.listener.cancel()
            self.stroeme.values.forEach { $0.cancel() }
            self.stroeme = [:]
            self.geraeteGeaendert?(0)
        }
    }

    // MARK: Verbindungen

    private func nimmAn(_ verbindung: NWConnection) {
        verbindung.start(queue: warteschlange)
        empfange(verbindung, puffer: Data())
    }

    private func empfange(_ verbindung: NWConnection, puffer: Data) {
        verbindung.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] daten, _, ende, fehler in
            guard let self else { return }
            var puffer = puffer
            if let daten { puffer.append(daten) }
            switch HTTPAnfrage.lies(puffer) {
            case .fertig(let anfrage, _): self.bearbeite(anfrage, verbindung)
            case .ungueltig: self.antworte(HTTPAntwort(status: 400), verbindung)
            case .unvollstaendig:
                if ende || fehler != nil { verbindung.cancel() } else { self.empfange(verbindung, puffer: puffer) }
            }
        }
    }

    private func bearbeite(_ anfrage: HTTPAnfrage, _ verbindung: NWConnection) {
        let text = { (s: String, typ: String) in HTTPAntwort(status: 200, typ: typ, inhalt: Data(s.utf8)) }
        switch Fernbedienung.route(anfrage, kopplung: &kopplung) {
        case .seite: antworte(text(Fernbedienung.seite, "text/html; charset=utf-8"), verbindung)
        case .skript: antworte(text(Fernbedienung.skript, "text/javascript; charset=utf-8"), verbindung)
        case .stil: antworte(text(Fernbedienung.stil, "text/css; charset=utf-8"), verbindung)
        case .koppeln(let token):
            if let token {
                let json = (try? JSONSerialization.data(withJSONObject: ["token": token])) ?? Data()
                antworte(HTTPAntwort(status: 200, typ: "application/json", inhalt: json), verbindung)
            } else {
                antworte(HTTPAntwort(status: 403), verbindung)
            }
        case .gesperrt: antworte(HTTPAntwort(status: 429), verbindung)
        case .zustand:
            if let zustand {
                antworte(HTTPAntwort(status: 200, typ: "application/json", inhalt: Fernbedienung.json(zustand)), verbindung)
            } else {
                antworte(HTTPAntwort(status: 503), verbindung)
            }
        case .ereignisse: oeffneStrom(verbindung)
        case .befehl(.beenden):
            // Erst antworten, dann beenden: Beim Beenden schließt der Server alle Verbindungen, auch diese.
            antworte(HTTPAntwort(status: 204), verbindung, danach: { [befehl] in befehl(.beenden) })
        case .befehl(let b):
            befehl(b)
            antworte(HTTPAntwort(status: 204), verbindung)
        case .verboten: antworte(HTTPAntwort(status: 403), verbindung)
        case .nichtGefunden: antworte(HTTPAntwort(status: 404), verbindung)
        case .falscheMethode: antworte(HTTPAntwort(status: 405), verbindung)
        }
    }

    private func antworte(_ antwort: HTTPAntwort, _ verbindung: NWConnection, danach: (@Sendable () -> Void)? = nil) {
        verbindung.send(content: antwort.daten, contentContext: .finalMessage, isComplete: true,
                        completion: .contentProcessed { _ in
                            verbindung.cancel()
                            danach?()
                        })
    }

    /// Server-Sent Events: Kopf, dann sofort der aktuelle Stand, danach jede Änderung.
    private func oeffneStrom(_ verbindung: NWConnection) {
        let id = ObjectIdentifier(verbindung)
        stroeme[id] = verbindung
        geraeteGeaendert?(stroeme.count)
        verbindung.stateUpdateHandler = { [weak self] status in
            switch status {
            case .failed, .cancelled:
                guard let self, self.stroeme.removeValue(forKey: id) != nil else { return }
                self.geraeteGeaendert?(self.stroeme.count)
            default: break
            }
        }
        var start = HTTPAntwort.ereignisstromKopf
        if let zustand { start += Fernbedienung.ereignis(zustand) }
        verbindung.send(content: start, completion: .contentProcessed { _ in })
        // Trennt die Seite, endet der Empfang; dann wird die Verbindung geschlossen.
        verbindung.receive(minimumIncompleteLength: 1, maximumLength: 1024) { _, _, _, _ in verbindung.cancel() }
    }

    private func sendeAnAlle(_ daten: Data) {
        for verbindung in stroeme.values {
            verbindung.send(content: daten, completion: .contentProcessed { fehler in
                if fehler != nil { verbindung.cancel() }
            })
        }
    }
}
