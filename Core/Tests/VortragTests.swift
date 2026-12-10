import Foundation
import Testing
@testable import DevDeckCore

@Suite("Speaker Notes")
struct SpeakerNotesTests {
    @Test func notesAreAsOwnFileStored() throws {
        var slide = Slide(id: "a", html: "<h2>A</h2>")
        slide.notes = "Erst die **Frage** stellen.\n\n- Beispiel zeigen"
        let deck = Deck(language: "de", slides: [slide, Slide(id: "b", html: "<h2>B</h2>")])
        let package = try deck.package()
        let files = package.fileWrappers?["slides"]?.fileWrappers ?? [:]
        #expect(files["a.notizen.md"]?.regularFileContents == Data(slide.notes.utf8))
        #expect(files["b.notizen.md"] == nil)  // empty notes produce no file
        #expect(try Deck(package: package) == deck)
    }

    @Test func notesAreNoSlideContent() {
        var slide = Slide(id: "a", html: "<h2>A</h2>")
        slide.notes = "# Überschrift in den Notizen\n### noch eine"
        #expect(Rules.standard.check(slide).isEmpty)
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(!html.contains("Überschrift in den Notizen"))
    }
}

@Suite("Agent-Werkzeuge für Notizen")
struct NotesToolsTests {
    @Test func notesReadAndWrite() {
        var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentTools()
        let written = w.runFrom(name: "notes_write", input: ["slide_id": "a", "notes": "Langsam sprechen."], deck: &deck)
        #expect(!written.isError)
        #expect(written.logger == "Notizen zu Folie 1 geändert")
        #expect(deck.slides[0].notes == "Langsam sprechen.")
        let read = w.runFrom(name: "notes_read", input: ["slide_id": "a"], deck: &deck)
        #expect(read.content["notes"]?.text == "Langsam sprechen.")
    }

    @Test func unknownSlide() {
        var deck = Deck(language: "de", slides: [])
        var w = AgentTools()
        #expect(w.runFrom(name: "notes_read", input: ["slide_id": "x"], deck: &deck).isError)
    }
}

@Suite("TalkFlow")
struct TalkFlowTests {
    /// Slide 1 without steps, slide 2 with two code steps, slide 3 without.
    private let deck = Deck(language: "de", slides: [
        Slide(id: "a", html: "<h2>Start</h2>"),
        Slide(id: "b", html: "<h2>Code</h2><pre><code data-steps=\"1 | 2\">x\ny</code></pre>"),
        Slide(id: "c", html: "<h2>Ende</h2>"),
    ])

    @Test func nextRunsThroughOnlyTheSteps() {
        var v = Talk(deck: deck)
        #expect((v.slide, v.step) == (0, 0))
        v.next(); #expect((v.slide, v.step) == (1, 0))
        v.next(); #expect((v.slide, v.step) == (1, 1))
        v.next(); #expect((v.slide, v.step) == (1, 2))
        v.next(); #expect((v.slide, v.step) == (2, 0))
        v.next(); #expect((v.slide, v.step) == (2, 0))  // at the end it stays put
    }

    @Test func backShowsPreviousSlideInLastStep() {
        var v = Talk(deck: deck)
        v.jump(toSlide: 3)
        v.back(); #expect((v.slide, v.step) == (1, 2))
        v.back(); #expect((v.slide, v.step) == (1, 1))
        v.back(); #expect((v.slide, v.step) == (1, 0))
        v.back(); #expect((v.slide, v.step) == (0, 0))
        v.back(); #expect((v.slide, v.step) == (0, 0))
    }

    @Test func firstLastAndJump() {
        var v = Talk(deck: deck)
        v.last(); #expect((v.slide, v.step) == (2, 0))
        v.first(); #expect((v.slide, v.step) == (0, 0))
        v.jump(toSlide: 2); #expect((v.slide, v.step) == (1, 0))
        v.jump(toSlide: 99); #expect(v.slide == 1)  // invalid number changes nothing
    }

    @Test func announce() {
        var v = Talk(deck: deck)
        #expect(v.announcement == "Folie 1 von 3: Start")
        v.next(); v.next()
        #expect(v.announcement == "Schritt 1 von 2: Zeile 1")
        v.next(); v.next()
        #expect(v.announcement == "Folie 3 von 3: Ende")
    }

    @Test func nextSlide() {
        var v = Talk(deck: deck)
        #expect(v.nextSlide == 1)
        v.last()
        #expect(v.nextSlide == nil)
    }

    @Test func emptyDeck() {
        var v = Talk(deck: Deck(language: "de", slides: []))
        v.next(); v.back()
        #expect(v.slide == 0)
        #expect(v.announcement == "Keine Folien")
    }

    @Test func openProblemsBeforeTheStart() {
        let withIssues = Deck(language: "de", slides: [
            Slide(id: "a", html: "<p>ohne Titel</p>"),
            Slide(id: "b", html: #"<h2>B</h2><img src="medien/fehlt.png" alt="x"><pre><code data-steps="9">x</code></pre>"#),
        ])
        #expect(Talk.openProblems(in: withIssues) == 3)
        #expect(Talk.openProblems(in: deck) == 0)
    }
}
