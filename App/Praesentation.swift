import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Vortragsmodus: Folie im Vollbild für das Publikum, Presenter-Ansicht für den Vortragenden.
/// Zwei Bildschirme: Folie extern, Presenter-Ansicht auf dem Mac. Ein Bildschirm: P wechselt die Ansicht.
@MainActor
@Observable
final class Praesentation {
    private(set) static var aktiv: Praesentation?

    private(set) var vortrag: Vortrag
    var schwarz = false
    /// Taste V: Video der aktuellen Folie im Publikumsbild starten oder anhalten (ADR 0014).
    var videoBefehl = VideoBefehl()
    /// Nur bei einem Bildschirm: zeigt das Fenster die Presenter-Ansicht statt der Folie?
    var zeigtPresenter = false
    let beginn = Date()
    /// Getippte Ziffern für „Zahl + Enter“.
    var sprungEingabe = ""
    /// iPhone als Fernbedienung (ADR 0020); nur, wenn in den Einstellungen eingeschaltet und eine PIN festgelegt ist.
    private(set) var fernbedienung: FernbedienungAnbindung?

    @ObservationIgnored private let deckLesen: () -> Deck
    @ObservationIgnored private var fenster: [VortragsFenster] = []
    @ObservationIgnored private var tastenBeobachter: Any?
    @ObservationIgnored private var getauscht = false

    var zweiBildschirme: Bool { NSScreen.screens.count > 1 }

    private init(deck: @escaping () -> Deck, abFolie: Int) {
        deckLesen = deck
        vortrag = Vortrag(deck: deck())
        vortrag.springe(zuFolie: abFolie)
    }

