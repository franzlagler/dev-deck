import Foundation
import Testing
@testable import DevDeckCore

@Suite("Agent tools")
struct AgentToolsTests {
    private func deck() -> Deck {
        Deck(language: "de", slides: [
            Slide(id: "a", html: "<h2>Erste</h2><p>Hallo</p>"),
            Slide(id: "b", html: "<h2>Zweite</h2><p>Welt</p>"),
        ])
    }

    private func runFrom(_ name: String, _ input: JSONValue, _ deck: inout Deck,
                           _ tools: inout AgentTools) -> ToolResult {
        tools.runFrom(name: name, input: input, deck: &deck)
    }

    // MARK: Read

    @Test func slideReadReturnsHTMLAndFindings() {
        var d = deck(); var w = AgentTools()
        let e = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        #expect(!e.isError)
        #expect(e.content["html"]?.text == "<h2>Erste</h2><p>Hallo</p>")
        #expect(e.content["number"]?.number == 1)
        #expect(e.content["findings"]?.list?.isEmpty == true)
    }

    @Test func unknownSlideIsError() {
        var d = deck(); var w = AgentTools()
        #expect(runFrom("slide_read", ["slide_id": "x"], &d, &w).isError)
    }

    @Test func unknownToolIsError() {
        var d = deck(); var w = AgentTools()
        #expect(runFrom("medium_delete", ["name": "a.png"], &d, &w).isError)
    }

    @Test func missingInputIsError() {
        var d = deck(); var w = AgentTools()
        #expect(runFrom("slide_read", [:], &d, &w).isError)
        #expect(runFrom("slide_read", ["slide_id": 3], &d, &w).isError)
    }

    // MARK: Create

    @Test func slideCreateByReference() {
        var d = deck(); var w = AgentTools()
        let e = runFrom("slide_create", ["by_slide_id": "a", "html": "<h2>Neu</h2>"], &d, &w)
        #expect(!e.isError)
        #expect(d.slides.count == 3)
        #expect(d.slides[1].html == "<h2>Neu</h2>")
        #expect(e.content["slide_id"]?.text == d.slides[1].id)
        #expect(e.logger == "Folie 2 angelegt")
    }

    @Test func slideWithFindingIsNotCreated() {
        var d = deck(); var w = AgentTools()
        let e = runFrom("slide_create", ["html": "<p>ohne Titel</p>"], &d, &w)
        #expect(e.isError)
        #expect(d.slides.count == 2)
        #expect(e.content["findings"]?.list?.count == 1)
    }

    @Test func slideWithReferenceErrorsIsNotCreated() {
        var d = deck(); var w = AgentTools()
        let e = runFrom("slide_create", ["html": #"<h2>T</h2><img src="media/fehlt.png" alt="X">"#], &d, &w)
        #expect(e.isError)
        #expect(e.content["reference_errors"]?.list?.count == 1)
        #expect(d.slides.count == 2)
    }

    // MARK: Replace

    @Test func replaceChangesOnlyTheTextRange() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        let e = runFrom("slide_replace", ["slide_id": "a", "alt": "Hallo", "new": "Servus"], &d, &w)
        #expect(!e.isError)
        #expect(d.slides[0].html == "<h2>Erste</h2><p>Servus</p>")
        #expect(e.logger == "Folie 1 geändert")
    }

    @Test func replaceWithoutPreviousReadIsError() {
        var d = deck(); var w = AgentTools()
        let e = runFrom("slide_replace", ["slide_id": "a", "alt": "Hallo", "new": "Servus"], &d, &w)
        #expect(e.isError)
        #expect(d.slides[0].html.contains("Hallo"))
    }

    @Test func replacePreservesConcurrentChangeAnOtherPlace() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        d.setHTML("<h2>Vom Nutzer</h2><p>Hallo</p>", for: "a")   // user types in parallel
        let e = runFrom("slide_replace", ["slide_id": "a", "alt": "Hallo", "new": "Servus"], &d, &w)
        #expect(!e.isError)
        #expect(d.slides[0].html == "<h2>Vom Nutzer</h2><p>Servus</p>")
    }

