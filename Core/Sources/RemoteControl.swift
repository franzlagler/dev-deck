import Foundation

// Remote control on the local network (ADR 0020): a device with a browser controls the talk.
// Everything that can be tested without a network lives here – reading requests, routes, pairing, state and page.
// The server (`RemoteControlServer`) connects it to the network.

// MARK: - HTTP

/// An HTTP/1.1 request, as far as the remote control needs it.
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

// MARK: - Remote control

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
        case "/remote.js": return get ? .script : .wrongMethod
        case "/remote.css": return get ? .style : .wrongMethod
        case "/pair":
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
        case "/state": return get ? .state : .wrongMethod
        case "/events": return get ? .events : .wrongMethod
        case "/command":
            // Only via POST: a prefetched link must not trigger anything.
            guard post else { return .wrongMethod }
            return request.query["c"].flatMap(Command.init(rawValue:)).map(Route.command) ?? .notFound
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
            "position": L("Folie \("{1}") from \("{2}")"),
            "elapsed": L("\("{1}") elapsed"),
            "remaining": L("\("{1}") übrig"),
            "overdue": L("\("{1}") überzogen"),
            "disconnected": L("Verbindung getrennt – wird wiederhergestellt …"),
            "wrongPin": L("Falsche PIN. Bitte noch einmal."),
            "locked": L("Zu viele falsche PINs. Starte den Vortrag neu, um es erneut zu versuchen."),
            "pairAgain": L("Der Vortrag wurde beendet oder neu gestartet. Gib die PIN erneut ein."),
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
        <title>\(m(L("Fernbedienung"))) – \(m(Product.name))</title>
        <link rel="stylesheet" href="remote.css">
        </head>
        <body>
        <script type="application/json" id="texts">\(textsJSON)</script>
        <main>
        <section id="pairing" hidden aria-labelledby="pairing-title">
        <h1 id="pairing-title">\(m(L("Mit dem Mac verbinden")))</h1>
        <form id="pairing-form">
        <label for="pin">PIN</label>
        <p id="pin-hint" class="hint">\(m(L("Steht in Dev Deck unter Einstellungen ▸ Präsentieren.")))</p>
        <div class="pin-field">
        <input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="4" autocomplete="off" aria-describedby="pin-hint pairing-error" required>
        <div class="boxes" aria-hidden="true"><span></span><span></span><span></span><span></span></div>
        </div>
        <p id="pairing-error" class="error" role="alert"></p>
        </form>
        </section>
        <section id="controls" hidden aria-labelledby="position">
        <h1 class="visually-hidden">\(m(L("Fernbedienung")))</h1>
        <p id="status" class="status" role="status"></p>
        <div class="display">
        <p id="position" class="position"><span id="counter" class="counter" aria-hidden="true"></span><span id="position-text" class="visually-hidden"></span></p>
        <p class="times"><span id="elapsed"></span><span id="rest"></span></p>
        </div>
        <div class="buttons">
        <button type="button" class="round back" data-command="back">\(arrow("M15 5l-7 7 7 7"))<span class="visually-hidden">\(m(L("Zurück")))</span></button>
        <button type="button" class="round next" data-command="next">\(arrow("M9 5l7 7-7 7"))\(arrow("M6 6l12 12M18 6L6 18"))<span id="next-text" class="visually-hidden">\(m(L("Weiter")))</span></button>
        </div>
        <button type="button" class="end" id="end-open">\(m(L("Vortrag beenden")))</button>
        </section>
        <section id="finished" hidden aria-labelledby="finished-title">
        <h1 id="finished-title">\(m(L("Vortrag beendet.")))</h1>
        </section>
        <div id="drawer" class="drawer" role="dialog" aria-modal="true" aria-labelledby="drawer-title" hidden>
        <div id="drawer-bar" class="bar" aria-hidden="true"><span></span></div>
        <p id="drawer-title" class="drawer-title"></p>
        <div class="drawer-buttons">
        <button type="button" class="primary" id="drawer-cancel">\(m(L("Abbrechen")))</button>
        <button type="button" id="drawer-now">\(m(L("Jetzt beenden")))</button>
        </div>
        </div>
        <div id="announcement" class="visually-hidden" aria-live="polite"></div>
        </main>
        <script src="remote.js"></script>
        </body>
        </html>
        """
    }

    public static let style = #"""
    :root { color-scheme: light dark; --ground: #f2f2f7; --surface: #ffffff; --text: #1c1c1e; --secondary: #3a3a3c;
      --accent: #0a58ca; --on-accent: #ffffff; --border: #8e8e93; --warning: #8a4b00; }
    @media (prefers-color-scheme: dark) {
      :root { --ground: #000000; --surface: #1c1c1e; --text: #f2f2f7; --secondary: #c7c7cc; --accent: #4c8dff; --on-accent: #000000;
        --border: #8e8e93; --warning: #ffb340; }
    }
    * { box-sizing: border-box; }
    [hidden] { display: none !important; }
    /* Follows the device's text size (Dynamic Type). */
    html { font: -apple-system-body; -webkit-text-size-adjust: 100%; }
    body { margin: 0; background: var(--ground); color: var(--text); font-family: -apple-system, system-ui, sans-serif; }
    main { min-height: 100dvh; padding: max(16px, env(safe-area-inset-top)) max(16px, env(safe-area-inset-right))
      max(16px, env(safe-area-inset-bottom)) max(16px, env(safe-area-inset-left)); max-width: 720px; margin: 0 auto;
      display: flex; flex-direction: column; }
    .visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
    button { font: inherit; min-height: 44px; border-radius: 16px; border: 2px solid var(--border); background: var(--surface); color: var(--text); }
    button:focus-visible { outline: 4px solid var(--accent); outline-offset: 2px; }

    /* Pairing: PIN in four boxes, below them a real input (VoiceOver, paste). */
    #pairing { margin: auto 0; display: grid; gap: 12px; justify-items: center; text-align: center; }
    #pairing h1 { font-size: 1.4em; margin: 0 0 8px; }
    form { display: grid; gap: 8px; justify-items: center; }
    label { font-weight: 700; }
    .hint { margin: 0 0 8px; color: var(--secondary); }
    .pin-field { position: relative; }
    .boxes { display: grid; grid-template-columns: repeat(4, 56px); gap: 12px; pointer-events: none; }
    .boxes span { height: 68px; display: grid; place-items: center; font-size: 2em; font-weight: 600;
      border: 2px solid var(--border); border-radius: 12px; background: var(--surface); font-variant-numeric: tabular-nums; }
    .pin-field:focus-within .boxes span.active { border-color: var(--accent); box-shadow: 0 0 0 2px var(--accent); }
    /* Invisible over the boxes; below 16 px Safari zooms into the page when typing. */
    #pin { font-size: 16px; position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; border: 0; caret-color: transparent; }
    .error:empty, .status:empty { display: none; }
    .error { margin: 8px 0 0; color: var(--warning); font-weight: 600; }

    /* Control: large counter and times in the middle, round buttons below in the thumb's reach. */
    #controls { flex: 1; display: flex; flex-direction: column; gap: 16px; min-height: 0; }
    .status { margin: 0; padding: 8px 12px; border-radius: 8px; border: 2px solid var(--border); background: var(--surface); }
    .display { flex: 1; display: flex; flex-direction: column; align-items: center; justify-content: center; gap: 8px; text-align: center; }
    .position { margin: 0; }
    .counter { font-size: clamp(3em, 18vmin, 6em); font-weight: 700; line-height: 1; font-variant-numeric: tabular-nums; }
    .counter .total { font-size: 0.45em; font-weight: 600; color: var(--secondary); }
    .times { margin: 0; display: flex; flex-direction: column; align-items: center; gap: 2px; color: var(--secondary); font-size: 1.15em; font-variant-numeric: tabular-nums; }
    .times span:empty { display: none; }
    .times .overdue { color: var(--warning); font-weight: 600; }
    .buttons { --large: clamp(96px, 34vmin, 168px); display: flex; align-items: center; justify-content: center; gap: clamp(20px, 8vmin, 48px);
      padding-bottom: 8px; }
    .round { min-height: 44px; border-radius: 50%; display: grid; place-items: center; padding: 0; transition: transform 0.08s ease-out; }
    .round svg { width: 42%; height: 42%; }
    .round.next { width: var(--large); height: var(--large); background: var(--accent); color: var(--on-accent); border-color: var(--accent); }
    .round.back { width: calc(var(--large) * 0.62); height: calc(var(--large) * 0.62); }
    .round:active:not(:disabled) { transform: scale(0.92); filter: brightness(0.85); }
    .round:disabled { opacity: 0.4; }
    /* On the last slide the large button shows "End" instead of the arrow. */
    .round.next svg + svg, .round.next.final svg:first-of-type { display: none; }
    .round.next.final svg + svg { display: block; }
    .end { align-self: center; padding: 0 20px; color: var(--secondary); border-width: 1px; }
    #finished { flex: 1; display: grid; place-items: center; text-align: center; }
    #finished h1 { font-size: 1.6em; margin: 0; }
    /* Drawer from below: the bar runs down, Cancel is the main action. */
    .drawer { position: fixed; left: 0; right: 0; bottom: 0; z-index: 10; background: var(--surface); border-top: 2px solid var(--border);
      border-radius: 20px 20px 0 0; padding: 28px max(20px, env(safe-area-inset-right)) calc(max(16px, env(safe-area-inset-bottom)) + 28px)
      max(20px, env(safe-area-inset-left)); display: grid; gap: 20px; animation: drawer-up 0.22s ease-out; }
    @keyframes drawer-up { from { translate: 0 100%; } to { translate: 0 0; } }
    .drawer-title { margin: 0; text-align: center; font-weight: 700; font-size: 1.2em; font-variant-numeric: tabular-nums; }
    .bar { height: 10px; border-radius: 5px; background: var(--ground); overflow: hidden; }
    .bar span { display: block; height: 100%; width: 100%; background: var(--accent); }
    .drawer-buttons { display: grid; grid-template-columns: 2fr 1fr; gap: 12px; }
    .drawer-buttons button { min-height: 68px; font-weight: 600; }
    .drawer-buttons .primary { background: var(--accent); color: var(--on-accent); border-color: var(--accent); }
    @media (prefers-reduced-motion: reduce) { .round { transition: none; } .round:active { transform: none; } .drawer { animation: none; } }
    /* Landscape: display on the left, buttons on the right. */
    @media (orientation: landscape) and (max-height: 500px) {
      #controls { flex-direction: row; align-items: center; }
      .display { flex: 1; }
      .buttons { flex: 1; padding-bottom: 0; }
    }
    """#

    public static let script = #"""
    // Dev Deck – remote control (ADR 0020).
    (() => {
      "use strict";
      const texts = JSON.parse(document.getElementById("texts").textContent);
      const $ = (id) => document.getElementById(id);
      const fill = (vorlage, a, b) => vorlage.replace("{1}", a).replace("{2}", b ?? "");
      const pin = $("pin");
      const boxes = [...document.querySelectorAll(".boxes span")];
      let token = null;
      try { token = sessionStorage.getItem("devdeck-token"); } catch {}
      let state = null, source = null, sending = false, ended = false;
      const seconds = 6;
      let timer = null, endTime = 0, display = -1, returnFocus = null;

      function announce(text) {
        const announcement = $("announcement");
        announcement.textContent = "";
        requestAnimationFrame(() => { announcement.textContent = text; });
      }

      function remember(neu) {
        token = neu;
        try { neu ? sessionStorage.setItem("devdeck-token", neu) : sessionStorage.removeItem("devdeck-token"); } catch {}
      }

      function drawBoxes() {
        const digits = pin.value;
        boxes.forEach((box, i) => {
          box.textContent = digits[i] ?? "";
          box.classList.toggle("active", i === Math.min(digits.length, 3));
        });
      }

      function showPairing(message) {
        source?.close();
        source = null;
        state = null;
        $("controls").hidden = true;
        $("pairing").hidden = false;
        $("pairing-error").textContent = message || "";
        pin.value = "";
        drawBoxes();
        pin.focus();
      }

      const mmss = (s) => `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;

      function updateTimes() {
        if (!state) return;
        const s = Math.max(0, Math.floor(Date.now() / 1000 - state.start));
        $("elapsed").textContent = fill(texts.elapsed, mmss(s));
        const rest = $("rest");
        if (state.targetTimeMinutes > 0) {
          const left = state.targetTimeMinutes * 60 - s;
          rest.textContent = left >= 0 ? fill(texts.remaining, mmss(left)) : fill(texts.overdue, mmss(-left));
          rest.classList.toggle("overdue", left < 0);
        } else {
          rest.textContent = "";
        }
      }

      function show(z) {
        const changed = state && z.announcement !== state.announcement;
        state = z;
        $("pairing").hidden = true;
        $("controls").hidden = false;
        $("status").textContent = "";
        const counter = $("counter");
        counter.textContent = String(z.slide);
        const total = document.createElement("span");
        total.className = "total";
        total.textContent = ` / ${z.count}`;
        counter.append(total);
        $("position-text").textContent = fill(texts.position, z.slide, z.count);
        // On the last slide the large button ends the talk instead of moving on.
        const last = z.slide >= z.count;
        document.querySelector(".round.next").classList.toggle("final", last);
        document.querySelector(".round.back").disabled = z.slide <= 1;
        $("next-text").textContent = last ? texts.endShort : texts.next;
        updateTimes();
        if (changed) announce(z.announcement);
      }

      function connect() {
        if (ended) return;
        source?.close();
        source = new EventSource(`/events?t=${token}`);
        source.onmessage = (e) => show(JSON.parse(e.data));
        source.onerror = async () => {
          $("status").textContent = texts.disconnected;
          // If the token is no longer valid (new talk), the PIN must be entered again.
          try {
            const response = await fetch(`/state?t=${token}`, { cache: "no-store" });
            if (response.status === 403) { remember(null); showPairing(texts.pairAgain); }
          } catch {}
        };
      }

      async function sendCommand(name) {
        if (!token) return false;
        try {
          const response = await fetch(`/command?t=${token}&c=${name}`, { method: "POST" });
          if (response.status === 403) { remember(null); showPairing(texts.pairAgain); }
          return response.ok;
        } catch { $("status").textContent = texts.disconnected; return false; }
      }

      // Drawer from below: the talk ends by itself after the countdown, "Cancel" stops it.
      function openDrawer(from) {
        if (!$("drawer").hidden || ended) return;
        returnFocus = from;
        endTime = Date.now() + seconds * 1000;
        display = -1;
        $("controls").inert = true;
        $("drawer").hidden = false;
        announce(fill(texts.endAnnouncement, seconds));
        $("drawer-cancel").focus();
        tick();
        timer = setInterval(tick, 100);
      }

      function closeDrawer() {
        clearInterval(timer);
        timer = null;
        $("drawer").hidden = true;
        $("controls").inert = false;
        returnFocus?.focus();
      }

      function tick() {
        const rest = Math.max(0, endTime - Date.now());
        const whole = Math.ceil(rest / 1000);
        if (whole !== display) { display = whole; $("drawer-title").textContent = fill(texts.endTitle, whole); }
        $("drawer-bar").firstElementChild.style.width = `${(rest / (seconds * 1000)) * 100}%`;
        if (rest === 0) endNow();
      }

      async function endNow() {
        if (ended) return;
        clearInterval(timer);
        timer = null;
        if (await sendCommand("end")) {
          ended = true;
          source?.close();
          source = null;
          $("drawer").hidden = true;
          $("controls").inert = false;
          $("controls").hidden = true;
          $("finished").hidden = false;
          announce(texts.finished);
        } else {
          closeDrawer();
        }
      }

      async function pair() {
        if (sending || pin.value.length !== 4) return;
        sending = true;
        try {
          const response = await fetch("/pair", { method: "POST", body: new URLSearchParams({ pin: pin.value }) });
          if (response.ok) { remember((await response.json()).token); pin.blur(); connect(); }
          else showPairing(response.status === 429 ? texts.locked : texts.wrongPin);
        } catch { showPairing(texts.disconnected); }
        sending = false;
      }

      // Digits only; after the fourth one it connects immediately.
      pin.addEventListener("input", () => {
        pin.value = pin.value.replace(/\D/g, "").slice(0, 4);
        $("pairing-error").textContent = "";
        drawBoxes();
        if (pin.value.length === 4) pair();
      });
      pin.addEventListener("focus", drawBoxes);
      $("pairing-form").addEventListener("submit", (e) => { e.preventDefault(); pair(); });

      document.addEventListener("click", (e) => {
        const button = e.target.closest("[data-command]");
        if (!button) return;
        if (button.dataset.command === "next" && state && state.slide >= state.count) openDrawer(button);
        else sendCommand(button.dataset.command);
      });
      $("end-open").addEventListener("click", (e) => openDrawer(e.currentTarget));
      $("drawer-cancel").addEventListener("click", closeDrawer);
      $("drawer-now").addEventListener("click", endNow);

      // With a keyboard (e.g. Bluetooth on the iPad): arrows as on the Mac.
      document.addEventListener("keydown", (e) => {
        if (!$("drawer").hidden) { if (e.key === "Escape") { closeDrawer(); e.preventDefault(); } return; }
        if (e.target.closest("input") || e.altKey || e.ctrlKey || e.metaKey) return;
        if (["ArrowRight", "PageDown"].includes(e.key)) {
          if (state && state.slide >= state.count) openDrawer(document.querySelector(".round.next"));
          else sendCommand("next");
          e.preventDefault();
        }
        else if (["ArrowLeft", "PageUp"].includes(e.key)) { sendCommand("back"); e.preventDefault(); }
      });

      document.addEventListener("visibilitychange", () => {
        if (document.visibilityState === "visible" && token && !ended && (!source || source.readyState === 2)) connect();
      });

      setInterval(updateTimes, 1000);
      if (token) connect(); else showPairing();
    })();
    """#
}
