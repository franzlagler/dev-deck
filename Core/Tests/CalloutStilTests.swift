import Foundation
import Testing
@testable import DevDeckCore

/// Callout style: stripe on the left (default) or a border all around in the variant color (ADR 0025).
@Suite("Callout style")
struct CalloutStilTests {
    @Test func tokenImAbschnittCallouts() throws {
        let token = try #require(TokenSchema.token("callout-style"))
        #expect(token.art == .calloutstil)
        #expect(token.standardwert == CalloutStil.streifen.wert)
        #expect(token.editorTitel == "Stil")
        #expect(token.titelText == "Callout-Stil")
        #expect(CalloutStil.allCases.map(\.wert) == ["stripe", "border", "none"])
        #expect(CalloutStil.allCases.map(\.name) == ["Streifen", "Rahmen", "Ohne"])
        #expect(token.pruefe("border") == nil && token.pruefe("dotted") != nil)
        #expect(TokenGruppe.kaesten.abschnitte[1].tokens.first?.name == "callout-style")
    }

    @Test func streifenIstWieBisher() {
        let css = Gestaltung.css(fuer: Theme(name: "T"))
        #expect(!css.contains("solid var(--color-info)"))
    }

    @Test func rahmenStattStreifen() {
        let css = Gestaltung.css(fuer: Theme(name: "T", werte: ["callout-style": "border"]))
        for v in ["info", "success", "warning", "error"] {
            #expect(css.contains(".callout-\(v) { box-shadow: var(--shadow-offset) var(--shadow-offset) 0 var(--color-\(v)); border: var(--border-width) solid var(--color-\(v)); }"), "\(v)")
        }
    }

    @Test func ohneStreifenUndRahmen() {
        let css = Gestaltung.css(fuer: Theme(name: "T", werte: ["callout-style": "none"]))
        for v in ["info", "success", "warning", "error"] {
            #expect(css.contains(".callout-\(v) { box-shadow: none; }"), "\(v)")
            #expect(!css.contains("solid var(--color-\(v))"), "\(v)")
        }
    }

    @Test func englisch() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(CalloutStil.allCases.map(\.name) == ["Stripe", "Border", "None"])
            #expect(TokenSchema.token("callout-style")?.editorTitel == "Style")
        }
    }
}
