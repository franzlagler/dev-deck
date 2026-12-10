import Foundation
import Testing
@testable import DevDeckCore

/// Die Folienart ist eine Eigenschaft der Folie, nicht eine Klasse im HTML (ADR 0016).
@Suite("Folienart")
struct FolienartTests {
    @Test func artenUndKlassen() {
        #expect(Folienart.allCases == [.standard, .titelfolie, .agenda, .section, .statement, .vollbild])
        #expect(Folienart.titelfolie.klasse == "title-slide")
        #expect(Folienart.section.klasse == "section")
        #expect(Folienart.statement.klasse == "statement")
        #expect(Folienart.standard.klasse == nil)
        #expect(Folienart.titelfolie.name == "Titelfolie")
    }

    @Test func geruestHuelltDenInhaltEin() {
        let slide = Slide(id: "s", html: "<p>Kapitel 2</p>\n<h2>Barrierefreiheit</h2>", folienart: .section)
        let html = FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
        #expect(html.contains("<div class=\"section\">\n<p>Kapitel 2</p>\n<h2>Barrierefreiheit</h2>\n</div>"))
        let standard = Slide(id: "t", html: "<h2>T</h2>")
        #expect(!FolienGeruest.dokument(fuer: standard, in: Deck(sprache: "de", slides: [standard])).contains("class=\"section\""))
    }

    @Test func hintergrundbildStehtVorDerHuelle() {
        let slide = Slide(id: "s", html: "<h2>T</h2>", hintergrund: .bild("welle.png"), folienart: .titelfolie)
        let html = FolienGeruest.dokument(fuer: slide, in: Deck(sprache: "de", slides: [slide]))
        #expect(html.contains("<img class=\"background\" src=\"medien/welle.png\" alt=\"\">\n<div class=\"title-slide\">\n<h2>T</h2>\n</div>"))
    }

    @Test func wirdImPackageGespeichert() throws {
        let d = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>", folienart: .statement), Slide(id: "b", html: "<h2>B</h2>")])
        let geladen = try Deck(package: d.package())
        #expect(geladen == d)
        #expect(geladen.slides.map(\.folienart) == [.statement, .standard])
    }

    @Test func alteHuelleWirdBeimOeffnenZurEigenschaft() throws {
        let alt = "<div class=\"section\">\n  <p>Teil 1</p>\n  <h2>Grundlagen</h2>\n</div>"
        let geladen = try Deck(package: Deck(sprache: "de", slides: [Slide(id: "a", html: alt)]).package())
        #expect(geladen.slides[0].folienart == .section)
        #expect(geladen.slides[0].html == "<p>Teil 1</p>\n<h2>Grundlagen</h2>")
    }

