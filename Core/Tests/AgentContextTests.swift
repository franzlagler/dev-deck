import Foundation
import Testing
@testable import DevDeckCore

@Suite("Agent context")
struct AgentContextTests {
    private var deck: Deck {
        var d = Deck(language: "de", slides: [
            Slide(id: "title", html: "<h2>Dev Deck</h2>"),
            Slide(id: "without", html: "<p>kein Titel</p>"),
        ])
        d.addMediumAdd(fileName: "logo.png", data: Data([1]))
        return d
    }

    @Test func contextContainsSelectionSlidesLanguageMediaAndFindings() throws {
        let k = AgentContext.message(for: deck, selectedSlide: "without")
        let json = try JSONValue.read(k)
        #expect(json["selected_slide"]?["slide_id"]?.text == "without")
        #expect(json["selected_slide"]?["html"]?.text == "<p>kein Titel</p>")
        #expect(json["language"]?.text == "de")
        #expect(json["slides"]?.list?.map { $0["slide_id"]?.text } == ["title", "without"])
        #expect(json["media"]?.list?.first?["reference"]?.text == "media/logo.png")
        #expect(json["findings"]?.list?.first?["rule"]?.text == "slideTitle")
    }

    @Test func contextWithoutSelection() throws {
        let json = try JSONValue.read(AgentContext.message(for: deck, selectedSlide: nil))
        #expect(json["selected_slide"] == .null)
    }

    @Test func systemPromptContainsCoreRules() {
        let s = AgentContext.systemPrompt
        #expect(s.contains("WCAG 2.1 AA"))
        #expect(s.contains("code block"))          // code always appears as text
        #expect(s.contains("slide_replace"))
        #expect(s.contains("write_conflict"))
        #expect(!s.contains("Template"))           // glossary: never “Template”
    }
}
