import Foundation

// Remote control on the local network (ADR 0020): a device with a browser controls the talk.
// Everything that can be tested without a network lives here – reading requests, routes, pairing, state and page.
// The server (`FernbedienungServer`) connects it to the network.

// MARK: - HTTP

/// An HTTP/1.1 request, as far as the Fernbedienung needs it.
public struct HTTPRequest: Equatable, Sendable {
    public let method: String
    public let path: String
    public let query: [String: String]
    public let heads: [String: String]
    public let body: Data

    public enum Result: Equatable, Sendable {
        case done(HTTPRequest, consumed: Int)
        case incomplete
        case invalid
    }

    static let maxHeader = 16 * 1024
    static let maxBody = 4 * 1024

    public func header(_ name: String) -> String? { heads[name.lowercased()] }

    /// Fields of a form (`application/x-www-form-urlencoded`).
    public var form: [String: String] { Self.fields(String(decoding: body, as: UTF8.self)) }

    /// Reads a request from the start of the data; waits until head and body are complete.
    public static func read(_ data: Data) -> Result {
        let separator = Data("\r\n\r\n".utf8)
        guard let end = data.range(of: separator) else {
            return data.count > maxHeader ? .invalid : .incomplete
        }
        guard end.lowerBound <= maxHeader,
              let headerText = String(data: data[data.startIndex..<end.lowerBound], encoding: .utf8) else { return .invalid }
        var lines = headerText.components(separatedBy: "\r\n")
        let start = lines.removeFirst().split(separator: " ")
        guard start.count == 3, start[2].hasPrefix("HTTP/1."), start[1].hasPrefix("/") else { return .invalid }
        var heads: [String: String] = [:]
        for line in lines {
            guard let colon = line.firstIndex(of: ":") else { return .invalid }
            heads[line[..<colon].lowercased()] = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
        }
        let length = heads["content-length"].flatMap(Int.init) ?? 0
        guard (0...maxBody).contains(length) else { return .invalid }
        let bodyStart = end.upperBound
        guard data.distance(from: bodyStart, to: data.endIndex) >= length else { return .incomplete }
        let body = data[bodyStart..<data.index(bodyStart, offsetBy: length)]
        let target = start[1].split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let request = HTTPRequest(method: String(start[0]), path: String(target[0]),
                                  query: target.count > 1 ? fields(String(target[1])) : [:],
                                  heads: heads, body: Data(body))
        return .done(request, consumed: data.distance(from: data.startIndex, to: bodyStart) + length)
    }

    static func fields(_ text: String) -> [String: String] {
        var result: [String: String] = [:]
        for pair in text.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            func decoded(_ s: Substring) -> String {
                String(s).replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? String(s)
            }
            result[decoded(parts[0])] = parts.count > 1 ? decoded(parts[1]) : ""
        }
        return result
    }
}

/// A response; each one closes the connection (except the event stream).
public struct HTTPResponse: Sendable {
    public var status: Int
    public var type: String
    public var content: Data

    public init(status: Int, type: String = "text/plain; charset=utf-8", content: Data = Data()) {
        self.status = status
        self.type = type
        self.content = content
    }

    static let statusText = [200: "OK", 204: "No Content", 400: "Bad Request", 403: "Forbidden", 404: "Not Found",
                             405: "Method Not Allowed", 429: "Too Many Requests", 503: "Service Unavailable"]

    /// Only sources from the Mac itself, no embedding in foreign pages.
    static let securityHeaders = [
        "Cache-Control: no-store",
        "Content-Security-Policy: default-src 'self'; img-src 'self'; connect-src 'self'; frame-ancestors 'none'",
        "X-Content-Type-Options: nosniff",
        "Referrer-Policy: no-referrer",
    ]

    public var data: Data {
        var header = "HTTP/1.1 \(status) \(Self.statusText[status] ?? "OK")\r\n"
        header += "Content-Type: \(type)\r\nContent-Length: \(content.count)\r\nConnection: close\r\n"
        header += Self.securityHeaders.map { $0 + "\r\n" }.joined() + "\r\n"
        return Data(header.utf8) + content
    }

