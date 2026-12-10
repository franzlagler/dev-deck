import Foundation
import Testing
@testable import DevDeckCore

/// Getönte Callouts: die Bezeichnung steckt im Symbol, das die App davorsetzt (ADR 0026).
@Suite("Callout-Varianten")
struct CalloutVariantenTests {
    private func dokument(_ html: String, sprache: String = "de") -> String {
        let slide = Slide(id: "s", html: "<h2>T</h2>" + html)
        return FolienGeruest.dokument(fuer: slide, in: Deck(sprache: sprache, slides: [slide]))
    }

    @Test func regel14GibtEsNichtMehr() {
        #expect(!RegelID.allCases.map(\.rawValue).contains("14"))
        // Ein Callout ohne Bezeichnung ist kein Befund – die App setzt sie selbst.
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: #"<h2>T</h2><div class="callout-warning"><p>Vorsicht mit dem Cache.</p></div>"#)).isEmpty)
    }

    @Test func einElementMitDialog() {
        // Ein Eintrag „Callout“; die Variante wählt man im Dialog (wie beim Code-Block).
        #expect(FolienElement.callout.name == "Callout")
        #expect(FolienElement.callout.gruppe == "Bausteine")
        #expect(FolienElement.callout.brauchtDialog)
        #expect(FolienElement.callout.html(in: Deck(sprache: "de", slides: [])) == nil)
        for suche in ["callout", "warning", "warnung", "fehler", "info", "hinweis"] {
            #expect(FolienElement.suche(suche) == [.callout], "\(suche)")
        }
        #expect(CalloutVariante.allCases.map(\.name) == ["Info", "Erfolg", "Warnung", "Fehler"])
        #expect(CalloutVariante.allCases.map(\.rawValue) == ["info", "success", "warning", "error"])
    }

    @Test func htmlOhneBezeichnung() {
        let de = Deck(sprache: "de", slides: [])
        #expect(FolienElement.callout(.warnung, text: "", in: de) == "<div class=\"callout-warning\">\n  <p>Text des Hinweises</p>\n</div>")
        let en = Deck(sprache: "en", slides: [])
        #expect(FolienElement.callout(.fehler, text: "", in: en) == "<div class=\"callout-error\">\n  <p>Text of the callout</p>\n</div>")
        for variante in CalloutVariante.allCases {
            #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + FolienElement.callout(variante, text: "", in: de))).isEmpty, "\(variante)")
        }
    }

    @Test func eigenerTextWirdMaskiert() {
        let de = Deck(sprache: "de", slides: [])
        #expect(FolienElement.callout(.info, text: "  Nutze <pre> & <code>  ", in: de)
                == "<div class=\"callout-info\">\n  <p>Nutze &lt;pre&gt; &amp; &lt;code&gt;</p>\n</div>")
    }

    @Test func textWieInDenNotizen() {
        // Der Editor im Dialog schreibt Markdown wie die Notizen: Absätze, Listen, fett, kursiv.
        let de = Deck(sprache: "de", slides: [])
        #expect(FolienElement.callout(.info, text: "**Neu** in *Swift 6*\n\n- Typed throws\n- Sendable-Prüfung", in: de)
                == "<div class=\"callout-info\">\n  <p><strong>Neu</strong> in <em>Swift 6</em></p>\n  <ul><li>Typed throws</li><li>Sendable-Prüfung</li></ul>\n</div>")
        #expect(Regelwerk.standard.pruefe(Slide(id: "s", html: "<h2>T</h2>" + FolienElement.callout(.info, text: "- a\n- b", in: de))).isEmpty)
    }

    @Test func symbolMitBezeichnungInDerSpracheDesDecks() {
        #expect(dokument(#"<div class="callout-error"><p>Typ ist nicht Sendable</p></div>"#)
            .contains(#"<div class="callout-error"><span class="callout-symbol" role="img" aria-label="Fehler"></span><p>Typ ist nicht Sendable</p></div>"#))
        #expect(dokument(#"<div class="callout-warning box"><p>x</p></div>"#, sprache: "en")
            .contains(#"<div class="callout-warning box"><span class="callout-symbol" role="img" aria-label="Warning"></span>"#))
        for (klasse, name) in [("info", "Info"), ("success", "Erfolg")] {
            #expect(dokument("<div class='callout-\(klasse)'><p>x</p></div>").contains(#"aria-label="\#(name)""#), "\(klasse)")
        }
    }

    @Test func nurEchteCalloutsBekommenEinSymbol() {
        // Andere Klassen, neutrale Callouts und Code bleiben unberührt.
        for html in [#"<div class="callout"><p>x</p></div>"#, #"<div class="my-callout-info"><p>x</p></div>"#,
                     #"<pre><code>&lt;div class="callout-info"&gt;</code></pre>"#] {
            #expect(!dokument(html).contains("callout-symbol\""), "\(html)")
        }
    }

    @Test func hinweiseUntereinanderHabenAbstand() {
        #expect(FolienGeruest.folienStil.contains(".callout { margin: 0 0 var(--space-block); }"))
    }

    @Test func gestaltungAusTokens() {
        let stil = FolienGeruest.folienStil
        // Der Streifen ist ein innerer Schatten: Er folgt dem Eckenradius des Themes auf allen vier Ecken.
        #expect(stil.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) { color: var(--color-text); border-radius: var(--radius);"))
        #expect(!stil.contains("border-left: 8px solid;"))
        #expect(stil.contains("@media (forced-colors: active) { :is(.callout-info, .callout-success, .callout-warning, .callout-error) { border: 1px solid CanvasText; border-left-width: 4px; } }"))
        for v in ["info", "success", "warning", "error"] {
            #expect(stil.contains(".callout-\(v) { background: var(--color-\(v)-surface); box-shadow: inset 4px 0 0 var(--color-\(v)); }"), "\(v)")
        }
        #expect(stil.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) a { color: var(--color-link); }"))
        #expect(stil.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) :is(h3, h4, h5) { color: var(--color-heading); }"))
    }

    @Test func symbolIstEinEigenesElement() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) { position: relative; padding-left: calc(var(--space-block) + 4px + 1.6em); }"))
        #expect(stil.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) > .callout-symbol { position: absolute; left: calc(var(--space-block) + 4px);"))
        for v in ["info", "success", "warning", "error"] {
            #expect(stil.contains(".callout-\(v) > .callout-symbol { background: var(--color-\(v)); -webkit-mask: url(\"data:image/svg+xml,"), "\(v)")
        }
        #expect(!stil.contains(".callout-info::before"))
        // Im Kontrastmodus bliebe die Fläche sonst leer: Das Symbol zeigt dann die Variante in der Textfarbe des Systems.
        #expect(stil.contains("@media (forced-colors: active) { :is(.callout-info, .callout-success, .callout-warning, .callout-error) > .callout-symbol { forced-color-adjust: none; background: CanvasText; } }"))
    }

    @Test func textfassungNenntDieBezeichnung() {
        let slide = Slide(id: "a", html: #"<h2>A</h2><div class="callout-info"><p>x</p></div>"#)
        let text = Textfassung.html(fuer: Deck(sprache: "de", slides: [slide]), mitNotizen: false)
        #expect(text.contains("<strong>Info:</strong>"))
        #expect(!text.contains("callout-symbol"))
    }

    @Test func agentSchreibtKeineBezeichnung() {
        #expect(AgentKontext.systemPrompt.contains(#"class="callout-warning""#))
        #expect(!AgentKontext.systemPrompt.contains("<strong>Warnung:</strong>"))
    }
}

