import Foundation

// Fernbedienung im lokalen Netz (ADR 0020): Ein Gerät mit Browser steuert den Vortrag.
// Hier liegt alles, was sich ohne Netz prüfen lässt – Anfragen lesen, Wege, Kopplung, Zustand und Seite.
// Der Server (`FernbedienungServer`) verbindet es mit dem Netz.

// MARK: - HTTP

/// Eine HTTP/1.1-Anfrage, so weit die Fernbedienung sie braucht.
public struct HTTPAnfrage: Equatable, Sendable {
    public let methode: String
    public let pfad: String
    public let query: [String: String]
    public let koepfe: [String: String]
    public let koerper: Data

    public enum Ergebnis: Equatable, Sendable {
        case fertig(HTTPAnfrage, verbraucht: Int)
        case unvollstaendig
        case ungueltig
    }

    static let maxKopf = 16 * 1024
    static let maxKoerper = 4 * 1024

    public func kopf(_ name: String) -> String? { koepfe[name.lowercased()] }

    /// Felder eines Formulars (`application/x-www-form-urlencoded`).
    public var formular: [String: String] { Self.felder(String(decoding: koerper, as: UTF8.self)) }

    /// Liest eine Anfrage vom Anfang der Daten; wartet, bis Kopf und Körper vollständig sind.
    public static func lies(_ daten: Data) -> Ergebnis {
        let trenner = Data("\r\n\r\n".utf8)
        guard let ende = daten.range(of: trenner) else {
            return daten.count > maxKopf ? .ungueltig : .unvollstaendig
        }
        guard ende.lowerBound <= maxKopf,
              let kopfText = String(data: daten[daten.startIndex..<ende.lowerBound], encoding: .utf8) else { return .ungueltig }
        var zeilen = kopfText.components(separatedBy: "\r\n")
        let start = zeilen.removeFirst().split(separator: " ")
        guard start.count == 3, start[2].hasPrefix("HTTP/1."), start[1].hasPrefix("/") else { return .ungueltig }
        var koepfe: [String: String] = [:]
        for zeile in zeilen {
            guard let doppelpunkt = zeile.firstIndex(of: ":") else { return .ungueltig }
            koepfe[zeile[..<doppelpunkt].lowercased()] = zeile[zeile.index(after: doppelpunkt)...].trimmingCharacters(in: .whitespaces)
        }
        let laenge = koepfe["content-length"].flatMap(Int.init) ?? 0
        guard (0...maxKoerper).contains(laenge) else { return .ungueltig }
        let koerperStart = ende.upperBound
        guard daten.distance(from: koerperStart, to: daten.endIndex) >= laenge else { return .unvollstaendig }
        let koerper = daten[koerperStart..<daten.index(koerperStart, offsetBy: laenge)]
        let ziel = start[1].split(separator: "?", maxSplits: 1, omittingEmptySubsequences: false)
        let anfrage = HTTPAnfrage(methode: String(start[0]), pfad: String(ziel[0]),
                                  query: ziel.count > 1 ? felder(String(ziel[1])) : [:],
                                  koepfe: koepfe, koerper: Data(koerper))
        return .fertig(anfrage, verbraucht: daten.distance(from: daten.startIndex, to: koerperStart) + laenge)
    }

    static func felder(_ text: String) -> [String: String] {
        var ergebnis: [String: String] = [:]
        for paar in text.split(separator: "&") {
            let teile = paar.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            func dekodiert(_ s: Substring) -> String {
                String(s).replacingOccurrences(of: "+", with: " ").removingPercentEncoding ?? String(s)
            }
            ergebnis[dekodiert(teile[0])] = teile.count > 1 ? dekodiert(teile[1]) : ""
        }
        return ergebnis
    }
}

/// Eine Antwort; jede schließt die Verbindung (außer dem Ereignisstrom).
public struct HTTPAntwort: Sendable {
    public var status: Int
    public var typ: String
    public var inhalt: Data

