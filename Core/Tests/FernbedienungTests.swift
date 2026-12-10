import Foundation
import Testing
@testable import DevDeckCore

/// Remote control on the local network (ADR 0020): requests, pairing, state and page.
@Suite("Remote control")
struct FernbedienungTests {
    private func anfrage(_ text: String) -> HTTPAnfrage? {
        if case .fertig(let a, _) = HTTPAnfrage.lies(Data(text.utf8)) { return a }
        return nil
    }

    private func kopplung() -> Fernbedienung.Kopplung {
        Fernbedienung.Kopplung(token: String(repeating: "a", count: 32), pin: "4829")
    }

    // MARK: HTTP

    @Test func liestAnfrageMitQueryUndKoerper() throws {
        let a = try #require(anfrage("POST /koppeln?x=1&y=a%20b HTTP/1.1\r\nHost: m\r\nContent-Length: 11\r\n\r\ncode=123456"))
        #expect(a.methode == "POST")
        #expect(a.pfad == "/koppeln")
        #expect(a.query == ["x": "1", "y": "a b"])
        #expect(a.kopf("content-length") == "11")
        #expect(String(decoding: a.koerper, as: UTF8.self) == "code=123456")
        #expect(a.formular == ["code": "123456"])
    }

    @Test func unvollstaendigeAnfrageWartet() {
        #expect(HTTPAnfrage.lies(Data("GET / HTTP/1.1\r\nHost: m\r\n".utf8)) == .unvollstaendig)
        #expect(HTTPAnfrage.lies(Data("POST /b HTTP/1.1\r\nContent-Length: 5\r\n\r\nab".utf8)) == .unvollstaendig)
        #expect(HTTPAnfrage.lies(Data("Quatsch\r\n\r\n".utf8)) == .ungueltig)
        // Requests that are too large are not buffered.
        #expect(HTTPAnfrage.lies(Data(("GET / HTTP/1.1\r\nX: " + String(repeating: "a", count: 20_000)).utf8)) == .ungueltig)
    }

    @Test func antwortMitSicherheitskoepfen() {
        let text = String(decoding: HTTPAntwort(status: 200, typ: "text/html; charset=utf-8", inhalt: Data("hi".utf8)).daten, as: UTF8.self)
        #expect(text.hasPrefix("HTTP/1.1 200 OK\r\n"))
        #expect(text.contains("Content-Length: 2\r\n"))
        #expect(text.contains("Cache-Control: no-store\r\n"))
        #expect(text.contains("Content-Security-Policy: default-src 'self'; img-src 'self'; connect-src 'self'; frame-ancestors 'none'\r\n"))
        #expect(text.contains("X-Content-Type-Options: nosniff\r\n"))
        #expect(text.hasSuffix("\r\n\r\nhi"))
    }

    // MARK: Pairing and routes

    @Test func neueKopplungHatZufaelligesToken() {
        let a = Fernbedienung.Kopplung(pin: "4829"), b = Fernbedienung.Kopplung(pin: "4829")
        #expect(a.token.count == 32 && a.token.allSatisfy(\.isHexDigit))
        #expect(a.token != b.token)
    }

    @Test func neuePinHatVierZiffernUndIstZufaellig() {
        let pins = (0..<50).map { _ in Fernbedienung.neuePIN() }
        #expect(pins.allSatisfy(Fernbedienung.pinGueltig))
        #expect(Set(pins).count > 1)
    }