    /// Head of the event stream (Server-Sent Events); events follow until a page disconnects.
    public static var eventStreamHeader: Data {
        Data(("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nConnection: keep-alive\r\n"
              + securityHeaders.map { $0 + "\r\n" }.joined() + "\r\n").utf8)
    }
}

// MARK: - Fernbedienung

public enum RemoteControl {
    /// The page can go forward, back and end the talk – compact, and none of the content goes over the network.
    public enum Command: String, Equatable, Sendable { case next, back, end }

    public enum Route: Equatable, Sendable {
        case page, script, style
        /// Response to the PIN: the token, or `nil` for a wrong PIN.
        case pair(String?)
        case locked
        case state, events
        case command(Command)
        case forbidden, notFound, wrongMethod
    }

    /// New random PIN; the app generates it itself (ADR 0020).
    public static func newPIN() -> String {
        var random = SystemRandomNumberGenerator()
        return String(format: "%04d", Int.random(in: 0..<10_000, using: &random))
    }

    /// A PIN has exactly four digits (ADR 0020).
    public static func pinValid(_ pin: String) -> Bool {
        pin.count == 4 && pin.unicodeScalars.allSatisfy { ("0"..."9").contains($0) }
    }

    /// Pairing of a talk: the PIN from the settings and a token that is valid only for this talk.
    public struct Pairing: Sendable {
        public let token: String
        let pin: String
        var failedAttempts = 0
        static let maxFailedAttempts = 10

