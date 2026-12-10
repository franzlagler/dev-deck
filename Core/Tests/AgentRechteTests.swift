import Foundation
import Testing
@testable import DevDeckCore

/// What the agent may do is rated by the user in the settings: read only, edit, or also delete.
@Suite("Agent permissions")
struct AgentPermissionsTests {
    private func deck() -> Deck { Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>"), Slide(id: "b", html: "<h2>B</h2>")]) }

    @Test func stepsAreOrdered() {
        #expect(AgentPermissions.read < .edit && AgentPermissions.edit < .delete)
        #expect(AgentPermissions.allCases == [.read, .edit, .delete])
    }

    @Test func eachToolHasAStep() {
        for definition in AgentTools.definitions {
            let name = definition["name"]?.text ?? ""
            #expect(AgentPermissions.needed(tool: name) != nil, "\(name)")
        }
    }

    @Test func onlyReadBlocksAllChanges() {
        var d = deck(); var w = AgentTools()
        let before = d
        for (name, input) in [("slide_delete", ["slide_id": "a"]), ("language_set", ["language": "en"]),
                                ("notes_write", ["slide_id": "a", "notes": "x"])] as [(String, JSONValue)] {
            let e = w.runFrom(name: name, input: input, deck: &d, permissions: .read)
            #expect(e.isError && e.content["error"]?.text == "not_allowed", "\(name)")
        }
        #expect(d == before)
        // Reading is allowed.
        #expect(!w.runFrom(name: "slide_read", input: ["slide_id": "a"], deck: &d, permissions: .read).isError)
    }

    @Test func editAllowedNoDelete() {
        var d = deck(); var w = AgentTools()
        let e = w.runFrom(name: "slide_delete", input: ["slide_id": "a"], deck: &d, permissions: .edit)
        #expect(e.isError && e.content["error"]?.text == "not_allowed")
        #expect(d.slides.count == 2)
        #expect(e.content["message"]?.text?.lowercased().contains("löschen") == true)
        // Editing itself is allowed.
        #expect(!w.runFrom(name: "language_set", input: ["language": "en"], deck: &d, permissions: .edit).isError)
        #expect(d.language == "en")
    }

    @Test func deleteAllowedAll() {
        var d = deck(); var w = AgentTools()
        #expect(!w.runFrom(name: "slide_delete", input: ["slide_id": "a"], deck: &d, permissions: .delete).isError)
        #expect(d.slides.count == 1)
    }

    @Test func withoutSpecificationAppliesFull() {
        // The business logic itself is not restricted; the app passes the user's setting through.
        var d = deck(); var w = AgentTools()
        #expect(!w.runFrom(name: "slide_delete", input: ["slide_id": "a"], deck: &d).isError)
    }
}
