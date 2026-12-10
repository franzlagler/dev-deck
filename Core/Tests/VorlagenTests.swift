import Foundation
import Testing
@testable import DevDeckCore

@Suite("Vorlagen")
struct VorlagenTests {
    private let leeresDeck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>Start</h2>")])

    @Test func reihenfolgeUndNamen() {
        #expect(Vorlage.allCases.map(\.name) == [
            "Titelfolie", "Agenda", "Section", "Statement", "Vollbild", "Leer",
        ])
    }

    @Test(arguments: Vorlage.allCases)
    func jedeVorlageErzeugtEineSlideOhneBefunde(_ vorlage: Vorlage) {
        let slide = Slide(id: "v", html: vorlage.html(in: leeresDeck))
        #expect(Regelwerk.standard.pruefe(slide).isEmpty, "\(vorlage.name)")
        #expect(slide.folientitel != nil, "\(vorlage.name)")
        #expect(CodeSchritte.fehler(in: slide).isEmpty)
    }

    @Test func gerahmtUndFrei() {
        // Die Galerie zeigt die Vorlagen in zwei Gruppen wie die Folienarten (ADR 0047).
        #expect(Vorlage.allCases.filter(\.gerahmt) == [.titelfolie, .agenda, .section, .statement, .vollbild])
        #expect(Vorlage.allCases.filter { !$0.gerahmt } == [.leer])
        // Gerahmte Vorlagen stehen vor den freien.
        #expect(Vorlage.allCases.prefix(5).allSatisfy { $0.gerahmt })
        for vorlage in Vorlage.allCases { #expect(vorlage.gerahmt == (vorlage.folienart != .standard), "\(vorlage.name)") }
    }

    @Test func titelUndUntertitelSindImmerDabei() {
        // Keine Schalter mehr: Titel sichtbar, Untertitel in Leer und Agenda; die Titelfolie hat ihn schon immer.
        for vorlage in [Vorlage.leer, .agenda] {
            let html = vorlage.html(in: leeresDeck)
            #expect(html.contains("<hgroup>") && html.contains("<p>Untertitel</p>"), "\(vorlage.name)")
            #expect(!html.contains("visually-hidden"), "\(vorlage.name)")
        }
        for vorlage in [Vorlage.statement, .section] { #expect(!vorlage.html(in: leeresDeck).contains("<hgroup>"), "\(vorlage.name)") }
        #expect(Vorlage.titelfolie.html(in: leeresDeck).contains("<p>Untertitel</p>"))
    }

    @Test func titelPlusInhaltGibtEsNichtMehr() {
        #expect(Vorlage(rawValue: "titelInhalt") == nil)
        #expect(!Vorlage.allCases.map(\.name).contains("Titel + Inhalt"))
    }

    @Test func neuesDeckBeginntMitEinerTitelfolie() {
        let deck = Deck.neu(sprache: "en")
        #expect(deck.slides.count == 1)
        #expect(deck.slides[0].folienart == .titelfolie)
        #expect(deck.slides[0].html == Vorlage.titelfolie.html(in: deck))
        #expect(deck.slides[0].folientitel == "Presentation title")
        #expect(Deck.neu(sprache: "de").slides[0].folientitel == "Titel der Präsentation")
        #expect(Regelwerk.standard.pruefe(deck.slides[0]).isEmpty)
    }

    @Test func leerEnthaeltNurTitelUndUntertitel() {
        #expect(Vorlage.leer.html(in: leeresDeck) == "<hgroup>\n  <h2>Titel</h2>\n  <p>Untertitel</p>\n</hgroup>")
        #expect(!Vorlage.leer.html(in: leeresDeck).contains("<ul>"))
    }

    @Test func spaltenGibtEsAlsBausteinNichtAlsVorlage() {
        // Zwei Spalten ist keine Vorlage mehr (ADR 0049): Leer und der Baustein „Spalten“ aus „Einfügen“ ersetzen sie.
        #expect(Vorlage(rawValue: "spalten") == nil)
        #expect(!Vorlage.allCases.map(\.name).contains("Zwei Spalten"))
        #expect(FolienElement.spalten.html(in: leeresDeck)?.hasPrefix(#"<div class="columns">"#) == true)
    }

    @Test func keineVorlagenFuerUngleicheSpalten() {
        #expect(Vorlage(rawValue: "spalten3366") == nil)
        #expect(Vorlage(rawValue: "spalten6633") == nil)
    }

    @Test func statementIstDerFolientitel() {
        let slide = Slide(id: "s", html: Vorlage.statement.html(in: leeresDeck))
        // Die Hülle legt das Gerüst um den Inhalt (ADR 0016).
        #expect(slide.html.hasPrefix("<h2>"))
        #expect(Vorlage.statement.folienart == .statement)
        #expect(slide.folientitel == "Eine Aussage oder Frage")
    }

    @Test func sectionZaehltDieTeile() {
        var deck = leeresDeck
        #expect(Vorlage.section.html(in: deck).contains("<p>Teil 1</p>"))
        deck.slides.append(Slide(id: "s", html: Vorlage.section.html(in: deck), folienart: .section))
        #expect(Vorlage.section.html(in: deck).contains("<p>Teil 2</p>"))
    }

    @Test func agendaUebernimmtDieSections() {
        var deck = leeresDeck
        deck.slides.append(Slide(id: "s1", html: #"<div class="section"><p>Teil 1</p><h2>Grundlagen</h2></div>"#))
        deck.slides.append(Slide(id: "x", html: "<h2>Zwischendurch</h2>"))
        deck.slides.append(Slide(id: "s2", html: #"<div class="section"><h2>Praxis &amp; Alltag</h2></div>"#))
        let html = Vorlage.agenda.html(in: deck)
        #expect(html.contains("<ol>") && !html.contains(#"class="agenda""#))
        #expect(html.contains("<li>Grundlagen<p>Unterzeile</p></li>\n  <li>Praxis &amp; Alltag<p>Unterzeile</p></li>"))
        #expect(!html.contains("Zwischendurch"))
    }

    @Test func agendaOhneSectionsMitPlatzhaltern() {
        let html = Vorlage.agenda.html(in: leeresDeck)
        #expect(html.contains("<li>Erster Abschnitt<p>Unterzeile</p></li>"))
        // Jeder Punkt hat von Anfang an eine Unterzeile; ohne sie würde sie nie jemand entdecken.
        #expect(HTMLFragment(html).elemente("li").allSatisfy { !$0.nachfahren("p").isEmpty })
    }

    @Test func englischeUnterzeile() {
        #expect(Vorlage.agenda.html(in: Deck(sprache: "en", slides: [])).contains("<li>First section<p>Subline</p></li>"))
    }

    @Test func englischePlatzhalter() {
        let deck = Deck(sprache: "en", slides: [])
        #expect(Vorlage.leer.html(in: deck) == "<hgroup>\n  <h2>Title</h2>\n  <p>Subtitle</p>\n</hgroup>")
        #expect(Vorlage.section.html(in: deck).contains("<p>Part 1</p>"))
    }

    @Test func neueSlideAusVorlageNachDerAuswahl() {
        var deck = Deck(sprache: "de", slides: [Slide(id: "a", html: "<h2>A</h2>"), Slide(id: "b", html: "<h2>B</h2>")])
        let id = deck.neueSlide(nach: "a", vorlage: .leer)
        #expect(deck.slides.map(\.id) == ["a", id, "b"])
        #expect(deck.slides[1].html.contains("<hgroup>"))
    }

    // MARK: Gestaltung

    @Test func layoutsFuellenDieHoeheUnterDemTitel() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(":has(> .columns"))
        #expect(stil.contains("grid-template-columns: 1fr 2fr"))
        #expect(stil.contains("grid-template-columns: 2fr 1fr"))
        #expect(stil.contains("flex: 1"))
    }

    @Test func sectionStehtAufDerAkzentfarbe() {
        let stil = FolienGeruest.folienStil
        #expect(stil.contains(".section {"))
        #expect(stil.contains("background: var(--color-accent); color: var(--color-on-accent)"))
    }

    @Test func vorlagenKlassenSindDemAgentBekannt() {
        // Folienarten sind keine Klassen mehr, sondern eine Eigenschaft (ADR 0016).
        for klasse in ["folienart_setzen", "titelfolie", "statement", "section", "columns", "columns-2-1", "columns-1-2", "agenda"] {
            #expect(AgentKontext.systemPrompt.contains(klasse), "\(klasse)")
        }
    }
}
