import Foundation
import Testing
@testable import DevDeckCore

/// Einrückung im HTML-Editor: zwei Leerzeichen je Ebene. `|` markiert den Cursor, `[` … `]` eine Auswahl.
@Suite("Einrückung im HTML-Editor")
struct EinrueckungTests {
    /// Zerlegt eine Vorgabe mit `|` bzw. `[` `]` in Text und Auswahl.
    private func vorgabe(_ s: String) -> (String, NSRange) {
        var text = s as NSString
        if text.range(of: "|").location != NSNotFound {
            let ort = text.range(of: "|").location
            return (text.replacingCharacters(in: NSRange(location: ort, length: 1), with: ""), NSRange(location: ort, length: 0))
        }
        let anfang = text.range(of: "[").location
        text = text.replacingCharacters(in: NSRange(location: anfang, length: 1), with: "") as NSString
        let ende = text.range(of: "]").location
        text = text.replacingCharacters(in: NSRange(location: ende, length: 1), with: "") as NSString
        return (text as String, NSRange(location: anfang, length: ende - anfang))
    }

    /// Wendet eine Bearbeitung an und schreibt das Ergebnis wieder mit `|` bzw. `[` `]`.
    private func ergebnis(_ text: String, _ b: Einrueckung.Bearbeitung?) -> String? {
        guard let b else { return nil }
        let neu = (text as NSString).replacingCharacters(in: b.bereich, with: b.ersatz) as NSString
        if b.auswahl.length == 0 {
            return neu.replacingCharacters(in: b.auswahl, with: "|")
        }
        let mitEnde = neu.replacingCharacters(in: NSRange(location: NSMaxRange(b.auswahl), length: 0), with: "]") as NSString
        return mitEnde.replacingCharacters(in: NSRange(location: b.auswahl.location, length: 0), with: "[")
    }

    private func neueZeile(_ s: String) -> String? {
        let (text, auswahl) = vorgabe(s)
        return ergebnis(text, Einrueckung.zeilenumbruch(in: text, auswahl: auswahl))
    }

    // MARK: Zeilenumbruch

    /// Return setzt nur einen Zeilenumbruch: keine übernommene Einrückung, keine Ebene nach einem Tag, kein Aufteilen.
    /// Eingerückt wird mit Tab oder dem Knopf „HTML einrücken“.
    @Test func returnSetztNurEinenZeilenumbruch() {
        #expect(neueZeile("<ul>\n  <li>Eins</li>|") == "<ul>\n  <li>Eins</li>\n|")
        #expect(neueZeile("<p>Text|</p>") == "<p>Text\n|</p>")
        #expect(neueZeile("<ul>|") == "<ul>\n|")
        #expect(neueZeile(#"  <div class="columns">|"#) == "  <div class=\"columns\">\n|")
        #expect(neueZeile("<div>|</div>") == "<div>\n|</div>")
        #expect(neueZeile("  <ul>|</ul>") == "  <ul>\n|</ul>")
    }

    @Test func imCodeBlockAuchNur() {
        #expect(neueZeile(#"<pre><code class="language-xml">&lt;div&gt;|"#) == "<pre><code class=\"language-xml\">&lt;div&gt;\n|")
        #expect(neueZeile("<pre><code>func a() {\n    let b = 1|") == "<pre><code>func a() {\n    let b = 1\n|")
        #expect(neueZeile("<pre><code><span>|</span>") == "<pre><code><span>\n|</span>")
    }

    @Test func ersetztDieAuswahl() {
        #expect(neueZeile("<ul>[weg]") == "<ul>\n|")
    }

    // MARK: Tab und Umschalt-Tab

    private func tab(_ s: String) -> String? {
        let (text, auswahl) = vorgabe(s)
        return ergebnis(text, Einrueckung.einruecken(in: text, auswahl: auswahl))
    }

    private func umschaltTab(_ s: String) -> String? {
        let (text, auswahl) = vorgabe(s)
        return ergebnis(text, Einrueckung.ausruecken(in: text, auswahl: auswahl))
    }

    @Test func tabOhneAuswahlFuegtEineEbeneEin() {
        #expect(tab("<p>|</p>") == "<p>  |</p>")
    }

    @Test func tabRuecktAlleZeilenDerAuswahlEin() {
        #expect(tab("<ul>\n[<li>A</li>\n<li>B</li>]\n</ul>") == "<ul>\n[  <li>A</li>\n  <li>B</li>]\n</ul>")
        // Auch eine Auswahl innerhalb einer Zeile rückt die Zeile ein, statt Text zu ersetzen.
        #expect(tab("<p>[Text]</p>") == "  <p>[Text]</p>")
    }

    @Test func zeileNachDemAuswahlendeAmZeilenanfangBleibt() {
        #expect(tab("[<li>A</li>\n]<li>B</li>") == "[  <li>A</li>\n]<li>B</li>")
    }

    @Test func leereZeilenBleibenLeer() {
        #expect(tab("[<p>A</p>\n\n<p>B</p>]") == "[  <p>A</p>\n\n  <p>B</p>]")
        #expect(tab("<p>A</p>\n[\n]") == nil)
    }

    @Test func umschaltTabRuecktAus() {
        #expect(umschaltTab("<ul>\n  [<li>A</li>\n    <li>B</li>]\n</ul>") == "<ul>\n[<li>A</li>\n  <li>B</li>]\n</ul>")
        #expect(umschaltTab("    <p>|Text</p>") == "  <p>|Text</p>")
        #expect(umschaltTab(" <p>|A</p>") == "<p>|A</p>")
        #expect(umschaltTab("\t<p>|A</p>") == "<p>|A</p>")
    }

    @Test func umschaltTabOhneEinrueckungAendertNichts() {
        #expect(umschaltTab("<p>|A</p>") == nil)
    }

    // MARK: Schließendes Tag

    private func tippe(_ zeichen: String, _ s: String) -> String? {
        let (text, auswahl) = vorgabe(s)
        return ergebnis(text, Einrueckung.eingabe(zeichen, in: text, auswahl: auswahl))
    }

    @Test func schliessendesTagRuecktEineEbeneAus() {
        #expect(tippe("/", "<ul>\n  <li>A</li>\n  <|") == "<ul>\n  <li>A</li>\n</|")
    }

    @Test func sonstBleibtDieEingabeUnveraendert() {
        #expect(tippe("/", "<ul>\n  <li>A<|") == nil)
        #expect(tippe("/", "<|") == nil)
        #expect(tippe("a", "  <|") == nil)
        #expect(tippe("/", "<pre><code>\n  <|") == nil)
    }
}