    public init(status: Int, typ: String = "text/plain; charset=utf-8", inhalt: Data = Data()) {
        self.status = status
        self.typ = typ
        self.inhalt = inhalt
    }

    static let statusText = [200: "OK", 204: "No Content", 400: "Bad Request", 403: "Forbidden", 404: "Not Found",
                             405: "Method Not Allowed", 429: "Too Many Requests", 503: "Service Unavailable"]

    /// Nur Quellen vom Mac selbst, keine Einbettung in fremde Seiten.
    static let sicherheitskoepfe = [
        "Cache-Control: no-store",
        "Content-Security-Policy: default-src 'self'; img-src 'self'; connect-src 'self'; frame-ancestors 'none'",
        "X-Content-Type-Options: nosniff",
        "Referrer-Policy: no-referrer",
    ]

    public var daten: Data {
        var kopf = "HTTP/1.1 \(status) \(Self.statusText[status] ?? "OK")\r\n"
        kopf += "Content-Type: \(typ)\r\nContent-Length: \(inhalt.count)\r\nConnection: close\r\n"
        kopf += Self.sicherheitskoepfe.map { $0 + "\r\n" }.joined() + "\r\n"
        return Data(kopf.utf8) + inhalt
    }

    /// Kopf des Ereignisstroms (Server-Sent Events); danach folgen Ereignisse, bis eine Seite trennt.
    public static var ereignisstromKopf: Data {
        Data(("HTTP/1.1 200 OK\r\nContent-Type: text/event-stream\r\nConnection: keep-alive\r\n"
              + sicherheitskoepfe.map { $0 + "\r\n" }.joined() + "\r\n").utf8)
    }
}

// MARK: - Fernbedienung

public enum Fernbedienung {
    /// Die Seite kann vor, zurück und den Vortrag beenden – kompakt, und nichts vom Inhalt geht übers Netz.
    public enum Befehl: String, Equatable, Sendable { case weiter, zurueck, beenden }

    public enum Route: Equatable, Sendable {
        case seite, skript, stil
        /// Antwort auf die PIN: das Token oder `nil` bei falscher PIN.
        case koppeln(String?)
        case gesperrt
        case zustand, ereignisse
        case befehl(Befehl)
        case verboten, nichtGefunden, falscheMethode
    }

    /// Neue zufällige PIN; die App erzeugt sie selbst (ADR 0020).
    public static func neuePIN() -> String {
        var zufall = SystemRandomNumberGenerator()
        return String(format: "%04d", Int.random(in: 0..<10_000, using: &zufall))
    }

    /// Eine PIN hat genau vier Ziffern (ADR 0020).
    public static func pinGueltig(_ pin: String) -> Bool {
        pin.count == 4 && pin.unicodeScalars.allSatisfy { ("0"..."9").contains($0) }
    }

    /// Kopplung eines Vortrags: die PIN aus den Einstellungen und ein Token, das nur für diesen Vortrag gilt.
    public struct Kopplung: Sendable {
        public let token: String
        let pin: String
        var fehlversuche = 0
        static let maxFehlversuche = 10

        public init(pin: String) {
            var zufall = SystemRandomNumberGenerator()
            self.init(token: (0..<16).map { _ in String(format: "%02x", UInt8.random(in: .min ... .max, using: &zufall)) }.joined(),
                      pin: pin)
        }

        init(token: String, pin: String) {
            self.token = token
            self.pin = pin
        }

        func passt(token kandidat: String?) -> Bool {
            guard let kandidat else { return false }
            return Fernbedienung.gleich(kandidat, token)
        }
    }

    /// Vergleich in konstanter Zeit, damit die Antwortzeit nichts über das Geheimnis verrät.
    static func gleich(_ a: String, _ b: String) -> Bool {
        let x = Array(a.utf8), y = Array(b.utf8)
        guard x.count == y.count else { return false }
        return zip(x, y).reduce(0) { $0 | ($1.0 ^ $1.1) } == 0
    }

