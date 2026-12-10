import Foundation
import Testing
@testable import DevDeckCore

/// Remote control on the local network (ADR 0020): requests, pairing, state and page.
@Suite("Remote control")
struct RemoteControlTests {
    private func request(_ text: String) -> HTTPRequest? {
        if case .done(let a, _) = HTTPRequest.read(Data(text.utf8)) { return a }
        return nil
    }

    private func pairing() -> RemoteControl.Pairing {
        RemoteControl.Pairing(token: String(repeating: "a", count: 32), pin: "4829")
    }

    // MARK: HTTP

    @Test func readsRequestWithQueryAndBody() throws {
        let a = try #require(request("POST /pair?x=1&y=a%20b HTTP/1.1\r\nHost: m\r\nContent-Length: 11\r\n\r\ncode=123456"))
        #expect(a.method == "POST")
        #expect(a.path == "/pair")
        #expect(a.query == ["x": "1", "y": "a b"])
        #expect(a.header("content-length") == "11")
        #expect(String(decoding: a.body, as: UTF8.self) == "code=123456")
        #expect(a.form == ["code": "123456"])
    }

    @Test func incompleteRequestWaits() {
        #expect(HTTPRequest.read(Data("GET / HTTP/1.1\r\nHost: m\r\n".utf8)) == .incomplete)
        #expect(HTTPRequest.read(Data("POST /b HTTP/1.1\r\nContent-Length: 5\r\n\r\nab".utf8)) == .incomplete)
        #expect(HTTPRequest.read(Data("Quatsch\r\n\r\n".utf8)) == .invalid)
        // Requests that are too large are not buffered.
        #expect(HTTPRequest.read(Data(("GET / HTTP/1.1\r\nX: " + String(repeating: "a", count: 20_000)).utf8)) == .invalid)
    }

    @Test func responseWithSecurityHeaders() {
        let text = String(decoding: HTTPResponse(status: 200, type: "text/html; charset=utf-8", content: Data("hi".utf8)).data, as: UTF8.self)
        #expect(text.hasPrefix("HTTP/1.1 200 OK\r\n"))
        #expect(text.contains("Content-Length: 2\r\n"))
        #expect(text.contains("Cache-Control: no-store\r\n"))
        #expect(text.contains("Content-Security-Policy: default-src 'self'; img-src 'self'; connect-src 'self'; frame-ancestors 'none'\r\n"))
        #expect(text.contains("X-Content-Type-Options: nosniff\r\n"))
        #expect(text.hasSuffix("\r\n\r\nhi"))
    }

    // MARK: Pairing and routes

    @Test func newPairingHasRandomToken() {
        let a = RemoteControl.Pairing(pin: "4829"), b = RemoteControl.Pairing(pin: "4829")
        #expect(a.token.count == 32 && a.token.allSatisfy(\.isHexDigit))
        #expect(a.token != b.token)
    }

    @Test func newPinHasFourDigitsAndIsRandom() {
        let pins = (0..<50).map { _ in RemoteControl.newPIN() }
        #expect(pins.allSatisfy(RemoteControl.pinValid))
        #expect(Set(pins).count > 1)
    }