    static func starte(deck: @escaping () -> Deck, abFolie: Int) {
        aktiv?.beende()
        let p = Praesentation(deck: deck, abFolie: abFolie)
        aktiv = p
        // Publikum ausdrücklich auf dem Hauptbildschirm gewünscht: Rollen von Anfang an tauschen (S tauscht weiter).
        if let gewuenscht = gewuenschterBildschirm, gewuenscht == (NSScreen.main ?? NSScreen.screens[0]) {
            p.getauscht = true
        }
        p.oeffneFenster()
        p.tastenBeobachter = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak p] ereignis in
            guard let p, p.verarbeite(ereignis) else { return ereignis }
            return nil
        }
        NSApp.presentationOptions = [.hideDock, .hideMenuBar]
        p.starteFernbedienung()
        p.sage()
    }

    func beende() {
        fernbedienung?.beende()
        fernbedienung = nil
        if let tastenBeobachter { NSEvent.removeMonitor(tastenBeobachter) }
        tastenBeobachter = nil
        fenster.forEach { $0.orderOut(nil); $0.close() }
        fenster = []
        NSApp.presentationOptions = []
        if Self.aktiv === self { Self.aktiv = nil }
        AccessibilityNotification.Announcement(String(localized: "Vortrag beendet")).post()
    }

    // MARK: Fenster

    /// Bildschirm aus der Einstellung „Folie fürs Publikum auf“, sofern angeschlossen.
    private static var gewuenschterBildschirm: NSScreen? {
        let name = UserDefaults.standard.string(forKey: Einstellung.publikumBildschirm) ?? ""
        return name.isEmpty ? nil : NSScreen.screens.first { $0.localizedName == name }
    }

    private func oeffneFenster() {
        fenster.forEach { $0.close() }
        fenster = []
        let haupt = NSScreen.main ?? NSScreen.screens[0]
        if zweiBildschirme {
            // Einstellung „Folie fürs Publikum auf“ (ein externer Bildschirm); sonst der erste externe.
            let extern = Self.gewuenschterBildschirm.flatMap { $0 == haupt ? nil : $0 }
                ?? NSScreen.screens.first { $0 != haupt } ?? haupt
            let (publikumSchirm, presenterSchirm) = getauscht ? (haupt, extern) : (extern, haupt)
            fenster.append(VortragsFenster(bildschirm: publikumSchirm, inhalt: PublikumAnsicht(praesentation: self)))
            fenster.append(VortragsFenster(bildschirm: presenterSchirm, inhalt: PresenterAnsicht(praesentation: self)))
        } else {
            fenster.append(VortragsFenster(bildschirm: haupt, inhalt: EinzelAnsicht(praesentation: self)))
        }
        fenster.forEach { $0.orderFrontRegardless() }
        fenster.last?.makeKey()
        NSApp.activate()
    }

    // MARK: Steuerung

    /// Übernimmt mögliche Änderungen am Deck (z. B. durch den Agent) vor jeder Navigation.
    private func navigiere(_ aktion: (inout Vortrag) -> Void) {
        vortrag.aktualisiere(deckLesen())
        aktion(&vortrag)
        schwarz = false
        videoBefehl = VideoBefehl()
        sage()
        meldeFernbedienung()
    }

    private func schalteSchwarz() {
        schwarz.toggle()
        AccessibilityNotification.Announcement(schwarz ? String(localized: "Bildschirm schwarz") : String(localized: "Folie wieder sichtbar")).post()
    }

    // MARK: Fernbedienung (ADR 0020)

    private func starteFernbedienung() {
        guard UserDefaults.standard.bool(forKey: Einstellung.fernbedienungErlaubt) else { return }
        let anbindung = FernbedienungAnbindung { [weak self] befehl in
            guard let self, Self.aktiv === self else { return }
            switch befehl {
            case .weiter: self.navigiere { $0.weiter() }
            case .zurueck: self.navigiere { $0.zurueck() }
            case .beenden: self.beende()
            }
        }
        fernbedienung = anbindung
        anbindung.starte(pin: FernbedienungsPIN.aktuell)
        meldeFernbedienung()
    }

    private func meldeFernbedienung() {
        fernbedienung?.melde(Fernbedienung.Zustand(vortrag: vortrag, beginn: beginn,
                                                   zielzeitMinuten: UserDefaults.standard.integer(forKey: Einstellung.zielzeitMinuten)))
    }

    private func sage() {
        AccessibilityNotification.Announcement(vortrag.ansage).post()
    }

    /// Verarbeitet eine Taste; `true`, wenn sie zum Vortrag gehört.
    private func verarbeite(_ ereignis: NSEvent) -> Bool {
        let zeichen = ereignis.charactersIgnoringModifiers?.lowercased() ?? ""
        switch ereignis.keyCode {
        case 124, 121, 49: navigiere { $0.weiter() }               // →, Bild ↓, Leertaste
        case 123, 116: navigiere { $0.zurueck() }                  // ←, Bild ↑
        case 115: navigiere { $0.erste() }                          // Pos1
        case 119: navigiere { $0.letzte() }                         // Ende
        case 53: beende()                                           // Esc
        case 36, 76:                                                // Enter
            if let nummer = Int(sprungEingabe) { navigiere { $0.springe(zuFolie: nummer) } }
            sprungEingabe = ""
        default:
            if let ziffer = zeichen.first, ziffer.isNumber {
                sprungEingabe.append(ziffer)
            } else if zeichen == "b" {
                schalteSchwarz()
            } else if zeichen == "v" {
                videoBefehl = VideoBefehl(nummer: videoBefehl.nummer + 1, abspielen: !videoBefehl.abspielen)
                AccessibilityNotification.Announcement(videoBefehl.abspielen ? String(localized: "Video läuft") : String(localized: "Video angehalten")).post()
            } else if zeichen == "p", !zweiBildschirme {
                zeigtPresenter.toggle()
            } else if zeichen == "s", zweiBildschirme {
                getauscht.toggle()
                oeffneFenster()
            } else {
                return false
            }
        }
        return true
    }

    // MARK: Darstellung

    /// Der Schritt der Code-Hervorhebung einer Folie; `nil` ohne Schritt.
    func hervorhebung(fuer index: Int, schritt: Int?) -> CodeSchritte.Schritt? {
        let deck = vortrag.deck
        guard let schritt, schritt >= 1, deck.slides.indices.contains(index) else { return nil }
        let alle = CodeSchritte.schritte(in: deck.slides[index])
        return schritt <= alle.count ? alle[schritt - 1] : nil
    }

    func dokument(fuer index: Int, schritt: Int?) -> String? {
        let deck = vortrag.deck
        guard deck.slides.indices.contains(index) else { return nil }
        return FolienGeruest.dokument(fuer: deck.slides[index], in: deck, schritt: schritt)
    }
}