    @Test func replaceAFromTheUserChangedPlaceIsWriteConflict() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        d.setHTML("<h2>Erste</h2><p>Greetings</p>", for: "a")
        let e = runFrom("slide_replace", ["slide_id": "a", "alt": "Hallo", "new": "Servus"], &d, &w)
        #expect(e.isError)
        #expect(e.content["error"]?.text == "write_conflict")
        #expect(e.logger == "Schreibkonflikt bei Folie 1, lese neu")
        #expect(d.slides[0].html == "<h2>Erste</h2><p>Greetings</p>")
    }

    @Test func ambiguousTextRangeIsError() {
        var d = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>T</h2><p>x</p><p>x</p>")])
        var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        let e = runFrom("slide_replace", ["slide_id": "a", "alt": "<p>x</p>", "new": "<p>y</p>"], &d, &w)
        #expect(e.isError)
        #expect(d.slides[0].html == "<h2>T</h2><p>x</p><p>x</p>")
    }

    @Test func replaceWithFindingIsRejected() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        let e = runFrom("slide_replace", ["slide_id": "a", "alt": "<h2>Erste</h2>", "new": ""], &d, &w)
        #expect(e.isError)
        #expect(d.slides[0].html.contains("<h2>Erste</h2>"))
    }

    // MARK: Write completely

    @Test func writeByReadIsAllowed() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "b"], &d, &w)
        let e = runFrom("slide_write", ["slide_id": "b", "html": "<h2>Neu</h2>"], &d, &w)
        #expect(!e.isError)
        #expect(d.slides[1].html == "<h2>Neu</h2>")
    }

    @Test func writeWithoutReadIsError() {
        var d = deck(); var w = AgentTools()
        #expect(runFrom("slide_write", ["slide_id": "b", "html": "<h2>Neu</h2>"], &d, &w).isError)
        #expect(d.slides[1].html == "<h2>Zweite</h2><p>Welt</p>")
    }

    @Test func writeByUserChangeIsWriteConflict() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "b"], &d, &w)
        d.setHTML("<h2>Zweite</h2><p>Vom Nutzer</p>", for: "b")
        let e = runFrom("slide_write", ["slide_id": "b", "html": "<h2>Neu</h2>"], &d, &w)
        #expect(e.isError)
        #expect(e.content["error"]?.text == "write_conflict")
        #expect(d.slides[1].html == "<h2>Zweite</h2><p>Vom Nutzer</p>")
    }

    @Test func ownChangeCountsAsRead() {
        var d = deck(); var w = AgentTools()
        _ = runFrom("slide_read", ["slide_id": "a"], &d, &w)
        _ = runFrom("slide_replace", ["slide_id": "a", "alt": "Hallo", "new": "Servus"], &d, &w)
        #expect(!runFrom("slide_write", ["slide_id": "a", "html": "<h2>X</h2>"], &d, &w).isError)
    }

    @Test func createdSlideAppliesAsRead() {
        var d = deck(); var w = AgentTools()
        let id = runFrom("slide_create", ["html": "<h2>Neu</h2>"], &d, &w).content["slide_id"]!.text!
        #expect(!runFrom("slide_replace", ["slide_id": .text(id), "alt": "Neu", "new": "Frisch"], &d, &w).isError)
    }

    // MARK: Structure

    @Test func arrangeExpectsCompletePermutation() {
        var d = deck(); var w = AgentTools()
        #expect(runFrom("slides_arrange", ["slide_ids": ["b", "a"]], &d, &w).isError == false)
        #expect(d.slides.map(\.id) == ["b", "a"])
        #expect(runFrom("slides_arrange", ["slide_ids": ["a"]], &d, &w).isError)
        #expect(runFrom("slides_arrange", ["slide_ids": ["a", "a"]], &d, &w).isError)
        #expect(d.slides.map(\.id) == ["b", "a"])
    }

    @Test func deleteRemovedSlide() {
        var d = deck(); var w = AgentTools()
        let e = runFrom("slide_delete", ["slide_id": "a"], &d, &w)
        #expect(!e.isError)
        #expect(d.slides.map(\.id) == ["b"])
        #expect(e.logger == "Folie 1 „Erste“ gelöscht")
    }

    @Test func languageSetOnlyValid() {
        var d = deck(); var w = AgentTools()
        #expect(!runFrom("language_set", ["language": "en"], &d, &w).isError)
        #expect(d.language == "en")
        #expect(runFrom("language_set", ["language": "English"], &d, &w).isError)
        #expect(d.language == "en")
    }

    @Test func mediaList() {
        var d = deck(); var w = AgentTools()
        d.addMediumAdd(fileName: "logo.png", data: Data([1]))
        let e = runFrom("media_list", [:], &d, &w)
        #expect(e.content["media"]?.list?.first?["reference"]?.text == "media/logo.png")
    }

    @Test func mediumRemoveExistsEsNot() {
        #expect(!AgentTools.definitions.contains { $0["name"]?.text?.contains("medi") == true
            && $0["name"]?.text != "media_list" })
    }

    // MARK: Definitions

    @Test func eachToolHasValidDefinition() {
        for d in AgentTools.definitions {
            #expect(d["name"]?.text?.isEmpty == false)
            #expect(d["description"]?.text?.isEmpty == false)
            #expect(d["input_schema"]?["type"]?.text == "object")
            #expect(d["eager_input_streaming"]?.bool == true)
        }
    }
}

@Suite("Agent tools and code steps")
struct AgentStepTests {
    @Test func stepErrorBlocksAgentChange() {
        var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentTools()
        let e = w.runFrom(name: "slide_create",
                            input: ["html": #"<h2>T</h2><pre><code data-steps="5">x</code></pre>"#], deck: &deck)
        #expect(e.isError)
        #expect(e.content["step_error"]?.list?.count == 1)
        #expect(deck.slides.count == 1)
    }

    @Test func validStepsAreAllowed() {
        var deck = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        var w = AgentTools()
        let e = w.runFrom(name: "slide_create",
                            input: ["html": "<h2>T</h2><pre><code data-steps=\"1 | 2\">x\ny</code></pre>"], deck: &deck)
        #expect(!e.isError)
    }
}