    /// Ordnet eine Anfrage einem Weg zu. Ohne gültiges Token gibt es nur die Seite und die PIN-Eingabe.
    public static func route(_ anfrage: HTTPAnfrage, kopplung: inout Kopplung) -> Route {
        let get = anfrage.methode == "GET", post = anfrage.methode == "POST"
        switch anfrage.pfad {
        case "/": return get ? .seite : .falscheMethode
        case "/fernbedienung.js": return get ? .skript : .falscheMethode
        case "/fernbedienung.css": return get ? .stil : .falscheMethode
        case "/koppeln":
            guard post else { return .falscheMethode }
            guard kopplung.fehlversuche < Kopplung.maxFehlversuche else { return .gesperrt }
            let pin = (anfrage.formular["pin"] ?? "").filter { !$0.isWhitespace }
            if gleich(pin, kopplung.pin) { return .koppeln(kopplung.token) }
            kopplung.fehlversuche += 1
            return .koppeln(nil)
        default: break
        }
        guard kopplung.passt(token: anfrage.query["t"]) else { return .verboten }
        switch anfrage.pfad {
        case "/zustand": return get ? .zustand : .falscheMethode
        case "/ereignisse": return get ? .ereignisse : .falscheMethode
        case "/befehl":
            // Nur per POST: ein vorgeladener Link darf nichts auslösen.
            guard post else { return .falscheMethode }
            return anfrage.query["b"].flatMap(Befehl.init(rawValue:)).map(Route.befehl) ?? .nichtGefunden
        default: return .nichtGefunden
        }
    }

    // MARK: Zustand

    /// Was die Seite vom Vortrag zeigt: Position und Zeit. Weder Notizen noch Folieninhalt –
    /// die Verbindung ist nicht verschlüsselt (ADR 0020).
    public struct Zustand: Codable, Equatable, Sendable {
        /// Nummer der Folie (ab 1).
        public let folie: Int
        public let anzahl: Int
        /// Ansage für VoiceOver beim Wechsel, wie auf dem Mac.
        public let ansage: String
        /// Beginn des Vortrags in Sekunden seit 1970.
        public let beginn: Double
        public let zielzeitMinuten: Int

        public init(vortrag: Vortrag, beginn: Date, zielzeitMinuten: Int) {
            folie = vortrag.folie + 1
            anzahl = vortrag.deck.slides.count
            ansage = vortrag.ansage
            self.beginn = beginn.timeIntervalSince1970
            self.zielzeitMinuten = zielzeitMinuten
        }
    }