    @Test func pinHasFourDigits() {
        #expect(RemoteControl.pinValid("4829"))
        for invalid in ["", "123", "12345", "12a4", "12 4", "١٢٣٤"] { #expect(!RemoteControl.pinValid(invalid), "\(invalid)") }
    }

    @Test func withoutTokenOnlyPageAndPairing() throws {
        var k = pairing()
        for path in ["/", "/remote.js", "/remote.css"] {
            #expect(RemoteControl.route(try #require(request("GET \(path) HTTP/1.1\r\n\r\n")), pairing: &k) != .forbidden)
        }
        for path in ["/state", "/events", "/state?t=wrong"] {
            #expect(RemoteControl.route(try #require(request("GET \(path) HTTP/1.1\r\n\r\n")), pairing: &k) == .forbidden, "\(path)")
        }
        #expect(RemoteControl.route(try #require(request("POST /command?c=next HTTP/1.1\r\n\r\n")), pairing: &k) == .forbidden)
    }

    @Test func withTokenControl() throws {
        var k = pairing()
        let t = k.token
        #expect(RemoteControl.route(try #require(request("GET /state?t=\(t) HTTP/1.1\r\n\r\n")), pairing: &k) == .state)
        #expect(RemoteControl.route(try #require(request("GET /events?t=\(t) HTTP/1.1\r\n\r\n")), pairing: &k) == .events)
        #expect(RemoteControl.route(try #require(request("POST /command?t=\(t)&c=next HTTP/1.1\r\n\r\n")), pairing: &k) == .command(.next))
        #expect(RemoteControl.route(try #require(request("POST /command?t=\(t)&c=back HTTP/1.1\r\n\r\n")), pairing: &k) == .command(.back))
        #expect(RemoteControl.route(try #require(request("POST /command?t=\(t)&c=end HTTP/1.1\r\n\r\n")), pairing: &k) == .command(.end))
        // The page can only go forward, back and end the talk (compact, ADR 0020).
        for unknown in ["black", "delete"] {
            #expect(RemoteControl.route(try #require(request("POST /command?t=\(t)&c=\(unknown) HTTP/1.1\r\n\r\n")), pairing: &k) == .notFound)
        }
        #expect(RemoteControl.route(try #require(request("GET /bild/aktuell?t=\(t) HTTP/1.1\r\n\r\n")), pairing: &k) == .notFound)
        // Commands only via POST: a prefetched link must not trigger anything.
        #expect(RemoteControl.route(try #require(request("GET /command?t=\(t)&c=next HTTP/1.1\r\n\r\n")), pairing: &k) == .wrongMethod)
        #expect(RemoteControl.route(try #require(request("GET /x?t=\(t) HTTP/1.1\r\n\r\n")), pairing: &k) == .notFound)
    }

    private func pair(_ pin: String) -> HTTPRequest {
        let body = "pin=" + pin
        return request("POST /pair HTTP/1.1\r\nContent-Length: \(body.utf8.count)\r\n\r\n\(body)")!
    }

    @Test func pinReturnsToken() {
        var k = pairing()
        #expect(RemoteControl.route(pair("0000"), pairing: &k) == .pair(nil))
        // Spaces that the numeric keypad or pasting brings along do not count.
        #expect(RemoteControl.route(pair("48+29+"), pairing: &k) == .pair(k.token))
    }

    @Test func byTenFailedAttemptsLocked() {
        var k = pairing()
        for _ in 0..<10 { _ = RemoteControl.route(pair("9999"), pairing: &k) }
        #expect(RemoteControl.route(pair("4829"), pairing: &k) == .locked)
    }

    // MARK: State

    @Test func stateOnlyPositionAndTime() throws {
        let deck = Deck(language: "de", slides: [
            Slide(id: "a", html: "<h1>Start</h1>", notes: "Secret note"),
            Slide(id: "b", html: #"<h1>Code</h1><pre><code data-steps="1 | 2">a\#nb</code></pre>"#),
        ])
        var v = Talk(deck: deck)
        var z = RemoteControl.State(talk: v, start: Date(timeIntervalSince1970: 100), targetTimeMinutes: 20)
        #expect(z.slide == 1 && z.count == 2)
        #expect(z.start == 100 && z.targetTimeMinutes == 20)
        v.next(); v.next()
        z = RemoteControl.State(talk: v, start: .now, targetTimeMinutes: 0)
        #expect(z.slide == 2)
        #expect(z.announcement == v.announcement)
        // Neither notes nor slide content go over the unencrypted network.
        let json = String(decoding: RemoteControl.json(z), as: UTF8.self)
        #expect(!json.contains("Secret"))
        let key = try #require(try JSONSerialization.jsonObject(with: RemoteControl.json(z)) as? [String: Any]).keys.sorted()
        #expect(key == ["announcement", "count", "slide", "start", "targetTimeMinutes"])
    }

    @Test func eventIsASSELine() throws {
        let deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h1>A</h1>")])
        let z = RemoteControl.State(talk: Talk(deck: deck), start: .now, targetTimeMinutes: 0)
        let text = String(decoding: RemoteControl.event(z), as: UTF8.self)
        #expect(text.hasPrefix("data: {"))
        #expect(text.hasSuffix("}\n\n"))
        #expect(!text.dropLast(2).contains("\n"))
    }

    // MARK: Page

    @Test func pageIsAccessibleAndWithoutForeignSources() {
        let page = Localization.$overwritten.withValue("de") { RemoteControl.page }
        #expect(page.contains(#"<html lang="de">"#))
        #expect(page.contains(#"<meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">"#))
        #expect(page.contains(#"aria-live="polite""#))
        // Round keys with an arrow; the name is in the button for VoiceOver.
        #expect(page.contains(#"<button type="button" class="round back" data-command="back">"#))
        #expect(page.contains(#"<button type="button" class="round next" data-command="next">"#))
        #expect(page.contains(#"<span class="visually-hidden">Zurück</span>"#))
        #expect(page.contains(#"<span id="next-text" class="visually-hidden">Weiter</span>"#))
        // Large counter "3 / 12" for the eye, "Slide 3 of 12" (German: "Folie 3 von 12") for VoiceOver (UI text).
        #expect(page.contains(#"<span id="counter" class="counter" aria-hidden="true">"#))
        #expect(page.contains(#"<span id="position-text" class="visually-hidden">"#))
        // One real input for VoiceOver and pasting; the four boxes are presentation only.
        #expect(page.contains(#"<input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="4" autocomplete="off" aria-describedby="pin-hint pairing-error" required>"#))
        #expect(page.contains(#"<label for="pin">PIN</label>"#))
        #expect(page.contains(#"<div class="boxes" aria-hidden="true"><span></span><span></span><span></span><span></span></div>"#))
        // Compact: no images, no notes.
        #expect(!page.contains("<img"))
        #expect(!page.contains("notes"))
        #expect(page.contains(#"<script src="remote.js"></script>"#))
        // No inline scripts (CSP) and no sources outside the Mac.
        #expect(!page.contains("<script>"))
        #expect(!page.contains("http://") && !page.contains("https://"))
        #expect(!RemoteControl.script.contains("http://") && !RemoteControl.script.contains("https://"))
    }

    @Test func talkEndWorksOnlyWithTokenAndPost() throws {
        var k = pairing()
        let t = k.token
        #expect(RemoteControl.route(try #require(request("POST /command?c=end HTTP/1.1\r\n\r\n")), pairing: &k) == .forbidden)
        #expect(RemoteControl.route(try #require(request("POST /command?t=wrong&c=end HTTP/1.1\r\n\r\n")), pairing: &k) == .forbidden)
        // A prefetched link must not end the talk.
        #expect(RemoteControl.route(try #require(request("GET /command?t=\(t)&c=end HTTP/1.1\r\n\r\n")), pairing: &k) == .wrongMethod)
    }

    @Test func pageHasADrawerToTheEndWithCountdown() {
        let page = Localization.$overwritten.withValue("de") { RemoteControl.page }
        // A small button, always there; it opens the drawer from the bottom.
        #expect(page.contains(#"<button type="button" class="end" id="end-open">Vortrag beenden</button>"#))
        #expect(page.contains(#"<div id="drawer" class="drawer" role="dialog" aria-modal="true" aria-labelledby="drawer-title" hidden>"#))
        #expect(page.contains(#"id="drawer-title""#) && page.contains(#"<div id="drawer-bar" class="bar" aria-hidden="true">"#))
        // Cancel is the main action and gets the focus; "End now" applies immediately.
        #expect(page.contains(#"<button type="button" class="primary" id="drawer-cancel">Abbrechen</button>"#))
        #expect(page.contains(#"<button type="button" id="drawer-now">Jetzt beenden</button>"#))
        // After the end: a message instead of a connection that tries in vain to reconnect.
        #expect(page.contains(#"<section id="finished" hidden"#) && page.contains("Vortrag beendet."))
        // On the last slide the large key becomes the end key.
        #expect(page.contains(#"class="round next" data-command="next""#))
        #expect(page.contains(#"<span id="next-text" class="visually-hidden">Weiter</span>"#))
    }

    @Test func drawerScriptSendsEndOnlyByTheCountdown() {
        let script = RemoteControl.script
        #expect(script.contains("const seconds = 6"))
        #expect(script.contains(#"sendCommand("end")"#))
        // Esc cancels; the focus returns to the button that opened the drawer.
        #expect(script.contains(#""Escape""#))
        // On opening, VoiceOver hears once what is happening, and not every second.
        #expect(script.contains("announce(fill(texts.endAnnouncement"))
        #expect(RemoteControl.texts.keys.contains("endTitle") && RemoteControl.texts.keys.contains("endAnnouncement"))
        #expect(RemoteControl.texts.keys.contains("finished") && RemoteControl.texts.keys.contains("endShort"))
    }

    @Test func backIsOnTheFirstSlideLocked() {
        // On the first slide (and with only one) there is no back: the key stays visible but is disabled.
        let script = RemoteControl.script
        #expect(script.contains(#"document.querySelector(".round.back").disabled = z.slide <= 1"#))
        #expect(RemoteControl.style.contains(".round:disabled"))
    }

    @Test func drawerStyleWithoutMotionWhenRequested() {
        let style = RemoteControl.style
        #expect(style.contains(".drawer"))
        #expect(style.contains("env(safe-area-inset-bottom)"))
        let reduced = style.components(separatedBy: "prefers-reduced-motion: reduce").dropFirst().joined()
        #expect(reduced.contains(".drawer"))
    }

    @Test func pageInEnglish() {
        let page = Localization.$overwritten.withValue("en") { RemoteControl.page }
        #expect(page.contains(#"<html lang="en">"#))
        #expect(page.contains(#"<span id="next-text" class="visually-hidden">Next</span>"#))
        #expect(page.contains(#"<span class="visually-hidden">Back</span>"#))
        #expect(page.contains(">End presentation</button>") && page.contains(">Cancel</button>") && page.contains(">End now</button>"))
        #expect(Localization.$overwritten.withValue("en") { RemoteControl.texts["endTitle"] } == "Presentation ends in {1}")
    }

    @Test func styleFollowsTextSizeAndLightDark() {
        let style = RemoteControl.style
        #expect(style.contains("font: -apple-system-body"))
        #expect(style.contains("prefers-color-scheme: dark"))
        #expect(style.contains("env(safe-area-inset-bottom)"))
        #expect(style.contains("min-height: 44px"))
        // Feedback on press; without motion when reduced motion is requested.
        #expect(style.contains(".round:active"))
        #expect(style.contains("prefers-reduced-motion: reduce"))
        // Fills the screen without scrolling, also in landscape and on the iPad.
        #expect(style.contains("100dvh"))
        // Below 16 px Safari zooms in when tapping into the page.
        #expect(style.contains("#pin { font-size: 16px"))
    }
}
