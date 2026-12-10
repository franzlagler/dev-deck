import Foundation
import Testing
@testable import DevDeckCore

@Suite("Englische Klassen")
struct KlassenTests {
    @Test func alteKlassenWerdenUmbenannt() {
        let alt = #"<ol class="ablauf senkrecht"><li class="akzent">A</li></ol><ul class="gruppe"><li>B</li></ul><ul class="hierarchie"><li>C</li></ul><div class="kasten">D</div>"#
        #expect(Klassen.migriert(alt) == #"<ol class="flow-vertical"><li><mark>A</mark></li></ol><ul class="group-horizontal"><li>B</li></ul><ul class="hierarchy"><li>C</li></ul><div class="box">D</div>"#)
    }

    @Test func gestaltungsklassenWerdenUmbenannt() {
        let alt = #"<div class="spalten"><div class="flaeche">1</div><div class="hinweis">2</div></div><div class="kacheln"></div><p class="gedaempft">x</p>"#
        #expect(Klassen.migriert(alt) == #"<div class="columns"><div class="box">1</div><div class="callout">2</div></div><div class="columns"></div><p class="muted">x</p>"#)
    }

    @Test func eigeneKlassenUndTextBleiben() {
        #expect(Klassen.migriert(#"<p class="mein-stil spalten">Hinweis: ablauf und kasten</p>"#)
                == #"<p class="mein-stil columns">Hinweis: ablauf und kasten</p>"#)
        #expect(Klassen.migriert(#"<code class="language-swift">let ablauf = 1</code>"#)
                == #"<code class="language-swift">let ablauf = 1</code>"#)
    }

    @Test func einfacheAnfuehrungszeichen() {
        #expect(Klassen.migriert("<div class='kasten akzent'>x</div>") == "<div class='box'>x</div>")
    }