    public static func json(_ zustand: Zustand) -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(zustand)) ?? Data("{}".utf8)
    }

    /// Ein Ereignis im Strom: eine Zeile JSON.
    public static func ereignis(_ zustand: Zustand) -> Data {
        Data("data: ".utf8) + json(zustand) + Data("\n\n".utf8)
    }

    /// Hält die Verbindung offen, ohne etwas anzuzeigen.
    public static let lebenszeichen = Data(":\n\n".utf8)

    // MARK: Seite

    /// Texte der Seite in der Sprache der App; `{1}` und `{2}` setzt das Skript ein.
    public static var texte: [String: String] {
        [
            "position": L("Folie \("{1}") von \("{2}")"),
            "vergangen": L("\("{1}") vergangen"),
            "noch": L("\("{1}") übrig"),
            "ueberzogen": L("\("{1}") überzogen"),
            "getrennt": L("Verbindung getrennt – wird wiederhergestellt …"),
            "falschePin": L("Falsche PIN. Bitte noch einmal."),
            "gesperrt": L("Zu viele falsche PINs. Starte den Vortrag neu, um es erneut zu versuchen."),
            "neuKoppeln": L("Der Vortrag wurde beendet oder neu gestartet. Gib die PIN erneut ein."),
            "weiter": L("Weiter"),
            "beendenKurz": L("Beenden"),
            "beendenTitel": L("Vortrag endet in \("{1}")"),
            "beendenAnsage": L("Vortrag endet in \("{1}") Sekunden. Abbrechen oder jetzt beenden."),
            "beendet": L("Vortrag beendet."),
        ]
    }

    private static func m(_ text: String) -> String { FolienGeruest.maskiert(text) }

    /// Pfeil als eingebettetes SVG – keine Schrift und keine Datei von außen.
    private static func pfeil(_ pfad: String) -> String {
        #"<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="\#(pfad)" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>"#
    }

    public static var seite: String {
        let sprache = String(Lokalisierung.sprache.prefix(2)).lowercased()
        // JSON im HTML: „<“ maskieren, damit kein </script> den Block beendet.
        let texteJSON = (try? JSONSerialization.data(withJSONObject: texte, options: [.sortedKeys]))
            .map { String(decoding: $0, as: UTF8.self).replacingOccurrences(of: "<", with: "\\u003c") } ?? "{}"
        return """
        <!doctype html>
        <html lang="\(m(sprache))">
        <head>
        <meta charset="utf-8">
        <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
        <meta name="color-scheme" content="light dark">
        <title>\(m(L("Fernbedienung"))) – \(m(Produkt.name))</title>
        <link rel="stylesheet" href="fernbedienung.css">
        </head>
        <body>
        <script type="application/json" id="texte">\(texteJSON)</script>
        <main>
        <section id="kopplung" hidden aria-labelledby="kopplung-titel">
        <h1 id="kopplung-titel">\(m(L("Mit dem Mac verbinden")))</h1>
        <form id="kopplungsformular">
        <label for="pin">PIN</label>
        <p id="pin-hinweis" class="hinweis">\(m(L("Steht in Dev Deck unter Einstellungen ▸ Präsentieren.")))</p>
        <div class="pin-feld">
        <input id="pin" name="pin" type="text" inputmode="numeric" pattern="[0-9]*" maxlength="4" autocomplete="off" aria-describedby="pin-hinweis kopplungsfehler" required>
        <div class="kaesten" aria-hidden="true"><span></span><span></span><span></span><span></span></div>
        </div>
        <p id="kopplungsfehler" class="fehler" role="alert"></p>
        </form>
        </section>
        <section id="steuerung" hidden aria-labelledby="position">
        <h1 class="visually-hidden">\(m(L("Fernbedienung")))</h1>
        <p id="status" class="status" role="status"></p>
        <div class="anzeige">
        <p id="position" class="position"><span id="zaehler" class="zaehler" aria-hidden="true"></span><span id="position-text" class="visually-hidden"></span></p>
        <p class="zeiten"><span id="vergangen"></span><span id="rest"></span></p>
        </div>
        <div class="tasten">
        <button type="button" class="rund zurueck" data-befehl="zurueck">\(pfeil("M15 5l-7 7 7 7"))<span class="visually-hidden">\(m(L("Zurück")))</span></button>
        <button type="button" class="rund weiter" data-befehl="weiter">\(pfeil("M9 5l7 7-7 7"))\(pfeil("M6 6l12 12M18 6L6 18"))<span id="weiter-text" class="visually-hidden">\(m(L("Weiter")))</span></button>
        </div>
        <button type="button" class="beenden" id="beenden-oeffnen">\(m(L("Vortrag beenden")))</button>
        </section>
        <section id="ende" hidden aria-labelledby="ende-titel">
        <h1 id="ende-titel">\(m(L("Vortrag beendet.")))</h1>
        </section>
        <div id="drawer" class="drawer" role="dialog" aria-modal="true" aria-labelledby="drawer-titel" hidden>
        <div id="drawer-balken" class="balken" aria-hidden="true"><span></span></div>
        <p id="drawer-titel" class="drawer-titel"></p>
        <div class="drawer-tasten">
        <button type="button" class="haupt" id="drawer-abbrechen">\(m(L("Abbrechen")))</button>
        <button type="button" id="drawer-jetzt">\(m(L("Jetzt beenden")))</button>
        </div>
        </div>
        <div id="ansage" class="visually-hidden" aria-live="polite"></div>
        </main>
        <script src="fernbedienung.js"></script>
        </body>
        </html>
        """
    }

    public static let stil = #"""
    :root { color-scheme: light dark; --grund: #f2f2f7; --flaeche: #ffffff; --text: #1c1c1e; --neben: #3a3a3c;
      --akzent: #0a58ca; --auf-akzent: #ffffff; --rand: #8e8e93; --warnung: #8a4b00; }
    @media (prefers-color-scheme: dark) {
      :root { --grund: #000000; --flaeche: #1c1c1e; --text: #f2f2f7; --neben: #c7c7cc; --akzent: #4c8dff; --auf-akzent: #000000;
        --rand: #8e8e93; --warnung: #ffb340; }
    }
    * { box-sizing: border-box; }
    [hidden] { display: none !important; }
    /* Folgt der Textgröße des Geräts (Dynamic Type). */
    html { font: -apple-system-body; -webkit-text-size-adjust: 100%; }
    body { margin: 0; background: var(--grund); color: var(--text); font-family: -apple-system, system-ui, sans-serif; }
    main { min-height: 100dvh; padding: max(16px, env(safe-area-inset-top)) max(16px, env(safe-area-inset-right))
      max(16px, env(safe-area-inset-bottom)) max(16px, env(safe-area-inset-left)); max-width: 720px; margin: 0 auto;
      display: flex; flex-direction: column; }
    .visually-hidden { position: absolute; width: 1px; height: 1px; overflow: hidden; clip: rect(0 0 0 0); white-space: nowrap; }
    button { font: inherit; min-height: 44px; border-radius: 16px; border: 2px solid var(--rand); background: var(--flaeche); color: var(--text); }
    button:focus-visible { outline: 4px solid var(--akzent); outline-offset: 2px; }

    /* Kopplung: PIN in vier Kästen, darunter eine echte Eingabe (VoiceOver, Einfügen). */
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
    /* Unsichtbar über den Kästen; unter 16 px zoomt Safari beim Tippen in die Seite. */
    #pin { font-size: 16px; position: absolute; inset: 0; width: 100%; height: 100%; opacity: 0; border: 0; caret-color: transparent; }
    .fehler:empty, .status:empty { display: none; }
    .fehler { margin: 8px 0 0; color: var(--warnung); font-weight: 600; }

    /* Steuerung: großer Zähler und Zeiten in der Mitte, runde Tasten darunter im Bereich des Daumens. */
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
    /* Auf der letzten Folie zeigt die große Taste „Beenden“ statt des Pfeils. */
    .rund.weiter svg + svg, .rund.weiter.ende svg:first-of-type { display: none; }
    .rund.weiter.ende svg + svg { display: block; }
    .beenden { align-self: center; padding: 0 20px; color: var(--neben); border-width: 1px; }
    #ende { flex: 1; display: grid; place-items: center; text-align: center; }
    #ende h1 { font-size: 1.6em; margin: 0; }
    /* Drawer von unten: Balken läuft ab, Abbrechen ist die Hauptaktion. */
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
    /* Quer: Anzeige links, Tasten rechts. */
    @media (orientation: landscape) and (max-height: 500px) {
      #steuerung { flex-direction: row; align-items: center; }
      .anzeige { flex: 1; }
      .tasten { flex: 1; padding-bottom: 0; }
    }
    """#

    public static let skript = #"""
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
        // Auf der letzten Folie führt die große Taste zum Beenden statt weiter.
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
          // Gilt das Token nicht mehr (neuer Vortrag), muss die PIN erneut her.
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

      // Drawer von unten: Der Vortrag endet nach dem Countdown von selbst, „Abbrechen“ hält ihn auf.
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

      // Nur Ziffern; nach der vierten wird sofort verbunden.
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

      // Mit Tastatur (z. B. Bluetooth am iPad): Pfeile wie auf dem Mac.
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
