import Darwin
import Foundation

// Zeilenbasierte Verbindung zwischen `devdeck-mcp` und der App (ADR 0005).
//
// Die App lauscht nur auf 127.0.0.1 an einem zufälligen Port. Port und ein zufälliges Geheimnis
// stehen in ~/.devdeck/verbindung.json (nur für den Benutzer lesbar). Die erste Zeile jeder
// Verbindung muss das Geheimnis sein, sonst wird sie getrennt. Danach: eine Anfrage pro Zeile,
// auf jede folgt genau eine Antwortzeile.

public enum SocketFehler: Error, Equatable {
    case anlegen(Int32)
    case binden(Int32)
    case lauschen(Int32)
    case keineVerbindung
    case abgewiesen
    case getrennt
}

/// Wo der Client die laufende App findet.
public struct Verbindungsdaten: Codable, Equatable, Sendable {
    public let port: UInt16
    public let geheimnis: String

    public init(port: UInt16, geheimnis: String) {
        self.port = port
        self.geheimnis = geheimnis
    }

    public static func lies(aus pfad: String) -> Verbindungsdaten? {
        FileManager.default.contents(atPath: pfad).flatMap { try? JSONDecoder().decode(Self.self, from: $0) }
    }

    /// Schreibt die Datei atomar und nur für den Benutzer lesbar.
    public func schreibe(nach pfad: String) throws {
        let temp = pfad + ".tmp"
        let daten = try JSONEncoder().encode(self)
        guard FileManager.default.createFile(atPath: temp, contents: daten, attributes: [.posixPermissions: 0o600]) else {
            throw SocketFehler.anlegen(errno)
        }
        guard rename(temp, pfad) == 0 else { throw SocketFehler.anlegen(errno) }
    }

    public static func neuesGeheimnis() -> String {
        var bytes = [UInt8](repeating: 0, count: 32)
        _ = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        return bytes.map { String(format: "%02x", $0) }.joined()
    }
}

/// Lauscht auf 127.0.0.1 und beantwortet jede Zeile angemeldeter Verbindungen über `bearbeite`.
public final class SocketServer: @unchecked Sendable {
    public typealias Bearbeiter = @Sendable (String) async -> String

    public let port: UInt16
    private let fd: Int32
    private let geheimnis: String
    private let bearbeite: Bearbeiter
    private let sperre = NSLock()
    private var beendet = false

    public init(geheimnis: String, bearbeite: @escaping Bearbeiter) throws {
        self.geheimnis = geheimnis
        self.bearbeite = bearbeite

        let sock = socket(AF_INET, SOCK_STREAM, 0)
        guard sock >= 0 else { throw SocketFehler.anlegen(errno) }
        var an: Int32 = 1
        setsockopt(sock, SOL_SOCKET, SO_REUSEADDR, &an, socklen_t(MemoryLayout<Int32>.size))

        var adresse = Self.loopback(port: 0)
        let ergebnis = withUnsafePointer(to: &adresse) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(sock, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard ergebnis == 0 else {
            let fehler = errno
            close(sock)
            throw SocketFehler.binden(fehler)
        }
        guard listen(sock, 8) == 0 else {
            let fehler = errno
            close(sock)
            throw SocketFehler.lauschen(fehler)
        }

        var gebunden = sockaddr_in()
        var laenge = socklen_t(MemoryLayout<sockaddr_in>.size)
        _ = withUnsafeMutablePointer(to: &gebunden) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(sock, $0, &laenge) }
        }
        fd = sock
        port = UInt16(bigEndian: gebunden.sin_port)

        let thread = Thread { [weak self] in self?.nimmAn() }
        thread.name = "devdeck.verbindung"
        thread.start()
    }

    deinit { beende() }

    public func beende() {
        sperre.lock()
        defer { sperre.unlock() }
        guard !beendet else { return }
        beendet = true
        shutdown(fd, SHUT_RDWR)
        close(fd)
    }

    private var istBeendet: Bool {
        sperre.lock()
        defer { sperre.unlock() }
        return beendet
    }

    private func nimmAn() {
        while !istBeendet {
            let verbindung = accept(fd, nil, nil)
            guard verbindung >= 0 else {
                if errno == EINTR { continue }
                return
            }
            let thread = Thread { [bearbeite, geheimnis] in Self.bediene(verbindung, geheimnis, bearbeite) }
            thread.start()
        }
    }

    private static func bediene(_ verbindung: Int32, _ geheimnis: String, _ bearbeite: @escaping Bearbeiter) {
        defer { close(verbindung) }
        var leser = ZeilenLeser(fd: verbindung)
        // Anmeldung: erste Zeile muss das Geheimnis sein.
        guard let anmeldung = leser.naechsteZeile(), gleich(anmeldung, geheimnis),
              schreibe("ok", an: verbindung) else { return }

        while let zeile = leser.naechsteZeile() {
            let semaphor = DispatchSemaphore(value: 0)
            let antwort = Kasten<String>()
            Task {
                antwort.wert = await bearbeite(zeile)
                semaphor.signal()
            }
            semaphor.wait()
            guard schreibe(antwort.wert ?? "", an: verbindung) else { return }
        }
    }

    /// Vergleich in konstanter Zeit.
    private static func gleich(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        return zip(x, y).reduce(UInt8(0)) { $0 | ($1.0 ^ $1.1) } == 0
    }

    static func loopback(port: UInt16) -> sockaddr_in {
        var adresse = sockaddr_in()
        adresse.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        adresse.sin_family = sa_family_t(AF_INET)
        adresse.sin_port = port.bigEndian
        adresse.sin_addr = in_addr(s_addr: inet_addr("127.0.0.1"))
        return adresse
    }
}

