import Foundation
import Testing
@testable import DevDeckCore

@Suite("English classes")
struct ClassesTests {
    @Test func oldClassesAreRenamed() {
        let alt = #"<ol class="ablauf senkrecht"><li class="akzent">A</li></ol><ul class="gruppe"><li>B</li></ul><ul class="hierarchie"><li>C</li></ul><div class="kasten">D</div>"#
        #expect(Classes.migrated(alt) == #"<ol class="flow-vertical"><li><mark>A</mark></li></ol><ul class="group-horizontal"><li>B</li></ul><ul class="hierarchy"><li>C</li></ul><div class="box">D</div>"#)
    }

    @Test func designClassesAreRenamed() {
        let alt = #"<div class="spalten"><div class="flaeche">1</div><div class="hinweis">2</div></div><div class="kacheln"></div><p class="gedaempft">x</p>"#
        #expect(Classes.migrated(alt) == #"<div class="columns"><div class="box">1</div><div class="callout">2</div></div><div class="columns"></div><p class="muted">x</p>"#)
    }

    @Test func ownClassesAndTextRemain() {
        #expect(Classes.migrated(#"<p class="mein-stil spalten">Hinweis: ablauf und kasten</p>"#)
                == #"<p class="mein-stil columns">Hinweis: ablauf und kasten</p>"#)
        #expect(Classes.migrated(#"<code class="language-swift">let ablauf = 1</code>"#)
                == #"<code class="language-swift">let ablauf = 1</code>"#)
    }

    @Test func singleQuotes() {
        #expect(Classes.migrated("<div class='kasten akzent'>x</div>") == "<div class='box'>x</div>")
    }