    @Test func pinHatVierZiffern() {
        #expect(Fernbedienung.pinGueltig("4829"))
        for ungueltig in ["", "123", "12345", "12a4", "12 4", "١٢٣٤"] { #expect(!Fernbedienung.pinGueltig(ungueltig), "\(ungueltig)") }
    }

    @Test func ohneTokenNurSeiteUndKopplung() throws {
        var k = kopplung()
        for pfad in ["/", "/fernbedienung.js", "/fernbedienung.css"] {
            #expect(Fernbedienung.route(try #require(anfrage("GET \(pfad) HTTP/1.1\r\n\r\n")), kopplung: &k) != .verboten)
        }
        for pfad in ["/zustand", "/ereignisse", "/zustand?t=falsch"] {
            #expect(Fernbedienung.route(try #require(anfrage("GET \(pfad) HTTP/1.1\r\n\r\n")), kopplung: &k) == .verboten, "\(pfad)")
        }
        #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?b=weiter HTTP/1.1\r\n\r\n")), kopplung: &k) == .verboten)
    }

    @Test func mitTokenSteuern() throws {
        var k = kopplung()
        let t = k.token
        #expect(Fernbedienung.route(try #require(anfrage("GET /zustand?t=\(t) HTTP/1.1\r\n\r\n")), kopplung: &k) == .zustand)
        #expect(Fernbedienung.route(try #require(anfrage("GET /ereignisse?t=\(t) HTTP/1.1\r\n\r\n")), kopplung: &k) == .ereignisse)
        #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?t=\(t)&b=weiter HTTP/1.1\r\n\r\n")), kopplung: &k) == .befehl(.weiter))
        #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?t=\(t)&b=zurueck HTTP/1.1\r\n\r\n")), kopplung: &k) == .befehl(.zurueck))
        #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?t=\(t)&b=beenden HTTP/1.1\r\n\r\n")), kopplung: &k) == .befehl(.beenden))
        // The page can only go forward, back and end the talk (compact, ADR 0020).
        for unbekannt in ["schwarz", "loeschen"] {
            #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?t=\(t)&b=\(unbekannt) HTTP/1.1\r\n\r\n")), kopplung: &k) == .nichtGefunden)
        }
        #expect(Fernbedienung.route(try #require(anfrage("GET /bild/aktuell?t=\(t) HTTP/1.1\r\n\r\n")), kopplung: &k) == .nichtGefunden)
        // Commands only via POST: a prefetched link must not trigger anything.
        #expect(Fernbedienung.route(try #require(anfrage("GET /befehl?t=\(t)&b=weiter HTTP/1.1\r\n\r\n")), kopplung: &k) == .falscheMethode)
        #expect(Fernbedienung.route(try #require(anfrage("GET /x?t=\(t) HTTP/1.1\r\n\r\n")), kopplung: &k) == .nichtGefunden)
    }

    private func koppeln(_ pin: String) -> HTTPAnfrage {
        let koerper = "pin=" + pin
        return anfrage("POST /koppeln HTTP/1.1\r\nContent-Length: \(koerper.utf8.count)\r\n\r\n\(koerper)")!
    }

    @Test func pinLiefertToken() {
        var k = kopplung()
        #expect(Fernbedienung.route(koppeln("0000"), kopplung: &k) == .koppeln(nil))
        // Spaces that the numeric keypad or pasting brings along do not count.
        #expect(Fernbedienung.route(koppeln("48+29+"), kopplung: &k) == .koppeln(k.token))
    }

    @Test func nachZehnFehlversuchenGesperrt() {
        var k = kopplung()
        for _ in 0..<10 { _ = Fernbedienung.route(koppeln("9999"), kopplung: &k) }
        #expect(Fernbedienung.route(koppeln("4829"), kopplung: &k) == .gesperrt)
    }

    // MARK: State

    @Test func zustandNurPositionUndZeit() throws {
        let deck = Deck(sprache: "de", slides: [
            Slide(id: "a", html: "<h1>Start</h1>", notizen: "Geheime Notiz"),
            Slide(id: "b", html: #"<h1>Code</h1><pre><code data-steps="1 | 2">a\#nb</code></pre>"#),
        ])
        var v = Vortrag(deck: deck)
        var z = Fernbedienung.Zustand(vortrag: v, beginn: Date(timeIntervalSince1970: 100), zielzeitMinuten: 20)
        #expect(z.folie == 1 && z.anzahl == 2)
        #expect(z.beginn == 100 && z.zielzeitMinuten == 20)
        v.weiter(); v.weiter()
        z = Fernbedienung.Zustand(vortrag: v, beginn: .now, zielzeitMinuten: 0)
        #expect(z.folie == 2)
        #expect(z.ansage == v.ansage)
        // Neither notes nor slide content go over the unencrypted network.
        let json = String(decoding: Fernbedienung.json(z), as: UTF8.self)
        #expect(!json.contains("Geheime"))
        let schluessel = try #require(try JSONSerialization.jsonObject(with: Fernbedienung.json(z)) as? [String: Any]).keys.sorted()
        #expect(schluessel == ["ansage", "anzahl", "beginn", "folie", "zielzeitMinuten"])
    }

    @Test func ereignisIstEineSSEZeile() throws {
        let deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h1>A</h1>")])
        let z = Fernbedienung.Zustand(vortrag: Vortrag(deck: deck), beginn: .now, zielzeitMinuten: 0)
        let text = String(decoding: Fernbedienung.ereignis(z), as: UTF8.self)
        #expect(text.hasPrefix("data: {"))
        #expect(text.hasSuffix("}\n\n"))
        #expect(!text.dropLast(2).contains("\n"))
    }

    // MARK: Page

    @Test func seiteIstBarrierefreiUndOhneFremdeQuellen() {
        let seite = Lokalisierung.$ueberschrieben.withValue("de") { Fernbedienung.seite }
        #expect(seite.contains(#"<html lang="de">"#))
        #expect(seite.contains(#"<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">"#))
        #expect(seite.contains(#"aria-live="polite""#))
        // Round keys with an arrow; the name is in the button for VoiceOver.
        #expect(seite.contains(#"<button type="button" class="rund zurueck" data-befehl="zurueck">"#))
        #expect(seite.contains(#"<button type="button" class="rund weiter" data-befehl="weiter">"#))
        #expect(seite.contains(#"<span class="visually-hidden">Zurück</span>"#))
        #expect(seite.contains(#"<span id="weiter-text" class="visually-hidden">Weiter</span>"#))
        // Large counter „3 / 12“ for the eye, „Folie 3 von 12“ for VoiceOver.
        #expect(seite.contains(#"<span id="zaehler" class="zaehler" aria-hidden="true">"#))
        #expect(seite.contains(#"<span id="position-text" class="visually-hidden">"#))
        // One real input for VoiceOver and pasting; the four boxes are presentation only.
        #expect(seite.contains(#"<input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="4" autocomplete="off" aria-describedby="pin-hinweis kopplungsfehler" required>"#))
        #expect(seite.contains(#"<label for="pin">PIN</label>"#))
        #expect(seite.contains(#"<div class="kaesten" aria-hidden="true"><span></span><span></span><span></span><span></span></div>"#))
        // Compact: no images, no notes.
        #expect(!seite.contains("<img"))
        #expect(!seite.contains("notizen"))
        #expect(seite.contains(#"<script src="fernbedienung.js"></script>"#))
        // No inline scripts (CSP) and no sources outside the Mac.
        #expect(!seite.contains("<script>"))
        #expect(!seite.contains("http://") && !seite.contains("https://"))
        #expect(!Fernbedienung.skript.contains("http://") && !Fernbedienung.skript.contains("https://"))
    }

    @Test func vortragBeendenGehtNurMitTokenUndPost() throws {
        var k = kopplung()
        let t = k.token
        #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?b=beenden HTTP/1.1\r\n\r\n")), kopplung: &k) == .verboten)
        #expect(Fernbedienung.route(try #require(anfrage("POST /befehl?t=falsch&b=beenden HTTP/1.1\r\n\r\n")), kopplung: &k) == .verboten)
        // A prefetched link must not end the talk.
        #expect(Fernbedienung.route(try #require(anfrage("GET /befehl?t=\(t)&b=beenden HTTP/1.1\r\n\r\n")), kopplung: &k) == .falscheMethode)
    }

    @Test func seiteHatEinenDrawerZumBeendenMitCountdown() {
        let seite = Lokalisierung.$ueberschrieben.withValue("de") { Fernbedienung.seite }
        // A small button, always there; it opens the drawer from the bottom.
        #expect(seite.contains(#"<button type="button" class="beenden" id="beenden-oeffnen">Vortrag beenden</button>"#))
        #expect(seite.contains(#"<div id="drawer" class="drawer" role="dialog" aria-modal="true" aria-labelledby="drawer-titel" hidden>"#))
        #expect(seite.contains(#"id="drawer-titel""#) && seite.contains(#"<div id="drawer-balken" class="balken" aria-hidden="true">"#))
        // Cancel is the main action and gets the focus; „Jetzt beenden“ applies immediately.
        #expect(seite.contains(#"<button type="button" class="haupt" id="drawer-abbrechen">Abbrechen</button>"#))
        #expect(seite.contains(#"<button type="button" id="drawer-jetzt">Jetzt beenden</button>"#))
        // After the end: a message instead of a connection that tries in vain to reconnect.
        #expect(seite.contains(#"<section id="ende" hidden"#) && seite.contains("Vortrag beendet."))
        // On the last slide the large key becomes the end key.
        #expect(seite.contains(#"class="rund weiter" data-befehl="weiter""#))
        #expect(seite.contains(#"<span id="weiter-text" class="visually-hidden">Weiter</span>"#))
    }

    @Test func drawerSkriptSchicktBeendenErstNachDemCountdown() {
        let skript = Fernbedienung.skript
        #expect(skript.contains("const sekunden = 6"))
        #expect(skript.contains(#"befehl("beenden")"#))
        // Esc cancels; the focus returns to the button that opened the drawer.
        #expect(skript.contains(#""Escape""#))
        // On opening, VoiceOver hears once what is happening, and not every second.
        #expect(skript.contains("sage(setze(texte.beendenAnsage"))
        #expect(Fernbedienung.texte.keys.contains("beendenTitel") && Fernbedienung.texte.keys.contains("beendenAnsage"))
        #expect(Fernbedienung.texte.keys.contains("beendet") && Fernbedienung.texte.keys.contains("beendenKurz"))
    }

    @Test func zurueckIstAufDerErstenFolieGesperrt() {
        // On the first slide (and with only one) there is no back: the key stays visible but is disabled.
        let skript = Fernbedienung.skript
        #expect(skript.contains(#"document.querySelector(".rund.zurueck").disabled = z.folie <= 1"#))
        #expect(Fernbedienung.stil.contains(".rund:disabled"))
    }

    @Test func drawerStilOhneBewegungWennGewuenscht() {
        let stil = Fernbedienung.stil
        #expect(stil.contains(".drawer"))
        #expect(stil.contains("env(safe-area-inset-bottom)"))
        let reduziert = stil.components(separatedBy: "prefers-reduced-motion: reduce").dropFirst().joined()
        #expect(reduziert.contains(".drawer"))
    }

    @Test func seiteInEnglisch() {
        let seite = Lokalisierung.$ueberschrieben.withValue("en") { Fernbedienung.seite }
        #expect(seite.contains(#"<html lang="en">"#))
        #expect(seite.contains(#"<span id="weiter-text" class="visually-hidden">Next</span>"#))
        #expect(seite.contains(#"<span class="visually-hidden">Back</span>"#))
        #expect(seite.contains(">End presentation</button>") && seite.contains(">Cancel</button>") && seite.contains(">End now</button>"))
        #expect(Lokalisierung.$ueberschrieben.withValue("en") { Fernbedienung.texte["beendenTitel"] } == "Presentation ends in {1}")
    }

    @Test func stilFolgtTextgroesseUndHellDunkel() {
        let stil = Fernbedienung.stil
        #expect(stil.contains("font: -apple-system-body"))
        #expect(stil.contains("prefers-color-scheme: dark"))
        #expect(stil.contains("env(safe-area-inset-bottom)"))
        #expect(stil.contains("min-height: 44px"))
        // Feedback on press; without motion when reduced motion is requested.
        #expect(stil.contains(".rund:active"))
        #expect(stil.contains("prefers-reduced-motion: reduce"))
        // Fills the screen without scrolling, also in landscape and on the iPad.
        #expect(stil.contains("100dvh"))
        // Below 16 px Safari zooms in when tapping into the page.
        #expect(stil.contains("#pin { font-size: 16px"))
    }
}