/// Eine Klasse je Variante (ADR 0023).
@Suite("Callout als eine Klasse")
struct CalloutEineKlasseTests {
    @Test func alteKombinationWirdBeimOeffnenUebernommen() {
        #expect(Klassen.migriert(#"<div class="callout warning"><p>x</p></div>"#) == #"<div class="callout-warning"><p>x</p></div>"#)
        #expect(Klassen.migriert(#"<div class="info callout"><p>x</p></div>"#) == #"<div class="callout-info"><p>x</p></div>"#)
        #expect(Klassen.migriert(#"<div class="box callout success"><p>x</p></div>"#) == #"<div class="box callout-success"><p>x</p></div>"#)
        // Neutrales callout ohne Variante bleibt; Varianten allein (ohne callout) auch.
        #expect(Klassen.migriert(#"<div class="callout"><p>x</p></div>"#) == #"<div class="callout"><p>x</p></div>"#)
        #expect(Klassen.migriert(#"<li class="info">x</li>"#) == #"<li class="info">x</li>"#)
    }

    @Test func katalogKenntNurDieNeuenKlassen() {
        let namen = Klassen.katalog.map(\.name)
        #expect(Array(namen.filter { $0.hasPrefix("callout") }) == ["callout-info", "callout-success", "callout-warning", "callout-error"])
        for alt in ["callout", "info", "success", "warning", "error"] { #expect(!namen.contains(alt), "\(alt)") }
    }

    @Test func bisherigeBezeichnungEntfaellt() {
        // Sonst hörte man sie doppelt: einmal vom Symbol, einmal im Text (ADR 0026).
        #expect(Klassen.migriert(#"<div class="callout-warning"><p><strong>Warnung:</strong> Cache leeren</p></div>"#)
                == #"<div class="callout-warning"><p>Cache leeren</p></div>"#)
        #expect(Klassen.migriert(#"<div class="callout-error">\#n  <p><b>Error</b> Build failed</p>\#n</div>"#)
                == "<div class=\"callout-error\">\n  <p>Build failed</p>\n</div>")
        #expect(Klassen.migriert(#"<div class="callout warning"><p><strong>Warning:</strong> x</p></div>"#)
                == #"<div class="callout-warning"><p>x</p></div>"#)
        // Eine andere Hervorhebung am Anfang bleibt, ebenso eine Bezeichnung einer anderen Variante.
        #expect(Klassen.migriert(#"<div class="callout-info"><p><strong>Neu:</strong> x</p></div>"#)
                == #"<div class="callout-info"><p><strong>Neu:</strong> x</p></div>"#)
        #expect(Klassen.migriert(#"<div class="callout-info"><p><strong>Fehler:</strong> x</p></div>"#)
                == #"<div class="callout-info"><p><strong>Fehler:</strong> x</p></div>"#)
    }
}
