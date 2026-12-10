import Foundation
import Testing
@testable import DevDeckCore

/// Neue Regeln zu Struktur, Bildern und Links (ADR 0034).
@Suite("Struktur-Regeln")
struct StrukturRegelnTests {
    private func befunde(_ html: String, regel: RegelID) -> [Befund] {
        Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2>Titel</h2>" + html)).filter { $0.regel == regel }
    }

    // MARK: Absätze

    @Test func absatzMitDoppeltemUmbruchIstEinHinweis() {
        let b = befunde("<p>eins<br><br>zwei</p>", regel: .absaetze)
        #expect(b.count == 1 && b[0].stufe == .zuPruefen)
        #expect(befunde("<p>eins<br>zwei</p>", regel: .absaetze).isEmpty)
    }

    @Test func listenzeichenAmAnfangWerdenNichtMehrGemeldet() {
        // Die Erkennung von „-“, „•“ und „1.“ entfällt: Sie lieferte falsche Treffer (Gedankenstrich, „2. Quartal“).
        for text in ["- eins", "• eins", "1. eins", "* eins", "2) eins", "– Zitatgeber"] {
            #expect(befunde("<p>\(text)</p>", regel: .absaetze).isEmpty, "\(text)")
        }
    }

    @Test func textImDivOderSpanIstEinHinweis() {
        for html in ["<div>Ein Satz</div>", "<span>Ein Satz</span>", "<div><span>Ein Satz</span></div>", #"<div class="box">Text</div>"#] {
            let b = befunde(html, regel: .absaetze)
            #expect(b.count == 1 && b[0].stufe == .zuPruefen, "\(html)")
        }
        let div = befunde("<div>Ein Satz</div>", regel: .absaetze)
        #expect(div[0].meldung.contains("<div>") && div[0].meldung.contains("<p>"))
        // Ein verschachtelter Treffer wird einmal gemeldet, nicht je Element.
        #expect(befunde("<div>a <span>b</span> c</div>", regel: .absaetze).count == 1)
        #expect(befunde("<div>a</div><div>b</div>", regel: .absaetze).count == 2)
    }

    @Test func textAufObersterEbeneIstEinHinweis() {
        for html in ["Lose Zeile", #"<a href="https://example.org">Link ohne Absatz</a>"#, "<strong>Fett ohne Absatz</strong>"] {
            let b = befunde(html, regel: .absaetze)
            #expect(b.count == 1 && b[0].stufe == .zuPruefen, "\(html)")
        }
        #expect(befunde("Lose Zeile", regel: .absaetze)[0].meldung.contains("außerhalb"))
    }

