import Foundation
import Testing
@testable import DevDeckCore

/// Callout style: stripe on the left (default) or a border all around in the variant color (ADR 0025).
@Suite("Callout style")
struct CalloutStyleTests {
    @Test func tokenInSectionCallouts() throws {
        let token = try #require(TokenSchema.token("callout-style"))
        #expect(token.kind == .calloutStyle)
        #expect(token.defaultValue == CalloutStyle.stripe.value)
        #expect(token.editorTitle == "Stil")
        #expect(token.titleText == "Callout-Stil")
        #expect(CalloutStyle.allCases.map(\.value) == ["stripe", "border", "none"])
        #expect(CalloutStyle.allCases.map(\.name) == ["Streifen", "Rahmen", "Ohne"])
        #expect(token.check("border") == nil && token.check("dotted") != nil)
        #expect(TokenGroup.boxes.sections[1].tokens.first?.name == "callout-style")
    }

    @Test func stripeIsLikeBefore() {
        let css = Design.css(for: Theme(name: "T"))
        #expect(!css.contains("solid var(--color-info)"))
    }

    @Test func frameInsteadOfStripe() {
        let css = Design.css(for: Theme(name: "T", values: ["callout-style": "border"]))
        for v in ["info", "success", "warning", "error"] {
            #expect(css.contains(".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"), "\(v)")
        }
    }

    @Test func withoutStripeAndFrame() {
        let css = Design.css(for: Theme(name: "T", values: ["callout-style": "none"]))
        for v in ["info", "success", "warning", "error"] {
            #expect(css.contains(".callout-\(v) { box-shadow: none; }"), "\(v)")
            #expect(!css.contains("solid var(--color-\(v))"), "\(v)")
        }
    }

    @Test func english() {
        Localization.$overwritten.withValue("en") {
            #expect(CalloutStyle.allCases.map(\.name) == ["Stripe", "Border", "None"])
            #expect(TokenSchema.token("callout-style")?.editorTitle == "Style")
        }
    }
}