        public init(pin: String) {
            var random = SystemRandomNumberGenerator()
            self.init(token: (0..<16).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max, using: &random)) }.joined(),
                      pin: pin)
        }

        init(token: String, pin: String) {
            self.token = token
            self.pin = pin
        }

        func fits(token candidate: String?) -> Bool {
            guard let candidate else { return false }
            return RemoteControl.equal(candidate, token)
        }
    }

    /// Comparison in constant time, so the response time reveals nothing about the secret.
    static func equal(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        return zip(x, y).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    /// Maps a request to a route. Without a valid token, there is only the page and the PIN entry.
    public static func route(_ request: HTTPRequest, pairing: inout Pairing) -> Route {
        let get = request.method == "GET", post = request.method == "POST"
        switch request.path {
        case "/": return get ? .page : .wrongMethod
        case "/fernbedienung.js": return get ? .script : .wrongMethod
        case "/fernbedienung.css": return get ? .style : .wrongMethod
        case "/koppeln":
            guard post else { return .wrongMethod }
            guard pairing.failedAttempts < Pairing.maxFailedAttempts else { return .locked }
            let pin = (request.form["pin"] ?? "").filter { !$0.isWhitespace }
            if equal(pin, pairing.pin) { return .pair(pairing.token) }
            pairing.failedAttempts += 1
            return .pair(nil)
        default: break
        }
        guard pairing.fits(token: request.query["t"]) else { return .forbidden }
        switch request.path {
        case "/zustand": return get ? .state : .wrongMethod
        case "/ereignisse": return get ? .events : .wrongMethod
        case "/befehl":
            // Only via POST: a prefetched link must not trigger anything.
            guard post else { return .wrongMethod }
            return request.query["b"].flatMap(Command.init(rawValue:)).map(Route.command) ?? .notFound
        default: return .notFound
        }
    }

    // MARK: State

    /// What the page shows of the talk: position and time. Neither notes nor slide content –
    /// the connection is not encrypted (ADR 0020).
    public struct State: Codable, Equatable, Sendable {
        /// Number of the slide (starting at 1).
        public let slide: Int
        public let count: Int
        /// Announcement for VoiceOver on change, as on the Mac.
        public let announcement: String
        /// Start of the talk in seconds since 1970.
        public let start: Double
        public let targetTimeMinutes: Int

        public init(talk: Talk, start: Date, targetTimeMinutes: Int) {
            slide = talk.slide + 1
            count = talk.deck.slides.count
            announcement = talk.announcement
            self.start = start.timeIntervalSince1970
            self.targetTimeMinutes = targetTimeMinutes
        }
    }

    public static func json(_ state: State) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(state)) ?? Data("{}".utf8)
    }

    /// An event in the stream: one line of JSON.
    public static func event(_ state: State) -> Data {
        Data("data: ".utf8) + json(state) + Data("\n\n".utf8)
    }

    /// Keeps the connection open without displaying anything.
    public static let heartbeat = Data(":\n\n".utf8)

    // MARK: Page

    /// Texts of the page in the app language; `{1}` and `{2}` are filled in by the script.
    public static var texts: [String: String] {
        [
            "position": L("Folie \("{1}") von \("{2}")"),
            "vergangen": L("\("{1}") vergangen"),
            "yet": L("\("{1}") übrig"),
            "ueberzogen": L("\("{1}") überzogen"),
            "separate": L("Verbindung getrennt – wird wiederhergestellt …"),
            "wrongPin": L("Falsche PIN. Bitte noch einmal."),
            "locked": L("Zu viele falsche PINs. Starte den Vortrag neu, um es erneut zu versuchen."),
            "newPair": L("Der Vortrag wurde beendet oder neu gestartet. Gib die PIN erneut ein."),
            "next": L("Weiter"),
            "endShort": L("Beenden"),
            "endTitle": L("Vortrag endet in \("{1}")"),
            "endAnnouncement": L("Vortrag endet in \("{1}") Sekunden. Abbrechen oder jetzt beenden."),
            "finished": L("Vortrag beendet."),
        ]
    }

    private static func m(_ text: String) -> String { SlidesScaffold.masked(text) }

    /// Arrow as an embedded SVG – no font and no external file.
    private static func arrow(_ path: String) -> String {
        #"<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="\#(path)" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>"#
    }

    public static var page: String {
        let language = String(Localization.language.prefix(2)).lowercased()
        // JSON in the HTML: escape "<" so that no </script> ends the block.
        let textsJSON = (try? JSONSerialization.data(withJSONObject: texts, options: [.sortedKeys]))
            .map { String(decoding: $0, as: UTF8.self).replacingOccurrences(of: "<", with: "\\u003c") } ?? "{}"
        return """
        <!doctype html>
        <html lang="\(m(language))">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
        <meta name="color-scheme" content="light dark">
        <title>\(m(L("RemoteControl"))) – \(m(Product.name))</title>
        <link rel="stylesheet" href="fernbedienung.css">
        </head>
        <body>
        <script type="application/json" id="texte">\(textsJSON)</script>
        <main>
        <section id="kopplung" hidden aria-labelledby="kopplung-titel">
        <h1 id="kopplung-titel">\(m(L("With the Mac connect")))</h1>
        <form id="kopplungsformular">
        <label for="pin">PIN</label>
        <p id="pin-hinweis" class="hinweis">\(m(L("Stands in Dev Deck below Settings ▸ Präsent.")))</p>
        <div class="pin-feld">
        <input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="4" autocomplete="off" aria-describedby="pin-hinweis kopplungsfehler" required>
        <div class="kaesten" aria-hidden="true"><span></span><span></span><span></span><span></span></div>
        </div>
        <p id="kopplungsfehler" class="fehler" role="alert"></p>
        </form>
        </section>
        <section id="steuerung" hidden aria-labelledby="position">
        <h1 class="visually-hidden">\(m(L("RemoteControl")))</h1>
        <p id="status" class="status" role="status"></p>
        <div class="anzeige">
        <p id="position" class="position"><span id="zaehler" class="zaehler" aria-hidden="true"></span><span id="position-text" class="visually-hidden"></span></p>
        <p class="zeiten"><span id="vergangen"></span><span id="rest"></span></p>
        </div>
        <div class="tasten">
        <button type="button" class="rund zurueck" data-befehl="zurueck">\(arrow("M15 5l-7 7 7 7"))<span class="visually-hidden">\(m(L("Forück")))</span></button>
        <button type="button" class="rund weiter" data-befehl="weiter">\(arrow("M9 5l7 7-7 7"))\(arrow("M6 6l12 12M18 6L6 18"))<span id="weiter-text" class="visually-hidden">\(m(L("Next")))</span></button>
        </div>
        <button type="button" class="beenden" id="beenden-oeffnen">\(m(L("Talk end")))</button>
        </section>
        <section id="ende" hidden aria-labelledby="ende-titel">
        <h1 id="ende-titel">\(m(L("Talk finished.")))</h1>
        </section>
        <div id="drawer" class="drawer" role="dialog" aria-modal="true" aria-labelledby="drawer-titel" hidden>
        <div id="drawer-balken" class="balken" aria-hidden="true"><span></span></div>
        <p id="drawer-titel" class="drawer-titel"></p>
        <div class="drawer-tasten">
        <button type="button" class="haupt" id="drawer-abbrechen">\(m(L("Cancel")))</button>
        <button type="button" id="drawer-jetzt">\(m(L("Now end")))</button>
        </div>
        </div>
        <div id="ansage" class="visually-hidden" aria-live="polite"></div>
        </main>
        <script src="fernbedienung.js"></script>
        </body>
        </html>
        """
    }

    public static let style = #"""
    :root { color-scheme: light dark; --grund: #f2f2f7; --flaeche: #ffffff; --text: #1c1c1e; --neben: #3a3a3c;
      --akzent: #0a58ca; --auf-akzent: #ffffff; --rand: #8e8e93; --warnung: #8a4b00; }
    @media (prefers-color-scheme: dark) {
      :root { --grund: #000000; --flaeche: #1c1c1e; --text: #f2f2f7; --neben: #c7c7cc; --akzent: #4c8dff; --auf-akzent: #000000;
        --rand: #8e8e93; --warnung: #ffb340; }
    }
    * { box-sizing: border-box; }
    [hidden] { display: none !important; }
    /* Follows the device's text size (Dynamic Type). */
    html { font: -apple-system-body; -webkit-text-size-adjust: 100%; }
    body { margin: 0; background: var(--grund); color: var(--text); font-family: -apple-system, system-ui, sans-serif; }
    main { min-height: 100dvh; padding: max(16px, env(safe-area-inset-top)) max(16px, env(safe-area-inset-right))
      max(16px, env(safe-area-inset-bottom)) max(16px, env(safe-area-inset-left)); max-width: 720px; margin: 0 auto;
      display: flex; flex-direction: column; }
    .visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
    button { font: inherit; min-height: 44px; border-radius: 16px; border: 2px solid var(--rand); background: var(--flaeche); color: var(--text); }
    button:focus-visible { outline: 4px solid var(--akzent); outline-offset: 2px; }

    /* Pairing: PIN in four boxes, below them a real input (VoiceOver, paste). */
    #kopplung { margin: auto 0; display: grid; gap: 12px; justify-items: center; text-align: center; }
    #kopplung h1 { font-size: 1.4em; margin: 0 0 8px; }
    form { display: grid; gap: 8px; justify-items: center; }
    label { font-weight: 700; }
    .hinweis { margin: 0 0 8px; color: var(--neben); }
    .pin-feld { position: relative; }
    .kaesten { display: grid; grid-template-columns: repeat(4, 56px); gap: 12px; pointer-events: none; }
    .kaesten span { height: 68px; display: grid; place-items: center; font-size: 2em; font-weight: 600;
      border: 2px solid var(--rand); border-radius: 12px; background: var(--flaeche); font-variant-numeric: tabular-nums; }
    .pin-feld:focus-within .kaesten span.aktiv { border-color: var(--akzent); box-shadow: 0 0 0 2px var(--akzent); }
    /* Invisible over the boxes; below 16 px Safari zooms into the page when typing. */
    #pin { font-size: 16px; position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; border: 0; caret-color: transparent; }
    .fehler:empty, .status:empty { display: none; }
    .fehler { margin: 8px 0 0; color: var(--warnung); font-weight: 600; }

    /* Control: large counter and times in the middle, round buttons below in the thumb's reach. */
    #steuerung { flex: 1; display: flex; flex-direction: column; gap: 16px; min-height: 0; }
    .status { margin: 0; padding: 8px 12px; border-radius: 8px; border: 2px solid var(--rand); background: var(--flaeche); }
    .anzeige { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; text-align: center; }
    .position { margin: 0; }
    .zaehler { font-size: clamp(3em, 18vmin, 6em); font-weight: 700; line-height: 1; font-variant-numeric: tabular-nums; }
    .zaehler .gesamt { font-size: 0.45em; font-weight: 600; color: var(--neben); }
    .zeiten { margin: 0; display: flex; flex-direction: column; align-items: center; gap: 2px; color: var(--neben); font-size: 1.15em; font-variant-numeric: tabular-nums; }
    .zeiten span:empty { display: none; }
    .zeiten .ueberzogen { color: var(--warnung); font-weight: 600; }
    .tasten { --gross: clamp(96px, 34vmin, 168px); display: flex; align-items: center; justify-content: center; gap: clamp(20px, 8vmin, 48px);
      padding-bottom: 8px; }
    .rund { min-height: 44px; border-radius: 50%; display: grid; place-items: center; padding: 0; transition: transform 0.08s ease-out; }
    .rund svg { width: 42%; height: 42%; }
    .rund.weiter { width: var(--gross); height: var(--gross); background: var(--akzent); color: var(--auf-akzent); border-color: var(--akzent); }
    .rund.zurueck { width: calc(var(--gross) * 0.62); height: calc(var(--gross) * 0.62); }
    .rund:active:not(:disabled) { transform: scale(0.92); filter: brightness(0.85); }
    .rund:disabled { opacity: 0.4; }
    /* On the last slide the large button shows „Beenden“ instead of the arrow. */
    .rund.weiter svg + svg, .rund.weiter.ende svg:first-of-type { display: none; }
    .rund.weiter.ende svg + svg { display: block; }
    .beenden { align-self: center; padding: 0 20px; color: var(--neben); border-width: 1px; }
    #ende { flex: 1; display: grid; place-items: center; text-align: center; }
    #ende h1 { font-size: 1.6em; margin: 0; }
    /* Drawer from below: the bar runs down, Cancel is the main action. */
    .drawer { position: fixed; left: 0; right: 0; bottom: 0; z-index: 10; background: var(--flaeche); border-top: 2px solid var(--rand);
      border-radius: 20px 20px 0 0; padding: 28px max(20px, env(safe-area-inset-right)) calc(max(16px, env(safe-area-inset-bottom)) + 28px)
      max(20px, env(safe-area-inset-left)); display: grid; gap: 20px; animation: drawer-hoch 0.22s ease-out; }
    @keyframes drawer-hoch { from { translate: 0 100%; } to { translate: 0 0; } }
    .drawer-titel { margin: 0; text-align: center; font-weight: 700; font-size: 1.2em; font-variant-numeric: tabular-nums; }
    .balken { height: 10px; border-radius: 5px; background: var(--grund); overflow: hidden; }
    .balken span { display: block; height: 100%; width: 100%; background: var(--akzent); }
    .drawer-tasten { display: grid; grid-template-columns: 2fr 1fr; gap: 12px; }
    .drawer-tasten button { min-height: 68px; font-weight: 600; }
    .drawer-tasten .haupt { background: var(--akzent); color: var(--auf-akzent); border-color: var(--akzent); }
    @media (prefers-reduced-motion: reduce) { .rund { transition: none; } .rund:active { transform: none; } .drawer { animation: none; } }
    /* Landscape: display on the left, buttons on the right. */
    @media (orientation: landscape) and (max-height: 500px) {
      #steuerung { flex-direction: row; align-items: center; }
      .anzeige { flex: 1; }
      .tasten { flex: 1; padding-bottom: 0; }
    }
    """#

    public static let script = #"""
    // Dev Deck – Fernbedienung (ADR 0020).
    (() => {
      "use strict";
      const texte = JSON.parse(document.getElementById("texte").textContent);
      const $ = (id) => document.getElementById(id);
      const setze = (vorlage, a, b) => vorlage.replace("{1}", a).replace("{2}", b ?? "");
      const pin = $("pin");
      const kaesten = [...document.querySelectorAll(".kaesten span")];
      let token = null;
      try { token = sessionStorage.getItem("devdeck-token"); } catch {}
      let zustand = null, quelle = null, sendet = false, beendet = false;
      const sekunden = 6;
      let ablauf = null, endeZeit = 0, anzeige = -1, fokusZurueck = null;

      function sage(text) {
        const ansage = $("ansage");
        ansage.textContent = "";
        requestAnimationFrame(() => { ansage.textContent = text; });
      }

      function merke(neu) {
        token = neu;
        try { neu ? sessionStorage.setItem("devdeck-token", neu) : sessionStorage.removeItem("devdeck-token"); } catch {}
      }

      function zeichneKaesten() {
        const ziffern = pin.value;
        kaesten.forEach((kasten, i) => {
          kasten.textContent = ziffern[i] ?? "";
          kasten.classList.toggle("aktiv", i === Math.min(ziffern.length, 3));
        });
      }

      function zeigeKopplung(meldung) {
        quelle?.close();
        quelle = null;
        zustand = null;
        $("steuerung").hidden = true;
        $("kopplung").hidden = false;
        $("kopplungsfehler").textContent = meldung || "";
        pin.value = "";
        zeichneKaesten();
        pin.focus();
      }

      const mmss = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;

      function zeit() {
        if (!zustand) return;
        const s = Math.max(0, Math.floor(Date.now() / 1000 - zustand.beginn));
        $("vergangen").textContent = setze(texte.vergangen, mmss(s));
        const rest = $("rest");
        if (zustand.zielzeitMinuten > 0) {
          const uebrig = zustand.zielzeitMinuten * 60 - s;
          rest.textContent = uebrig >= 0 ? setze(texte.noch, mmss(uebrig)) : setze(texte.ueberzogen, mmss(-uebrig));
          rest.classList.toggle("ueberzogen", uebrig < 0);
        } else {
          rest.textContent = "";
        }
      }

      function zeige(z) {
        const geaendert = zustand && z.ansage !== zustand.ansage;
        zustand = z;
        $("kopplung").hidden = true;
        $("steuerung").hidden = false;
        $("status").textContent = "";
        const zaehler = $("zaehler");
        zaehler.textContent = String(z.folie);
        const gesamt = document.createElement("span");
        gesamt.className = "gesamt";
        gesamt.textContent = ` / ${z.anzahl}`;
        zaehler.append(gesamt);
        $("position-text").textContent = setze(texte.position, z.folie, z.anzahl);
        // On the last slide the large button ends the talk instead of moving on.
        const letzte = z.folie >= z.anzahl;
        document.querySelector(".rund.weiter").classList.toggle("ende", letzte);
        document.querySelector(".rund.zurueck").disabled = z.folie <= 1;
        $("weiter-text").textContent = letzte ? texte.beendenKurz : texte.weiter;
        zeit();
        if (geaendert) sage(z.ansage);
      }

      function verbinde() {
        if (beendet) return;
        quelle?.close();
        quelle = new EventSource(`/ereignisse?t=${token}`);
        quelle.onmessage = (e) => zeige(JSON.parse(e.data));
        quelle.onerror = async () => {
          $("status").textContent = texte.getrennt;
          // If the token is no longer valid (new talk), the PIN must be entered again.
          try {
            const antwort = await fetch(`/zustand?t=${token}`, { cache: "no-store" });
            if (antwort.status === 403) { merke(null); zeigeKopplung(texte.neuKoppeln); }
          } catch {}
        };
      }

      async function befehl(name) {
        if (!token) return false;
        try {
          const antwort = await fetch(`/befehl?t=${token}&b=${name}`, { method: "POST" });
          if (antwort.status === 403) { merke(null); zeigeKopplung(texte.neuKoppeln); }
          return antwort.ok;
        } catch { $("status").textContent = texte.getrennt; return false; }
      }

      // Drawer from below: the talk ends by itself after the countdown, „Abbrechen“ stops it.
      function oeffneDrawer(von) {
        if (!$("drawer").hidden || beendet) return;
        fokusZurueck = von;
        endeZeit = Date.now() + sekunden * 1000;
        anzeige = -1;
        $("steuerung").inert = true;
        $("drawer").hidden = false;
        sage(setze(texte.beendenAnsage, sekunden));
        $("drawer-abbrechen").focus();
        tick();
        ablauf = setInterval(tick, 100);
      }

      function schliesseDrawer() {
        clearInterval(ablauf);
        ablauf = null;
        $("drawer").hidden = true;
        $("steuerung").inert = false;
        fokusZurueck?.focus();
      }

      function tick() {
        const rest = Math.max(0, endeZeit - Date.now());
        const ganz = Math.ceil(rest / 1000);
        if (ganz !== anzeige) { anzeige = ganz; $("drawer-titel").textContent = setze(texte.beendenTitel, ganz); }
        $("drawer-balken").firstElementChild.style.width = `${(rest / (sekunden * 1000)) * 100}%`;
        if (rest === 0) beendeJetzt();
      }

      async function beendeJetzt() {
        if (beendet) return;
        clearInterval(ablauf);
        ablauf = null;
        if (await befehl("beenden")) {
          beendet = true;
          quelle?.close();
          quelle = null;
          $("drawer").hidden = true;
          $("steuerung").inert = false;
          $("steuerung").hidden = true;
          $("ende").hidden = false;
          sage(texte.beendet);
        } else {
          schliesseDrawer();
        }
      }

      async function koppeln() {
        if (sendet || pin.value.length !== 4) return;
        sendet = true;
        try {
          const antwort = await fetch("/koppeln", { method: "POST", body: new URLSearchParams({ pin: pin.value }) });
          if (antwort.ok) { merke((await antwort.json()).token); pin.blur(); verbinde(); }
          else zeigeKopplung(antwort.status === 429 ? texte.gesperrt : texte.falschePin);
        } catch { zeigeKopplung(texte.getrennt); }
        sendet = false;
      }

      // Digits only; after the fourth one it connects immediately.
      pin.addEventListener("input", () => {
        pin.value = pin.value.replace(/\D/g, "").slice(0, 4);
        $("kopplungsfehler").textContent = "";
        zeichneKaesten();
        if (pin.value.length === 4) koppeln();
      });
      pin.addEventListener("focus", zeichneKaesten);
      $("kopplungsformular").addEventListener("submit", (e) => { e.preventDefault(); koppeln(); });

      document.addEventListener("click", (e) => {
        const knopf = e.target.closest("[data-befehl]");
        if (!knopf) return;
        if (knopf.dataset.befehl === "weiter" && zustand && zustand.folie >= zustand.anzahl) oeffneDrawer(knopf);
        else befehl(knopf.dataset.befehl);
      });
      $("beenden-oeffnen").addEventListener("click", (e) => oeffneDrawer(e.currentTarget));
      $("drawer-abbrechen").addEventListener("click", schliesseDrawer);
      $("drawer-jetzt").addEventListener("click", beendeJetzt);

      // With a keyboard (e.g. Bluetooth on the iPad): arrows as on the Mac.
      document.addEventListener("keydown", (e) => {
        if (!$("drawer").hidden) { if (e.key === "Escape") { schliesseDrawer(); e.preventDefault(); } return; }
        if (e.target.closest("input") || e.altKey || e.ctrlKey || e.metaKey) return;
        if (["ArrowRight", "PageDown"].includes(e.key)) {
          if (zustand && zustand.folie >= zustand.anzahl) oeffneDrawer(document.querySelector(".rund.weiter"));
          else befehl("weiter");
          e.preventDefault();
        }
        else if (["ArrowLeft", "PageUp"].includes(e.key)) { befehl("zurueck"); e.preventDefault(); }
      });

      document.addEventListener("visibilitychange", () => {
        if (document.visibilityState === "visible" && token && !beendet && (!quelle || quelle.readyState === 2)) verbinde();
      });

      setInterval(zeit, 1000);
      if (token) verbinde(); else zeigeKopplung();
    })();
    """#
}