/// Randloses Fenster über einen ganzen Bildschirm, das Tasten annehmen kann.
final class VortragsFenster: NSWindow {
    init<Inhalt: View>(bildschirm: NSScreen, inhalt: Inhalt) {
        super.init(contentRect: bildschirm.frame, styleMask: [.borderless], backing: .buffered, defer: false)
        setFrame(bildschirm.frame, display: true)
        backgroundColor = .black
        isReleasedWhenClosed = false
        collectionBehavior = [.fullScreenAuxiliary, .canJoinAllSpaces]
        contentView = NSHostingView(rootView: inhalt)
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }
}

// MARK: - Ansichten

/// Die Folie für das Publikum: schwarz umrandet, Mauszeiger ausgeblendet.
struct PublikumAnsicht: View {
    let praesentation: Praesentation

    var body: some View {
        ZStack {
            Color.black
            if let html = praesentation.dokument(fuer: praesentation.vortrag.folie, schritt: nil) {
                SlideVorschau(html: html, medien: praesentation.vortrag.deck.medienFuerAnzeige, videoBefehl: praesentation.videoBefehl,
                              hervorhebung: praesentation.hervorhebung(fuer: praesentation.vortrag.folie, schritt: schrittOderNil))
                    .aspectRatio(CGFloat(FolienGeruest.breite) / CGFloat(FolienGeruest.hoehe), contentMode: .fit)
            }
            if praesentation.schwarz { Color.black }
        }
        .ignoresSafeArea()
        .onAppear { NSCursor.setHiddenUntilMouseMoves(true) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(praesentation.schwarz ? String(localized: "Bildschirm schwarz") : praesentation.vortrag.ansage)
    }

    private var schrittOderNil: Int? { praesentation.vortrag.schritt == 0 ? nil : praesentation.vortrag.schritt }
}

/// Ein Bildschirm: Folie oder Presenter-Ansicht, umschaltbar mit P.
struct EinzelAnsicht: View {
    let praesentation: Praesentation

    var body: some View {
        if praesentation.zeigtPresenter {
            PresenterAnsicht(praesentation: praesentation)
        } else {
            PublikumAnsicht(praesentation: praesentation)
        }
    }
}

/// Für den Vortragenden: aktuelle und nächste Folie, Notizen, Zeit und Position.
struct PresenterAnsicht: View {
    let praesentation: Praesentation
    @AppStorage(Einstellung.zielzeitMinuten) private var zielzeit = 0
    @AppStorage(Einstellung.praesentierenUhr) private var uhr = true
    @AppStorage(Einstellung.notizenSchriftgroesse) private var notizenGroesse = 28.0

    private var vortrag: Vortrag { praesentation.vortrag }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Aktuell").font(.headline).foregroundStyle(.secondary)
                    folie(vortrag.folie, schritt: vortrag.schritt == 0 ? nil : vortrag.schritt)
                }
                .frame(maxWidth: .infinity)

