import DevDeckCore
import AppKit
import CoreImage.CIFilterBuiltins
import Darwin
import Observation
import OSLog
import SwiftUI

private let protokoll = Logger(subsystem: "com.example.devdeck", category: "Fernbedienung")

/// PIN der Fernbedienung (ADR 0020): von der App erzeugt, in den Einstellungen sichtbar und neu erzeugbar.
enum FernbedienungsPIN {
    /// Die gespeicherte PIN; fehlt sie oder ist sie ungültig, wird eine neue erzeugt und gespeichert.
    static var aktuell: String {
        if let pin = UserDefaults.standard.string(forKey: Einstellung.fernbedienungPIN), Fernbedienung.pinGueltig(pin) { return pin }
        return erneuere()
    }

    @discardableResult
    static func erneuere() -> String {
        let pin = Fernbedienung.neuePIN()
        UserDefaults.standard.set(pin, forKey: Einstellung.fernbedienungPIN)
        return pin
    }
}

/// Die Fernbedienung eines laufenden Vortrags: Server, Adresse fürs iPhone und verbundene Geräte.
@MainActor
@Observable
final class FernbedienungAnbindung {
    /// Adresse, die der QR-Code enthält; `nil`, solange der Server startet oder wenn es kein lokales Netz gibt.
    private(set) var adresse: URL?
    private(set) var geraete = 0
    private(set) var nichtVerfuegbar = false
    /// Die PIN dieses Vortrags – steht unter dem QR-Code, bis ein Gerät verbunden ist.
    private(set) var pin = ""

    @ObservationIgnored private var server: FernbedienungServer?
    @ObservationIgnored private let ausfuehren: (Fernbedienung.Befehl) -> Void

    init(ausfuehren: @escaping (Fernbedienung.Befehl) -> Void) {
        self.ausfuehren = ausfuehren
    }

    func starte(pin: String) {
        self.pin = pin
        do {
            let server = try FernbedienungServer(
                kopplung: Fernbedienung.Kopplung(pin: pin),
                befehl: { [weak self] befehl in Task { @MainActor in self?.ausfuehren(befehl) } })
            server.geraeteGeaendert = { [weak self] anzahl in
                Task { @MainActor in
                    guard let self, anzahl != self.geraete else { return }
                    let vorher = self.geraete
                    self.geraete = anzahl
                    if anzahl > vorher {
                        AccessibilityNotification.Announcement(String(localized: "iPhone verbunden")).post()
                    }
                }
            }
            self.server = server
            Task {
                let port = await server.starte()
                guard let port, let ip = Self.lokaleAdresse() else {
                    protokoll.error("Fernbedienung nicht verfügbar (Port \(port.map(String.init) ?? "–"), kein lokales Netz?)")
                    nichtVerfuegbar = true
                    return
                }
                adresse = URL(string: "http://\(ip):\(port)/")
                protokoll.notice("Fernbedienung bereit auf Port \(port)")
            }
        } catch {
            protokoll.error("Fernbedienung konnte nicht starten: \(String(describing: error), privacy: .public)")
            nichtVerfuegbar = true
        }
    }

    func melde(_ zustand: Fernbedienung.Zustand) { server?.melde(zustand) }


    func beende() {
        server?.beende()
        server = nil
    }

    /// IPv4-Adresse im lokalen Netz: WLAN oder Ethernet (en…), auch im persönlichen Hotspot des iPhones.
    static func lokaleAdresse() -> String? {
        var liste: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&liste) == 0, let erste = liste else { return nil }
        defer { freeifaddrs(liste) }
        var kandidaten: [(name: String, ip: String)] = []
        for eintrag in sequence(first: erste, next: { $0.pointee.ifa_next }) {
            let e = eintrag.pointee
            let flags = Int32(e.ifa_flags)
            guard let adresse = e.ifa_addr, adresse.pointee.sa_family == UInt8(AF_INET),
                  flags & IFF_UP != 0, flags & IFF_RUNNING != 0, flags & IFF_LOOPBACK == 0 else { continue }
            var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            guard getnameinfo(adresse, socklen_t(adresse.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 else { continue }
            let ip = String(decoding: host.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }, as: UTF8.self)
            guard !ip.hasPrefix("169.254.") else { continue }
            kandidaten.append((String(cString: e.ifa_name), ip))
        }
        return (kandidaten.first { $0.name.hasPrefix("en") } ?? kandidaten.first)?.ip
    }

    /// QR-Code als Bild, scharf vergrößert.
    static func qrCode(_ text: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let bild = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)) else { return nil }
        let darstellung = NSCIImageRep(ciImage: bild)
        let ergebnis = NSImage(size: darstellung.size)
        ergebnis.addRepresentation(darstellung)
        return ergebnis
    }
}

/// In der Presenter-Ansicht: QR-Code und Adresse, bis ein Gerät verbunden ist; danach nur noch der Status.
struct FernbedienungHinweis: View {
    let anbindung: FernbedienungAnbindung

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("iPhone als Fernbedienung").font(.headline).foregroundStyle(.secondary)
            if anbindung.nichtVerfuegbar {
                Label("Nicht verfügbar – der Mac ist in keinem lokalen Netz.", systemImage: "wifi.slash")
                    .foregroundStyle(.orange)
            } else if let adresse = anbindung.adresse {
                if anbindung.geraete > 0 {
                    Label(anbindung.geraete == 1 ? String(localized: "iPhone verbunden")
                          : String(localized: "\(anbindung.geraete) Geräte verbunden"), systemImage: "iphone")
                        .foregroundStyle(.green)
                } else if let qr = FernbedienungAnbindung.qrCode(adresse.absoluteString) {
                    Image(nsImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 150, height: 150)
                        .padding(8)
                        .background(.white, in: .rect(cornerRadius: 6))
                        .accessibilityLabel("QR-Code mit der Adresse der Fernbedienung")
                    Text("Mit der Kamera scannen, dann die PIN eingeben.")
                        .font(.callout).foregroundStyle(.secondary)
                    // Nur solange kein Gerät verbunden ist: Bei einem Bildschirm kann diese Ansicht auf dem Beamer landen.
                    HStack(alignment: .firstTextBaseline) {
                        Text("PIN").font(.headline).foregroundStyle(.secondary)
                        Text(anbindung.pin).font(.title.monospacedDigit().bold())
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("PIN \(anbindung.pin.map(String.init).joined(separator: " "))")
                }
                Text(adresse.absoluteString)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .accessibilityLabel("Adresse: \(adresse.absoluteString)")
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(width: 220, alignment: .leading)
    }
}