/// Verbindet sich mit der App und schickt Anfragen nacheinander.
public final class SocketClient: @unchecked Sendable {
    private let verbindungsdaten: () -> Verbindungsdaten?
    private var fd: Int32 = -1
    private var leser: ZeilenLeser?

    /// - Parameter verbindungsdaten: wird bei jedem (Neu-)Verbinden gelesen, z. B. aus der Verbindungsdatei.
    public init(verbindungsdaten: @escaping () -> Verbindungsdaten?) {
        self.verbindungsdaten = verbindungsdaten
    }

    deinit { if fd >= 0 { close(fd) } }

    /// Schickt eine Zeile und wartet auf die Antwortzeile. Verbindet bei Bedarf (neu).
    public func sende(_ zeile: String) throws -> String {
        if fd < 0 { try verbinde() }
        if schreibe(zeile, an: fd), let antwort = leser?.naechsteZeile() {
            return antwort
        }
        // Verbindung war veraltet (z. B. App neu gestartet): einmal neu verbinden.
        trenne()
        try verbinde()
        guard schreibe(zeile, an: fd), let antwort = leser?.naechsteZeile() else {
            trenne()
            throw SocketFehler.getrennt
        }
        return antwort
    }

    private func verbinde() throws {
        guard let daten = verbindungsdaten() else { throw SocketFehler.keineVerbindung }
        let neu = socket(AF_INET, SOCK_STREAM, 0)
        guard neu >= 0 else { throw SocketFehler.anlegen(errno) }
        var an: Int32 = 1
        setsockopt(neu, SOL_SOCKET, SO_NOSIGPIPE, &an, socklen_t(MemoryLayout<Int32>.size))
        var adresse = SocketServer.loopback(port: daten.port)
        let ergebnis = withUnsafePointer(to: &adresse) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                connect(neu, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard ergebnis == 0 else {
            close(neu)
            throw SocketFehler.keineVerbindung
        }
        var neuerLeser = ZeilenLeser(fd: neu)
        guard schreibe(daten.geheimnis, an: neu), neuerLeser.naechsteZeile() == "ok" else {
            close(neu)
            throw SocketFehler.abgewiesen
        }
        fd = neu
        leser = neuerLeser
    }

    private func trenne() {
        if fd >= 0 { close(fd) }
        fd = -1
        leser = nil
    }
}

// MARK: - Hilfen

/// Schreibt eine Zeile vollständig; `false`, wenn die Gegenseite weg ist.
private func schreibe(_ zeile: String, an fd: Int32) -> Bool {
    var an: Int32 = 1
    setsockopt(fd, SOL_SOCKET, SO_NOSIGPIPE, &an, socklen_t(MemoryLayout<Int32>.size))
    let daten = Array((zeile.replacingOccurrences(of: "\n", with: " ") + "\n").utf8)
    var gesendet = 0
    while gesendet < daten.count {
        let n = daten[gesendet...].withUnsafeBytes { write(fd, $0.baseAddress, $0.count) }
        if n < 0 && errno == EINTR { continue }
        guard n > 0 else { return false }
        gesendet += n
    }
    return true
}

/// Liest zeilenweise von einem Dateideskriptor.
struct ZeilenLeser {
    let fd: Int32
    private var puffer: [UInt8] = []

    init(fd: Int32) { self.fd = fd }

    mutating func naechsteZeile() -> String? {
        var block = [UInt8](repeating: 0, count: 64 * 1024)
        while true {
            if let ende = puffer.firstIndex(of: UInt8(ascii: "\n")) {
                let zeile = String(decoding: puffer[..<ende], as: UTF8.self)
                puffer.removeSubrange(...ende)
                return zeile
            }
            let n = block.withUnsafeMutableBytes { read(fd, $0.baseAddress, $0.count) }
            if n < 0 && errno == EINTR { continue }
            guard n > 0 else { return nil }
            puffer.append(contentsOf: block[..<n])
        }
    }
}

private final class Kasten<T>: @unchecked Sendable {
    var wert: T?
}
