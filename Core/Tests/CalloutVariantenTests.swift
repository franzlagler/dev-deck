import Foundation
import Testing
@testable import DevDeckCore

/// Tinted callouts: the label is part of the symbol that the app prepends (ADR 0026).
@Suite("Callout variants")
struct CalloutVariantsTests {
    private func document(_ html: String, language: String = "de") -> String {
        let slide = Slide(id: "s", html: "<h2>T</h2>" + html)
        return SlidesScaffold.document(for: slide, in: Deck(language: language, slides: [slide]))
    }

    @Test func rule14ExistsEsNotMore() {
        #expect(!RuleID.allCases.map(\.rawValue).contains("14"))
        // A callout without a label is not a Befund – the app adds it itself.
        #expect(Rules.standard.check(Slide(id: "s", html: #"<h2>T</h2><div class="callout-warning"><p>Vorsicht mit dem Cache.</p></div>"#)).isEmpty)
    }

    @Test func aElementWithDialog() {
        // One entry „Callout“; the variant is chosen in the dialog (as with the code block).
        #expect(SlidesElement.callout.name == "Callout")
        #expect(SlidesElement.callout.group == "Building blocks")
        #expect(SlidesElement.callout.needsDialog)
        #expect(SlidesElement.callout.html(in: Deck(language: "de", slides: [])) == nil)
        for search in ["callout", "hinweis", "warnung", "fehler", "info", "achtung"] {
            #expect(SlidesElement.search(search) == [.callout], "\(search)")
        }
        #expect(CalloutVariant.allCases.map(\.name) == ["Info", "Success", "Warning", "Error"])
        #expect(CalloutVariant.allCases.map(\.rawValue) == ["info", "success", "warning", "error"])
    }

    @Test func htmlWithoutLabel() {
        let de = Deck(language: "de", slides: [])
        #expect(SlidesElement.callout(.warning, text: "", in: de) == "<div class=\"callout-warning\">\n  <p>Text des Hinweises</p>\n</div>")
        let en = Deck(language: "en", slides: [])
        #expect(SlidesElement.callout(.error, text: "", in: en) == "<div class=\"callout-error\">\n  <p>Text of the callout</p>\n</div>")
        for variant in CalloutVariant.allCases {
            #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + SlidesElement.callout(variant, text: "", in: de))).isEmpty, "\(variant)")
        }
    }