    @Test func huelleImHTMLIstEinBefund() {
        let befunde = Regelwerk.standard.pruefe(Slide(id: "a", html: #"<div class="statement"><h2>Aussage</h2></div>"#))
            .filter { $0.regel == .folienart }
        #expect(befunde.count == 1)
        #expect(befunde.first?.meldung.contains("folienart_setzen") == true)
        #expect(Regelwerk.standard.pruefe(Slide(id: "a", html: "<h2>Aussage</h2>", folienart: .statement)).isEmpty)
    }

    @Test func vorlagenSetzenDieFolienart() {
        var d = Deck(sprache: "de", slides: [])
        let id = d.neueSlide(nach: nil, vorlage: .section)
        let slide = d.slides.first { $0.id == id }!
        #expect(slide.folienart == .section)
        #expect(!slide.html.contains("class=\"section\""))
        #expect(slide.html.contains("<h2>"))
        #expect(Regelwerk.standard.pruefe(slide).isEmpty)
        #expect(Vorlage.titelfolie.folienart == .titelfolie)
        #expect(Vorlage.statement.folienart == .statement)
        #expect(Vorlage.leer.folienart == .standard)
    }

    @Test func agendaZaehltSectionsNachFolienart() {
        var d = Deck(sprache: "de", slides: [])
        _ = d.neueSlide(nach: nil, vorlage: .section)
        let id = d.neueSlide(nach: nil, vorlage: .section)
        #expect(d.slides.first { $0.id == id }!.html.contains("Teil 2"))
    }

    @Test func themeErkenntDieVorlageAnDerFolienart() {
        let t = Theme(name: "T", gestaltung: ["title-background": "image"])
        #expect(t.siehtBildVor(fuer: Slide(id: "a", html: "<h2>T</h2>", folienart: .titelfolie)))
        #expect(!t.siehtBildVor(fuer: Slide(id: "a", html: "<h2>T</h2>")))
    }

    @Test func agentSetztDieFolienart() {
        var d = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentWerkzeuge()
        let e = w.fuehreAus(name: "folienart_setzen", eingabe: ["slide_id": "a", "folienart": "section"], deck: &d)
        #expect(!e.istFehler)
        #expect(d.slides[0].folienart == .section)
        #expect(w.fuehreAus(name: "slide_lesen", eingabe: ["slide_id": "a"], deck: &d).inhalt["folienart"]?.text == "section")
        #expect(w.fuehreAus(name: "folienart_setzen", eingabe: ["slide_id": "a", "folienart": "poster"], deck: &d).istFehler)
        #expect(AgentWerkzeuge.definitionen.contains { $0["name"]?.text == "folienart_setzen" })
        #expect(!AgentKontext.systemPrompt.contains(#"<div class="title-slide">"#))
    }
}

@Suite("Schlankes Klassensystem")
struct SchlankeKlassenTests {
    private let stil = FolienGeruest.folienStil

    @Test func spaltenErsetzenSplitUndTiles() {
        #expect(stil.contains(":is(.columns, .columns-2-1, .columns-1-2) { display: grid; gap: var(--space-gap); }"))
        #expect(stil.contains(".columns { grid-template-columns: repeat(auto-fit, minmax(min(320px, 100%), 1fr)); }"))
        #expect(stil.contains(".columns-2-1 { grid-template-columns: 2fr 1fr; }"))
        #expect(stil.contains(".columns-1-2 { grid-template-columns: 1fr 2fr; }"))
        #expect(!stil.contains("wide-left") && !stil.contains("wide-right"))
        #expect(stil.contains("section[aria-roledescription] > :is(.columns, .columns-2-1, .columns-1-2) { flex: 1; min-height: 0; grid-auto-rows: minmax(0, 1fr); margin: 0; }"))
        for alt in [".split-50-50", ".split-33-66", ".tiles", ".surface"] {
            #expect(!stil.contains(alt), "\(alt)")
        }
    }

    @Test func alteKlassenWerdenUmbenannt() {
        #expect(Klassen.migriert(#"<div class="split-50-50"><div>a</div></div>"#) == #"<div class="columns"><div>a</div></div>"#)
        #expect(Klassen.migriert(#"<div class="split-33-66">x</div>"#) == #"<div class="columns-1-2">x</div>"#)
        #expect(Klassen.migriert(#"<div class="split-66-33">x</div>"#) == #"<div class="columns-2-1">x</div>"#)
        #expect(Klassen.migriert(#"<div class="tiles">x</div>"#) == #"<div class="columns">x</div>"#)
        #expect(Klassen.migriert(#"<div class="surface">x</div>"#) == #"<div class="box">x</div>"#)
        #expect(Klassen.migriert(#"<div class="flaeche">x</div>"#) == #"<div class="box">x</div>"#)
    }

    @Test func pushBottomSchiebtNachUnten() {
        // Wie mt-auto: nur die Optik, die Lesereihenfolge bleibt.
        #expect(stil.contains(":is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> .push-bottom) { display: flex; flex-direction: column; }"))
        #expect(stil.contains(".push-bottom { margin-top: auto; }"))
        #expect(AgentKontext.systemPrompt.contains(#"class="push-bottom""#))
    }

    @Test func pushMiddleZentriertSenkrecht() {
        // Wie my-auto: Das Element steht in der Mitte des Raums unter dem Titel – nur die Optik, die Lesereihenfolge bleibt.
        #expect(stil.contains(":is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *):has(> .push-middle) { display: flex; flex-direction: column; }"))
        #expect(stil.contains(".push-middle { margin-block: auto; }"))
        #expect(AgentKontext.systemPrompt.contains(#"class="push-middle""#))
    }

    @Test func pushRightSchiebtNachRechts() {
        // Wie ml-auto: Das Element wird so breit wie sein Inhalt und rückt an den rechten Rand – nur die Optik.
        #expect(stil.contains(".push-right { display: block; width: fit-content; max-width: 100%; margin-left: auto; }"))
        #expect(AgentKontext.systemPrompt.contains(#"class="push-right""#))
    }

    @Test func tabellenInVollerBreite() {
        #expect(stil.contains("table { border-collapse: separate; border-spacing: 0; width: 100%; }"))
    }


    @Test func agentKenntNurDasNeueVokabular() {
        let prompt = AgentKontext.systemPrompt
        for neu in ["columns", "columns-2-1", "columns-1-2", "box", "push-bottom", "push-middle", "push-right", "folienart_setzen"] { #expect(prompt.contains(neu), "\(neu)") }
        for alt in ["split-50-50", "tiles", "surface\""] { #expect(!prompt.contains(alt), "\(alt)") }
    }
}