    @Test func deckWirdBeimOeffnenMigriert() throws {
        let alt = Deck(sprache: "de", slides: [Slide(id: "a", html: #"<h2>A</h2><div class="kasten">x</div>"#)])
        let geladen = try Deck(package: alt.package())
        #expect(geladen.slides[0].html == #"<h2>A</h2><div class="box">x</div>"#)
    }

    @Test func schrittAttributWirdUmbenannt() {
        #expect(Klassen.migriert(#"<pre><code class="language-swift" data-schritte="1 | 2">x</code></pre>"#)
                == #"<pre><code class="language-swift" data-steps="1 | 2">x</code></pre>"#)
    }

    @Test func ueberfluessigeRolleBeiDekorativenBildernFaelltWeg() {
        #expect(Klassen.migriert(#"<img src="medien/a.png" alt="" role="presentation">"#) == #"<img src="medien/a.png" alt="">"#)
        #expect(Klassen.migriert(#"<img class="background" src="medien/a.png" alt="" role="presentation">"#)
                == #"<img class="background" src="medien/a.png" alt="">"#)
        // Mit Textalternative oder bei anderen Elementen bleibt alles, wie es ist.
        #expect(Klassen.migriert(#"<img src="a.png" alt="Logo">"#) == #"<img src="a.png" alt="Logo">"#)
        #expect(Klassen.migriert(#"<table role="presentation"><tr><td>A</td></tr></table>"#) == #"<table role="presentation"><tr><td>A</td></tr></table>"#)
    }

    @Test func maskierterCodeBleibtUnveraendert() {
        let code = #"<pre><code class="language-html">&lt;div class="kasten" data-schritte="1"&gt;</code></pre>"#
        #expect(Klassen.migriert(code) == code)
    }

    // MARK: visually-hidden

    @Test func unsichtbarerFolientitelErfuelltRegel1() {
        let slide = Slide(id: "z", html: #"<h2 class="visually-hidden">Zitat von Grace Hopper</h2><blockquote><p>…</p></blockquote>"#)
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
        #expect(slide.folientitel == "Zitat von Grace Hopper")
    }

    @Test func visuallyHiddenIstImGeruest() {
        let slide = Slide(id: "z", html: "<h2>T</h2>")
        let html = FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
        #expect(html.contains(".visually-hidden {"))
        #expect(html.contains("clip: rect(0 0 0 0)"))
    }

    @Test func befundOhneTitelNenntUnsichtbarenTitel() {
        let befunde = Regelwerk.standard.pruefe(Slide(id: "z", html: "<blockquote><p>Zitat</p></blockquote>"))
        #expect(befunde.first?.meldung.contains(#"class="visually-hidden""#) == true)
    }

    @Test func agentKenntDieEnglischenKlassen() {
        let prompt = AgentKontext.systemPrompt
        for klasse in ["flow-horizontal", "flow-vertical", "group-horizontal", "group-vertical", "hierarchy", "box", "columns", "columns-2-1", "columns-1-2", "muted", "callout", "push-bottom", "visually-hidden"] {
            #expect(prompt.contains("class=\"\(klasse)") || prompt.contains(" \(klasse)\"") || prompt.contains("\"\(klasse)\""), "\(klasse)")
        }
        for alt in Klassen.umbenannt.keys {
            #expect(!prompt.contains("\"\(alt)\""), "\(alt)")
            #expect(!prompt.contains("class=\"\(alt)"), "\(alt)")
        }
        for alt in ["wide-left", "wide-right", "class=\"flow\"", "class=\"group\"", "flow vertical", "accent"] {
            #expect(!prompt.contains(alt), "\(alt)")
        }
        #expect(prompt.contains("<li><mark>"))
    }
}

/// Eine Klasse je Variante, Hervorheben mit `<mark>` (ADR 0024).
@Suite("Eine Klasse je Variante")
struct EineKlasseJeVarianteTests {
    @Test func spaltenMitAnteilen() {
        #expect(Klassen.migriert(#"<div class="columns wide-left">x</div>"#) == #"<div class="columns-2-1">x</div>"#)
        #expect(Klassen.migriert(#"<div class="wide-right columns push-bottom">x</div>"#) == #"<div class="columns-1-2 push-bottom">x</div>"#)
        #expect(Klassen.migriert(#"<div class="columns">x</div>"#) == #"<div class="columns">x</div>"#)
        // Ohne columns hatten die Zusätze keine Wirkung; sie bleiben als eigene Klassen.
        #expect(Klassen.migriert(#"<div class="wide-left">x</div>"#) == #"<div class="wide-left">x</div>"#)
    }

    @Test func ablaufUndGruppeHabenImmerEineRichtung() {
        #expect(Klassen.migriert(#"<ol class="flow">"#) == #"<ol class="flow-horizontal">"#)
        #expect(Klassen.migriert(#"<ol class="flow vertical">"#) == #"<ol class="flow-vertical">"#)
        #expect(Klassen.migriert(#"<ol class="vertical flow size-lg">"#) == #"<ol class="flow-vertical size-lg">"#)
        #expect(Klassen.migriert(#"<ul class="group">"#) == #"<ul class="group-horizontal">"#)
        // Neue Namen bleiben, wie sie sind.
        for neu in ["flow-horizontal", "flow-vertical", "group-horizontal", "group-vertical", "columns-2-1", "columns-1-2"] {
            #expect(Klassen.migriert(#"<ul class="\#(neu)">"#) == #"<ul class="\#(neu)">"#, "\(neu)")
        }
        #expect(Klassen.migriert(#"<p class="vertical">x</p>"#) == #"<p class="vertical">x</p>"#)
    }

    @Test func hervorgehobenerEintragBekommtMark() {
        #expect(Klassen.migriert(#"<ol class="flow"><li>A</li><li class="accent">B</li></ol>"#)
                == #"<ol class="flow-horizontal"><li>A</li><li><mark>B</mark></li></ol>"#)
        // Weitere Klassen bleiben; Leerraum steht außerhalb von mark.
        #expect(Klassen.migriert("<li class=\"accent muted\">\n  B <code>x</code>\n</li>")
                == "<li class=\"muted\">\n  <mark>B <code>x</code></mark>\n</li>")
        // In einer Hierarchie nur der Text vor der Unterliste – er wird zum Knoten.
        #expect(Klassen.migriert(#"<ul class="hierarchy"><li class="akzent">Wurzel<ul><li>Kind</li></ul></li></ul>"#)
                == #"<ul class="hierarchy"><li><mark>Wurzel</mark><ul><li>Kind</li></ul></li></ul>"#)
        // Ohne Text bleibt nur die Klasse weg.
        #expect(Klassen.migriert(#"<li class="accent"></li>"#) == "<li></li>")
    }

    @Test func blockinhaltBekommtKeinMark() {
        // mark darf nur Text umschließen; ein Absatz im Eintrag verliert die Hervorhebung.
        #expect(Klassen.migriert(#"<li class="accent"><p>A</p></li>"#) == "<li><p>A</p></li>")
    }

    @Test func hervorgehobenerKastenVerliertDieKlasse() {
        #expect(Klassen.migriert(#"<div class="box accent"><p>x</p></div>"#) == #"<div class="box"><p>x</p></div>"#)
        #expect(Klassen.migriert(#"<p class="accent">x</p>"#) == "<p>x</p>")
    }

    @Test func codeBleibtUnberuehrt() {
        let code = #"<pre><code class="language-xml">&lt;li class="accent"&gt;A&lt;/li&gt; &lt;ol class="flow"&gt;</code></pre>"#
        #expect(Klassen.migriert(code) == code)
    }
}