    @Test func ownTextIsMasked() {
        let de = Deck(language: "de", slides: [])
        #expect(SlidesElement.callout(.info, text: "  Nutze <pre> & <code>  ", in: de)
                == "<div class=\"callout-info\">\n  <p>Nutze &lt;pre&gt; &amp; &lt;code&gt;</p>\n</div>")
    }

    @Test func textLikeInTheNotes() {
        // The editor in the dialog writes Markdown like the notes: paragraphs, lists, bold, italic.
        let de = Deck(language: "de", slides: [])
        #expect(SlidesElement.callout(.info, text: "**Neu** in *Swift 6*\n\n- Typed throws\n- Sendable-Prüfung", in: de)
                == "<div class=\"callout-info\">\n  <p><strong>Neu</strong> in <em>Swift 6</em></p>\n  <ul><li>Typed throws</li><li>Sendable-Prüfung</li></ul>\n</div>")
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + SlidesElement.callout(.info, text: "- a\n- b", in: de))).isEmpty)
    }

    @Test func symbolWithLabelInTheLanguageOfTheDecks() {
        #expect(document(#"<div class="callout-error"><p>Typ ist nicht Sendable</p></div>"#)
            .contains(#"<div class="callout-error"><span class="callout-symbol" role="img" aria-label="Fehler"></span><p>Typ ist nicht Sendable</p></div>"#))
        #expect(document(#"<div class="callout-warning box"><p>x</p></div>"#, language: "en")
            .contains(#"<div class="callout-warning box"><span class="callout-symbol" role="img" aria-label="Warning"></span>"#))
        for (className, name) in [("info", "Info"), ("success", "Erfolg")] {
            #expect(document("<div class='callout-\(className)'><p>x</p></div>").contains(#"aria-label="\#(name)""#), "\(className)")
        }
    }

    @Test func onlyRealCalloutsGetASymbol() {
        // Other classes, neutral callouts and code remain untouched.
        for html in [#"<div class="callout"><p>x</p></div>"#, #"<div class="my-callout-info"><p>x</p></div>"#,
                     #"<pre><code>&lt;div class="callout-info"&gt;</code></pre>"#] {
            #expect(!document(html).contains("callout-symbol\""), "\(html)")
        }
    }

    @Test func hintsStackedHaveGap() {
        #expect(SlidesScaffold.slidesStyle.contains(".callout { margin: 0 0 var(--space-block); }"))
    }

    @Test func designFromTokens() {
        let style = SlidesScaffold.slidesStyle
        // The stripe is an inner shadow: it follows the Theme's corner radius on all four corners.
        #expect(style.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) { color: var(--color-text); border-radius: var(--radius);"))
        #expect(!style.contains("border-left: 8px solid;"))
        #expect(style.contains("@media (forced-colors: active) { :is(.callout-info, .callout-success, .callout-warning, .callout-error) { border: 1px solid CanvasText; border-left-width: 4px; } }"))
        for v in ["info", "success", "warning", "error"] {
            #expect(style.contains(".callout-\(v) { background: var(--color-\(v)-surface); box-shadow: inset 4px 0 0 var(--color-\(v)); }"), "\(v)")
        }
        #expect(style.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) a { color: var(--color-link); }"))
        #expect(style.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) :is(h3, h4, h5) { color: var(--color-heading); }"))
    }

    @Test func symbolIsAOwnElement() {
        let style = SlidesScaffold.slidesStyle
        #expect(style.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) { position: relative; padding-left: calc(var(--space-block) + 4px + 1.6em); }"))
        #expect(style.contains(":is(.callout-info, .callout-success, .callout-warning, .callout-error) > .callout-symbol { position: absolute; left: calc(var(--space-block) + 4px);"))
        for v in ["info", "success", "warning", "error"] {
            #expect(style.contains(".callout-\(v) > .callout-symbol { background: var(--color-\(v)); -webkit-mask: url(\"data:image/svg+xml,"), "\(v)")
        }
        #expect(!style.contains(".callout-info::before"))
        // In contrast mode the area would otherwise stay empty: the symbol then shows the variant in the system's text color.
        #expect(style.contains("@media (forced-colors: active) { :is(.callout-info, .callout-success, .callout-warning, .callout-error) > .callout-symbol { forced-color-adjust: none; background: CanvasText; } }"))
    }

    @Test func textVersionNamesTheLabel() {
        let slide = Slide(id: "a", html: #"<h2>A</h2><div class="callout-info"><p>x</p></div>"#)
        let text = TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false)
        #expect(text.contains("<strong>Info:</strong>"))
        #expect(!text.contains("callout-symbol"))
    }

    @Test func agentWritesNoLabel() {
        #expect(AgentContext.systemPrompt.contains(#"class="callout-warning""#))
        #expect(!AgentContext.systemPrompt.contains("<strong>Warnung:</strong>"))
    }
}

/// One class per variant (ADR 0023).
@Suite("Callout as one class")
struct CalloutAClassNameTests {
    @Test func oldCombinationIsOnOpenAdopted() {
        #expect(Classes.migrated(#"<div class="callout warning"><p>x</p></div>"#) == #"<div class="callout-warning"><p>x</p></div>"#)
        #expect(Classes.migrated(#"<div class="info callout"><p>x</p></div>"#) == #"<div class="callout-info"><p>x</p></div>"#)
        #expect(Classes.migrated(#"<div class="box callout success"><p>x</p></div>"#) == #"<div class="box callout-success"><p>x</p></div>"#)
        // A neutral callout without a variant stays; variants alone (without callout) too.
        #expect(Classes.migrated(#"<div class="callout"><p>x</p></div>"#) == #"<div class="callout"><p>x</p></div>"#)
        #expect(Classes.migrated(#"<li class="info">x</li>"#) == #"<li class="info">x</li>"#)
    }

    @Test func catalogKnowsOnlyTheNewClasses() {
        let names = Classes.catalog.map(\.name)
        #expect(Array(names.filter { $0.hasPrefix("callout") }) == ["callout-info", "callout-success", "callout-warning", "callout-error"])
        for alt in ["callout", "info", "success", "warning", "error"] { #expect(!names.contains(alt), "\(alt)") }
    }

    @Test func previousLabelRemoved() {
        // Otherwise it would be heard twice: once from the symbol, once in the text (ADR 0026).
        #expect(Classes.migrated(#"<div class="callout-warning"><p><strong>Warnung:</strong> Cache leeren</p></div>"#)
                == #"<div class="callout-warning"><p>Cache leeren</p></div>"#)
        #expect(Classes.migrated(#"<div class="callout-error">\#n  <p><b>Error</b> Build failed</p>\#n</div>"#)
                == "<div class=\"callout-error\">\n  <p>Build failed</p>\n</div>")
        #expect(Classes.migrated(#"<div class="callout warning"><p><strong>Warning:</strong> x</p></div>"#)
                == #"<div class="callout-warning"><p>x</p></div>"#)
        // Another highlight at the start stays, as does a label of another variant.
        #expect(Classes.migrated(#"<div class="callout-info"><p><strong>Neu:</strong> x</p></div>"#)
                == #"<div class="callout-info"><p><strong>Neu:</strong> x</p></div>"#)
        #expect(Classes.migrated(#"<div class="callout-info"><p><strong>Fehler:</strong> x</p></div>"#)
                == #"<div class="callout-info"><p><strong>Fehler:</strong> x</p></div>"#)
    }
}
