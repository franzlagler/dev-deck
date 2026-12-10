import Foundation
import Testing
@testable import DevDeckCore

/// Class suggestions in the HTML editor: catalog of all classes and what fits at the cursor position.
@Suite("Class suggestions")
struct ClassesCatalogTests {
    @Test func catalogFitsToTheStylesheet() {
        // Every class in the catalog exists in the scaffold or in the design – no vanished suggestions.
        let style = SlidesScaffold.slidesStyle + Design.css(for: .standard)
        for entry in Classes.catalog {
            #expect(style.contains(".\(entry.name)"), "\(entry.name)")
            #expect(!entry.description.isEmpty, "\(entry.name)")
        }
        let names = Classes.catalog.map(\.name)
        #expect(Set(names).count == names.count)
        // Internal wrappers of the slide type are not suggestions (ADR 0016).
        for `internal` in ["title-slide", "section", "statement"] { #expect(!names.contains(`internal`), "\(`internal`)") }
        for step in SizeStep.allCases { #expect(names.contains(step.className)) }
    }

    @Test func groupHasTheTokenGroupOfTheThemes() {
        // The suggestion list shows the symbol of the Token group in the Theme editor.
        func group(_ name: String) -> TokenGroup? { Classes.catalog.first { $0.name == name }?.tokenGroup }
        #expect(group("size-xl") == .sizes)
        #expect(group("muted") == .font)
        #expect(group("box") == .boxes)
        #expect(group("flow-horizontal") == .boxes)
        #expect(group("push-right") == .spacing)
    }

    @Test func groupsAndOrder() {
        #expect(Classes.catalog.first?.name == "columns")
        #expect(Classes.catalog.first { $0.name == "push-right" }?.group == "Arrangement")
        #expect(Classes.catalog.first { $0.name == "size-xl" }?.group == "Sizes")
    }

    private func suggestions(_ s: String) -> (prefix: String, names: [String])? {
        let cursor = (s as NSString).range(of: "|").location
        let text = (s as NSString).replacingCharacters(in: NSRange(location: cursor, length: 1), with: "")
        guard let v = Classes.suggestions(in: text, cursor: cursor) else { return nil }
        return ((text as NSString).substring(with: v.range), v.entries.map(\.name))
    }

    @Test func byTheTypedFiltered() {
        let v = suggestions(#"<p class="muted pu|">"#)
        #expect(v?.prefix == "pu")
        #expect(v?.names == ["push-bottom", "push-right", "push-left", "push-center", "push-middle"])
    }

    @Test func emptyAttributeShowsAll() {
        let v = suggestions(#"<div class="|"></div>"#)
        #expect(v?.prefix == "")
        #expect(v?.names.count == Classes.catalog.count)
    }

    @Test func existingClassesMissing() {
        #expect(suggestions(#"<p class="muted |">"#)?.names.contains("muted") == false)
        #expect(suggestions(#"<p class='box mu|'>"#)?.names == ["muted"])
    }

    @Test func onlyInClassAttribute() {
        #expect(suggestions(#"<p>class="pu|</p>"#) == nil)
        #expect(suggestions(#"<p id="pu|">"#) == nil)
        #expect(suggestions(#"<p class="muted">pu|</p>"#) == nil)
        #expect(suggestions(#"<img alt="class=pu|">"#) == nil)
    }

    @Test func nothingFits() {
        #expect(suggestions(#"<p class="xyz|">"#)?.names == [])
    }

    @Test func automaticallyOnlyFromACharacter() {
        func automatically(_ s: String) -> [String]? {
            let cursor = (s as NSString).range(of: "|").location
            let text = (s as NSString).replacingCharacters(in: NSRange(location: cursor, length: 1), with: "")
            return Classes.suggestions(in: text, cursor: cursor, automatically: true)?.entries.map(\.name)
        }
        #expect(automatically(#"<p class="|">"#) == nil)
        #expect(automatically(#"<p class="muted |">"#) == nil)
        #expect(automatically(#"<p class="muted b|">"#) == ["box"])
        // By hand (⌥Esc) even without characters.
        #expect(suggestions(#"<p class="muted |">"#) != nil)
    }
}

/// Class reference: every example is valid, accessible HTML.
@Suite("Class reference")
struct ClassesReferenceTests {
    @Test(arguments: Classes.catalog.map(\.name))
    func exampleWithoutFindings(_ name: String) throws {
        let entry = try #require(Classes.catalog.first { $0.name == name })
        #expect(entry.example.contains(name), "Beispiel zeigt \(name)")
        let slide = Classes.exampleSlide(entry)
        #expect(Rules.standard.check(slide).isEmpty, "\(name)")
        #expect(slide.slideTitle != nil)
    }

    @Test func examplesFollowTheAppLanguage() {
        let de = Localization.$overwritten.withValue("de") { Classes.catalog.first { $0.name == "box" }!.example }
        let en = Localization.$overwritten.withValue("en") { Classes.catalog.first { $0.name == "box" }!.example }
        #expect(de.contains("Inhalt des Kastens"))
        #expect(en.contains("Box content"))
    }
}