    @Test func textInTextelementenIstInOrdnung() {
        let ordnung = [
            "<p>Text</p>", "<div><p>Text</p></div>", "<p><span>Text</span> und <strong>mehr</strong> <a href=\"x\">Link</a></p>",
            "<ul><li>Eins</li><li><span>Zwei</span></li></ul>", "<ol><li>Eins</li></ol>",
            "<table><tr><th>A</th></tr><tr><td>1</td></tr></table>",
            #"<figure><img src="medien/a.png" alt="x"><figcaption>Unterschrift</figcaption></figure>"#,
            "<pre><code>let a = 1</code></pre>", "<blockquote>Zitat</blockquote>", "<hgroup><h2>T</h2><p>U</p></hgroup>",
            "<dl><dt>A</dt><dd>B</dd></dl>", "<div>  \n </div>", "<p>a</p>\n<p>b</p>",
            #"<svg viewBox="0 0 10 10"><title>Kreis</title><text x="0" y="5">A</text></svg>"#,
            #"<video src="medien/a.mp4" controls>Das Video lässt sich nicht abspielen</video>"#,
            "<style>p { color: red; }</style>",
        ]
        for html in ordnung { #expect(befunde(html, regel: .absaetze).isEmpty, "\(html)") }
    }

    // MARK: Leere Elemente

    @Test func leereAbsaetzeSindEinHinweis() {
        #expect(befunde("<p></p>", regel: .leereElemente).first?.stufe == .zuPruefen)
        #expect(befunde("<p>&nbsp;</p>", regel: .leereElemente).count == 1)
        #expect(befunde("<h3> </h3>", regel: .leereElemente).isEmpty)
        #expect(befunde(#"<p><img src="medien/a.png" alt="Hund"></p>"#, regel: .leereElemente).isEmpty)
        #expect(befunde("<p>Text</p>", regel: .leereElemente).isEmpty)
    }

    @Test func leereUeberschriftenSindEinVerstoss() {
        #expect(befunde("<h3> </h3>", regel: .leereUeberschriften).first?.stufe == .verstoss)
        #expect(befunde("<h6></h6>", regel: .leereUeberschriften).count == 1)
        #expect(befunde("<h3>Text</h3>", regel: .leereUeberschriften).isEmpty)
        #expect(befunde("<p></p>", regel: .leereUeberschriften).isEmpty)
    }

    @Test func einBildInDerUeberschriftBrauchtEinenAlternativtext() {
        // Der Alternativtext ist der Inhalt der Überschrift; ohne ihn ist sie für Screenreader leer.
        #expect(befunde(#"<h3><img src="medien/a.png" alt="Logo"></h3>"#, regel: .leereUeberschriften).isEmpty)
        #expect(befunde(#"<h3><img src="medien/a.png" alt=""></h3>"#, regel: .leereUeberschriften).count == 1)
        #expect(befunde(#"<h3><img src="medien/a.png" alt="  "></h3>"#, regel: .leereUeberschriften).count == 1)
        #expect(befunde(#"<h3><svg viewBox="0 0 4 4"><title>Logo</title></svg></h3>"#, regel: .leereUeberschriften).isEmpty)
        #expect(befunde(#"<h3><svg viewBox="0 0 4 4" aria-label="Logo"></svg></h3>"#, regel: .leereUeberschriften).isEmpty)
        #expect(befunde(#"<h3><svg viewBox="0 0 4 4"></svg></h3>"#, regel: .leereUeberschriften).count == 1)
        // Ein Video, Audio oder ein Rahmen ergibt keinen Namen.
        #expect(befunde(#"<h3><video src="medien/a.mp4"></video></h3>"#, regel: .leereUeberschriften).count == 1)
        // Text und Bild zusammen: der Text genügt.
        #expect(befunde(#"<h3>Text <img src="medien/a.png" alt=""></h3>"#, regel: .leereUeberschriften).isEmpty)
    }

    @Test func auchEineLeereZweiteH2WirdGemeldet() {
        // Eine zweite, leere <h2> neben dem Titel; Folientitel zählt nur Überschriften mit Text und meldet sie nicht.
        let b = befunde("<h2></h2>", regel: .leereUeberschriften)
        #expect(b.count == 1 && b[0].stufe == .verstoss && b[0].meldung.contains("<h2>"))
        // Ist die einzige <h2> leer, meldet das schon die Regel Folientitel: keine doppelte Meldung.
        let ohneTitel = Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2></h2>"))
        #expect(ohneTitel.contains { $0.regel == .folientitel })
        #expect(!ohneTitel.contains { $0.regel == .leereUeberschriften })
    }

    // MARK: Bausteine

    @Test func ablaufBrauchtEineGeordneteListe() {
        #expect(befunde(#"<ul class="flow-horizontal"><li>a</li><li>b</li></ul>"#, regel: .bausteine).count == 1)
        #expect(befunde(#"<ol class="flow-horizontal"><li>a</li><li>b</li></ol>"#, regel: .bausteine).isEmpty)
    }

    @Test func hierarchieBrauchtEineUnterliste() {
        #expect(befunde(#"<ul class="hierarchy"><li>a</li></ul>"#, regel: .bausteine).count == 1)
        #expect(befunde(#"<ul class="hierarchy"><li>a<ul><li>b</li></ul></li></ul>"#, regel: .bausteine).isEmpty)
    }

    // MARK: Lesereihenfolge

    @Test func verschobeneReihenfolgeIstZuPruefen() {
        for css in ["<style>.a { position: absolute; }</style>", "<style>.a { flex-direction: row-reverse; }</style>"] {
            #expect(befunde(css, regel: .lesereihenfolge).first?.stufe == .zuPruefen, "\(css)")
        }
        #expect(befunde(#"<p style="order: 2">x</p>"#, regel: .lesereihenfolge).count == 1)
        #expect(befunde("<style>.a { color: inherit; }</style>", regel: .lesereihenfolge).isEmpty)
    }

    // MARK: Qualität des Alternativtexts

    @Test func schwacherAlternativtextIstZuPruefen() {
        for alt in ["Bild von einem Hund", "Image of a dog", "foto.png", String(repeating: "wort ", count: 30)] {
            #expect(befunde(#"<img src="medien/a.png" alt="\#(alt)">"#, regel: .alternativtextQualitaet).first?.stufe == .zuPruefen, "\(alt)")
        }
        #expect(befunde(#"<img src="medien/a.png" alt="Hund im Park">"#, regel: .alternativtextQualitaet).isEmpty)
        #expect(befunde(#"<img src="medien/a.png" alt="">"#, regel: .alternativtextQualitaet).isEmpty)
    }

    // MARK: Bewegung

    @Test func blinkenIstEinVerstoss() {
        #expect(befunde("<blink>x</blink>", regel: .bewegung).count == 1)
    }
}
