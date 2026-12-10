import Testing
@testable import DevDeckCore

@Suite("Bausteine im Gerüst")
struct BausteineTests {
    private func dokument(_ html: String) -> String {
        let slide = Slide(id: "s", html: "<h2>T</h2>" + html)
        return FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
    }

    // MARK: Ablauf

    @Test func ablaufBehaeltListenansage() {
        let html = dokument(#"<ol class="flow-horizontal"><li>A</li><li>B</li></ol>"#)
        #expect(html.contains(#"<ol class="flow-horizontal" role="list">"#))
    }

    @Test func vorhandeneRolleWirdNichtVerdoppelt() {
        let html = dokument(#"<ul class="group-vertical" role="list"><li>A</li></ul>"#)
        #expect(html.contains(#"<ul class="group-vertical" role="list">"#))
        #expect(!html.contains(#"role="list" role="list""#))
    }

    @Test func pfeileSindFuerScreenreaderStumm() {
        // Die Pfeile sind gezeichnete Flächen ohne Text: Es gibt nichts, was ein Screenreader vorlesen könnte.
        let html = dokument("")
        #expect(!html.contains(#"content: "→""#))
        #expect(!html.contains(#"content: "↓""#))
        #expect(!html.contains(#"content: "↑""#))
        #expect(html.contains(#"> li + li::before, .cycle > li + li::before { content: "";"#))
    }

    @Test func ulUndOlSehenGleichAus() {
        let html = dokument("")
        #expect(html.contains(":is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li"))
        #expect(!html.contains("ol.flow"))
        #expect(!html.contains("ul.group"))
    }

    @Test func jedeListeBehaeltIhreListenansage() {
        // Eigene Aufzählungszeichen statt list-style: WebKit braucht dann role="list" für die Ansage.
        #expect(dokument("<ul><li>A</li></ul>").contains(#"<ul role="list"><li>A</li></ul>"#))
        #expect(dokument("<ol><li>A</li></ol>").contains(#"<ol role="list"><li>A</li></ol>"#))
    }

    // MARK: Hierarchie

    @Test func hierarchieVerpacktTexteInKnoten() {
        let html = dokument("<ul class=\"hierarchy\"><li>App<ul><li>Core</li><li>Helfer</li></ul></li></ul>")
        #expect(html.contains(#"<ul class="hierarchy" role="list"><li><span class="node">App</span><ul role="list"><li><span class="node">Core</span></li><li><span class="node">Helfer</span></li></ul></li></ul>"#))
    }

    @Test func hierarchieBehaeltMarkupUndMaskierung() {
        let html = dokument(#"<ul class="hierarchy"><li><strong>A &amp; B</strong> <code>&lt;T&gt;</code><ol><li class="x">C</li></ol></li></ul>"#)
        #expect(html.contains(#"<span class="node"><strong>A &amp; B</strong> <code>&lt;T&gt;</code></span>"#))
        #expect(html.contains(#"<ol role="list"><li class="x"><span class="node">C</span></li></ol>"#))
    }

    @Test func hierarchieTextBleibtFuerScreenreaderGleich() {
        let original = "<ul class=\"hierarchy\"><li>App<ul><li>Core</li></ul></li></ul>"
        let fragment = HTMLFragment(Bausteine.bereite(original))
        #expect(fragment.wurzel.text == HTMLFragment(original).wurzel.text)
    }

    // MARK: Gestaltung

    @Test func gestaltungNutztBestehendeTokens() {
        let html = dokument("")
        for klasse in [".flow-horizontal", ".flow-vertical", ".group-horizontal", ".group-vertical", ".hierarchy", ".box", "mark {"] {
            #expect(html.contains(klasse), "\(klasse)")
        }
        #expect(html.contains("border: var(--border-width) solid var(--color-box-border)"))
        #expect(html.contains("background: var(--color-accent)"))
        #expect(html.contains("color: var(--color-on-accent)"))
    }

    @Test func bausteineErzeugenKeineBefunde() {
        let slide = Slide(id: "s", html: """
        <h2>T</h2>
        <ol class="flow-horizontal"><li>A</li><li><mark>B</mark></li></ol>
        <ul class="group-vertical"><li>X <mark>Y</mark></li></ul>
        <ul class="hierarchy"><li>App<ul><li>Core</li></ul></li></ul>
        <div class="box"><p>Hinweis</p></div>
        """)
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
    }

    // MARK: Hervorheben (ADR 0024)

    @Test func ganzerTextInMarkHebtDenKastenHervor() {
        #expect(dokument(#"<ol class="flow-horizontal"><li>A</li><li><mark>B</mark></li></ol>"#)
            .contains(#"<ol class="flow-horizontal" role="list"><li>A</li><li data-highlight><mark>B</mark></li></ol>"#))
        #expect(dokument("<ul class=\"group-horizontal\"><li>\n  <mark>B <code>x</code></mark>\n</li></ul>").contains("<li data-highlight>"))
    }

    @Test func markImTextMarkiertNurDieStelle() {
        let html = dokument(#"<ol class="flow-horizontal"><li>Erst <mark>B</mark></li><li><mark>A</mark> und B</li><li><mark>A</mark><mark>B</mark></li></ol>"#)
        #expect(!html.contains("data-highlight>"))
    }

    @Test func hierarchieknotenMitMark() {
        let html = dokument(#"<ul class="hierarchy"><li><mark>App</mark><ul><li>Core</li></ul></li></ul>"#)
        #expect(html.contains(#"<li data-highlight><span class="node"><mark>App</mark></span><ul role="list">"#))
    }

    @Test func hervorhebungAusDemTheme() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains("mark { background: var(--color-accent); color: var(--color-on-accent);"))
        #expect(stil.contains(":is(.flow-horizontal, .flow-vertical, .group-horizontal, .group-vertical) > li[data-highlight], .hierarchy li[data-highlight] > .node {"))
        // Im hervorgehobenen Kasten trägt mark keine zweite Fläche.
        #expect(stil.contains("> .node) mark { background: none; color: inherit; padding: 0; }"))
        #expect(!stil.contains(".accent"))
    }

    @Test func textImKastenBleibtImFluss() {
        // Kein Flex im Kasten: Sonst wird jedes Inline-Element (mark, strong, code) zu einem eigenen Block.
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(":is(.flow-horizontal, .flow-vertical) > li { flex: 1; position: relative; align-content: center; text-align: center; }"))
        #expect(stil.contains(":is(.group-horizontal, .group-vertical) > li { align-content: center; text-align: center; }"))
    }

    @Test func gruppeUntereinander() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(".group-vertical { grid-template-columns: 1fr; }"))
        #expect(stil.contains(".group-horizontal { grid-template-columns: repeat(auto-fit, minmax(280px, 1fr)); }"))
        #expect(stil.contains(".flow-vertical { flex-direction: column; align-items: center; }"))
    }
}