                VStack(alignment: .leading, spacing: 12) {
                    Text("Als Nächstes").font(.headline).foregroundStyle(.secondary)
                    if let naechste = vortrag.naechsteFolie {
                        folie(naechste, schritt: nil, klein: true)
                    } else {
                        Text("Ende des Vortrags").font(.title2).foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, minHeight: 120)
                    }
                    info
                }
                .frame(width: 380)
            }
            .frame(maxHeight: 460)

            Divider()
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Notizen").font(.headline).foregroundStyle(.secondary)
                    ScrollView {
                        Text(notizen)
                            .font(.system(size: notizenGroesse))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .accessibilityLabel("Speaker Notes")
                }
                if let fernbedienung = praesentation.fernbedienung {
                    FernbedienungHinweis(anbindung: fernbedienung)
                }
            }

            Text(praesentation.zweiBildschirme
                 ? "→ Leertaste weiter · ← zurück · Zahl + Enter springen · B schwarz · V Video · S Bildschirme tauschen · Esc beenden"
                 : "→ Leertaste weiter · ← zurück · Zahl + Enter springen · B schwarz · V Video · P Folie zeigen · Esc beenden")
                .font(.callout).foregroundStyle(.secondary)
        }
        .padding(32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(white: 0.08))
        .environment(\.colorScheme, .dark)
    }

    private func folie(_ index: Int, schritt: Int?, klein: Bool = false) -> some View {
        Group {
            if let html = praesentation.dokument(fuer: index, schritt: klein ? schritt : nil) {
                Group {
                    if klein {
                        FolienBild(html: html, medien: vortrag.deck.medienFuerAnzeige)
                    } else {
                        SlideVorschau(html: html, medien: vortrag.deck.medienFuerAnzeige,
                                      hervorhebung: praesentation.hervorhebung(fuer: index, schritt: schritt))
                            .aspectRatio(CGFloat(FolienGeruest.breite) / CGFloat(FolienGeruest.hoehe), contentMode: .fit)
                    }
                }
                // Wie die Vorschau im Editor: abgerundete Ecken, gleichmäßige Kante, weicher Schatten. Auf dem dunklen Grund
                // der Presenter-Ansicht braucht der Schatten mehr Deckkraft, um zu wirken.
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1).allowsHitTesting(false) }
                .shadow(color: .black.opacity(0.5), radius: 10, y: 3)
            }
        }
        .accessibilityLabel("Folie \(index + 1)")
    }

    private var info: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Folie \(vortrag.folie + 1) von \(vortrag.deck.slides.count)").font(.title2.monospacedDigit())
            if vortrag.anzahlSchritte(vortrag.folie) > 0 {
                Text("Schritt \(vortrag.schritt) von \(vortrag.anzahlSchritte(vortrag.folie))")
                    .font(.title3.monospacedDigit())
            }
            TimelineView(.periodic(from: .now, by: 1)) { kontext in
                let sekunden = Int(kontext.date.timeIntervalSince(praesentation.beginn))
                VStack(alignment: .leading, spacing: 4) {
                    Text(String(format: "Vergangen %d:%02d", sekunden / 60, sekunden % 60)).font(.title3.monospacedDigit())
                    if zielzeit > 0 {
                        let rest = zielzeit * 60 - sekunden
                        if rest >= 0 {
                            Text(String(format: "Noch %d:%02d", rest / 60, rest % 60)).font(.title3.monospacedDigit())
                        } else {
                            Label(String(localized: "Überzogen um \(-rest / 60):\(String(format: "%02d", -rest % 60))"), systemImage: "exclamationmark.triangle.fill")
                                .font(.title3.monospacedDigit())
                                .foregroundStyle(.orange)
                        }
                    }
                    if uhr {
                        Text("Uhrzeit \(kontext.date.formatted(date: .omitted, time: .shortened))").font(.title3.monospacedDigit())
                    }
                }
            }
            if praesentation.schwarz {
                Label("Bildschirm schwarz", systemImage: "rectangle.fill").foregroundStyle(.orange)
            }
            if !praesentation.sprungEingabe.isEmpty {
                Text("Springe zu Folie \(praesentation.sprungEingabe) …").foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var notizen: AttributedString {
        let text = vortrag.aktuelleSlide?.notizen ?? ""
        guard !text.isEmpty else { return AttributedString("Keine Notizen zu dieser Folie.") }
        var ergebnis = (try? AttributedString(markdown: text, options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)))
            ?? AttributedString(text)
        // Regieanweisungen wie [Pause] als Marke: getönter Grund, halbfett – auf einen Blick beim Vortragen.
        let klartext = String(ergebnis.characters)
        for regie in NotizenMarkdown.regieanweisungen(in: klartext) {
            guard let bereich = Range(regie.bereich, in: klartext) else { continue }
            let von = ergebnis.characters.index(ergebnis.startIndex, offsetBy: klartext.distance(from: klartext.startIndex, to: bereich.lowerBound))
            let bis = ergebnis.characters.index(von, offsetBy: klartext.distance(from: bereich.lowerBound, to: bereich.upperBound))
            ergebnis[von..<bis].backgroundColor = Color.accentColor.opacity(0.3)
            ergebnis[von..<bis].font = .system(size: 28, weight: .semibold)
        }
        return ergebnis
    }
}