    @Test func deckIsOnOpenMigrated() throws {
        let alt = Deck(language: "de", slides: [Slide(id: "a", html: #"<h2>A</h2><div class="kasten">x</div>"#)])
        let loaded = try Deck(package: alt.package())
        #expect(loaded.slides[0].html == #"<h2>A</h2><div class="box">x</div>"#)
    }

    @Test func stepAttributeIsRenamed() {
        #expect(Classes.migrated(#"<pre><code class="language-swift" data-schritte="1 | 2">x</code></pre>"#)
                == #"<pre><code class="language-swift" data-steps="1 | 2">x</code></pre>"#)
    }

    @Test func superfluousRoleAtDecorativeImagesDropsOut() {
        #expect(Classes.migrated(#"<img src="medien/a.png" alt="" role="presentation">"#) == #"<img src="medien/a.png" alt="">"#)
        #expect(Classes.migrated(#"<img class="background" src="medien/a.png" alt="" role="presentation">"#)
                == #"<img class="background" src="medien/a.png" alt="">"#)
        // With a text alternative or on other elements everything stays as it is.
        #expect(Classes.migrated(#"<img src="a.png" alt="Logo">"#) == #"<img src="a.png" alt="Logo">"#)
        #expect(Classes.migrated(#"<table role="presentation"><tr><td>A</td></tr></table>"#) == #"<table role="presentation"><tr><td>A</td></tr></table>"#)
    }

    @Test func maskedCodeStaysUnchanged() {
        let code = #"<pre><code class="language-html">&lt;div class="kasten" data-schritte="1"&gt;</code></pre>"#
        #expect(Classes.migrated(code) == code)
    }

    // MARK: visually-hidden

    @Test func invisibleSlideTitleSatisfiesRule1() {
        let slide = Slide(id: "z", html: #"<h2 class="visually-hidden">Zitat von Grace Hopper</h2><blockquote><p>…</p></blockquote>"#)
        #expect(Rules.standard.check(slide).isEmpty)
        #expect(slide.slideTitle == "Zitat von Grace Hopper")
    }

    @Test func visuallyHiddenIsInScaffold() {
        let slide = Slide(id: "z", html: "<h2>T</h2>")
        let html = SlidesScaffold.document(for: slide, in: Deck(language: "de", slides: [slide]))
        #expect(html.contains(".visually-hidden {"))
        #expect(html.contains("clip: rect(0 0 0 0)"))
    }

    @Test func findingWithoutTitleNamesInvisibleTitle() {
        let findings = Rules.standard.check(Slide(id: "z", html: "<blockquote><p>Zitat</p></blockquote>"))
        #expect(findings.first?.message.contains(#"class="visually-hidden""#) == true)
    }

    @Test func agentKnowsTheEnglishClasses() {
        let prompt = AgentContext.systemPrompt
        for className in ["flow-horizontal", "flow-vertical", "group-horizontal", "group-vertical", "hierarchy", "box", "columns", "columns-2-1", "columns-1-2", "muted", "callout", "push-bottom", "visually-hidden"] {
            #expect(prompt.contains("class=\"\(className)") || prompt.contains(" \(className)\"") || prompt.contains("\"\(className)\""), "\(className)")
        }
        for alt in Classes.renamed.keys {
            #expect(!prompt.contains("\"\(alt)\""), "\(alt)")
            #expect(!prompt.contains("class=\"\(alt)"), "\(alt)")
        }
        for alt in ["wide-left", "wide-right", "class=\"flow\"", "class=\"group\"", "flow vertical", "accent"] {
            #expect(!prompt.contains(alt), "\(alt)")
        }
        #expect(prompt.contains("<li><mark>"))
    }
}

/// One class per variant, highlighting with `<mark>` (ADR 0024).
@Suite("One class per variant")
struct AClassNameJeVariantTests {
    @Test func columnsWithShares() {
        #expect(Classes.migrated(#"<div class="columns wide-left">x</div>"#) == #"<div class="columns-2-1">x</div>"#)
        #expect(Classes.migrated(#"<div class="wide-right columns push-bottom">x</div>"#) == #"<div class="columns-1-2 push-bottom">x</div>"#)
        #expect(Classes.migrated(#"<div class="columns">x</div>"#) == #"<div class="columns">x</div>"#)
        // Without columns the additions had no effect; they remain as separate classes.
        #expect(Classes.migrated(#"<div class="wide-left">x</div>"#) == #"<div class="wide-left">x</div>"#)
    }

    @Test func flowAndGroupHaveAlwaysADirection() {
        #expect(Classes.migrated(#"<ol class="flow">"#) == #"<ol class="flow-horizontal">"#)
        #expect(Classes.migrated(#"<ol class="flow vertical">"#) == #"<ol class="flow-vertical">"#)
        #expect(Classes.migrated(#"<ol class="vertical flow size-lg">"#) == #"<ol class="flow-vertical size-lg">"#)
        #expect(Classes.migrated(#"<ul class="group">"#) == #"<ul class="group-horizontal">"#)
        // New names stay as they are.
        for new in ["flow-horizontal", "flow-vertical", "group-horizontal", "group-vertical", "columns-2-1", "columns-1-2"] {
            #expect(Classes.migrated(#"<ul class="\#(new)">"#) == #"<ul class="\#(new)">"#, "\(new)")
        }
        #expect(Classes.migrated(#"<p class="vertical">x</p>"#) == #"<p class="vertical">x</p>"#)
    }

    @Test func highlightedEntryGetsMark() {
        #expect(Classes.migrated(#"<ol class="flow"><li>A</li><li class="accent">B</li></ol>"#)
                == #"<ol class="flow-horizontal"><li>A</li><li><mark>B</mark></li></ol>"#)
        // Further classes stay; whitespace sits outside mark.
        #expect(Classes.migrated("<li class=\"accent muted\">\n  B <code>x</code>\n</li>")
                == "<li class=\"muted\">\n  <mark>B <code>x</code></mark>\n</li>")
        // In a hierarchy only the text before the sublist – it becomes the node.
        #expect(Classes.migrated(#"<ul class="hierarchy"><li class="akzent">Wurzel<ul><li>Kind</li></ul></li></ul>"#)
                == #"<ul class="hierarchy"><li><mark>Wurzel</mark><ul><li>Kind</li></ul></li></ul>"#)
        // Without text only the class is dropped.
        #expect(Classes.migrated(#"<li class="accent"></li>"#) == "<li></li>")
    }

    @Test func blockContentGetsNoMark() {
        // mark may only wrap text; a paragraph in the entry loses the highlight.
        #expect(Classes.migrated(#"<li class="accent"><p>A</p></li>"#) == "<li><p>A</p></li>")
    }

    @Test func highlightedBoxLosesTheClassName() {
        #expect(Classes.migrated(#"<div class="box accent"><p>x</p></div>"#) == #"<div class="box"><p>x</p></div>"#)
        #expect(Classes.migrated(#"<p class="accent">x</p>"#) == "<p>x</p>")
    }

    @Test func codeStaysUntouched() {
        let code = #"<pre><code class="language-xml">&lt;li class="accent"&gt;A&lt;/li&gt; &lt;ol class="flow"&gt;</code></pre>"#
        #expect(Classes.migrated(code) == code)
    }
}
