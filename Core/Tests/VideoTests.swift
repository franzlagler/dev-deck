import Foundation
import Testing
@testable import DevDeckCore

@Suite("Regel „Videos“: Video")
struct VideoRuleTests {
    private func findings(_ html: String) -> [Finding] {
        Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).filter { $0.rule == .video }
    }

    private let subtitle = #"<track kind="captions" src="medien/demo.vtt" srclang="de" label="Deutsch">"#


    @Test func withToneSubtitleAndAudioDescription() {
        #expect(findings(#"<video src="medien/demo.mp4" controls data-audio-description="not-needed">\#(subtitle)</video>"#).isEmpty)
        #expect(findings(#"<video src="medien/demo.mp4" controls data-audio-description="included">\#(subtitle)</video>"#).isEmpty)
    }

    @Test func withToneWithoutSubtitle() {
        let found = findings(#"<video src="medien/demo.mp4" controls data-audio-description="not-needed"></video>"#)
        #expect(found.count == 1)
        #expect(found.first?.message.contains("Untertitel") == true)
        // Subtitles of another kind (e.g. subtitles) are not enough.
        #expect(findings(#"<video src="medien/demo.mp4" controls data-audio-description="not-needed"><track kind="subtitles" src="medien/demo.vtt"></video>"#).count == 1)
    }

    @Test func withToneWithoutSpecificationForAudioDescription() {
        let found = findings(#"<video src="medien/demo.mp4" controls>\#(subtitle)</video>"#)
        #expect(found.count == 1)
        #expect(found.first?.message.contains("data-audio-description") == true)
        #expect(findings(#"<video src="medien/demo.mp4" controls data-audio-description="vielleicht">\#(subtitle)</video>"#).count == 1)
    }

    @Test func withoutToneWithDescription() {
        #expect(findings(#"<figure><video src="medien/demo.mp4" controls muted></video><figcaption>Ein Klick auf Teilen öffnet den Dialog.</figcaption></figure>"#).isEmpty)
        #expect(findings(#"<video src="medien/demo.mp4" controls muted aria-describedby="b"></video><p id="b">Beschreibung</p>"#).isEmpty)
    }

    @Test func withoutToneWithoutDescription() {
        let found = findings(#"<video src="medien/demo.mp4" controls muted></video>"#)
        #expect(found.count == 1)
        #expect(found.first?.message.contains("Description") == true)
        #expect(findings(#"<figure><video src="medien/demo.mp4" controls muted></video><figcaption> </figcaption></figure>"#).count == 1)
    }

    @Test func alwaysControls() {
        let found = findings(#"<figure><video src="medien/demo.mp4" muted></video><figcaption>B</figcaption></figure>"#)
        #expect(found.count == 1)
        #expect(found.first?.message.contains("controls") == true)
    }

    @Test func autoplayOnlyWithoutTone() {
        #expect(findings(#"<figure><video src="medien/demo.mp4" controls muted autoplay loop></video><figcaption>B</figcaption></figure>"#).isEmpty)
        let withTone = findings(#"<video src="medien/demo.mp4" controls autoplay data-audio-description="not-needed">\#(subtitle)</video>"#)
        #expect(withTone.count == 1)
        #expect(withTone.first?.message.contains("autoplay") == true)
    }
}

@Suite("Video als Element")
struct VideoElementTests {
    private func deck(_ language: String = "de") -> Deck {
        var d = Deck(language: language, slides: [Slide(id: "a", html: "<h2>A</h2>")])
        d.addMediumAdd(fileName: "demo.mp4", data: Data([1]))
        d.addMediumAdd(fileName: "demo.vtt", data: Data("WEBVTT".utf8))
        d.addMediumAdd(fileName: "demo-standbild.jpg", data: Data([2]))
        return d
    }

    @Test func videosAndSubtitleAreMedia() {
        #expect(Deck.isSupportedMedium("demo.mp4"))
        #expect(Deck.isSupportedMedium("demo.MOV"))
        #expect(Deck.isSupportedMedium("demo.m4v"))
        #expect(Deck.isSupportedMedium("demo.vtt"))
        #expect(Deck.kind(ofMedium: "demo.mp4") == .video)
        #expect(Deck.kind(ofMedium: "demo.vtt") == .subtitle)
        #expect(Deck.kind(ofMedium: "logo.png") == .image)
    }

    @Test func withToneAndSubtitles() {
        let d = deck()
        let html = d.videoHTML(.init(medium: "demo.mp4", withTone: true, subtitle: "demo.vtt", audioDescription: .notNecessary,
                                     description: "", stillImage: "demo-standbild.jpg"))
        #expect(html == """
        <figure>
          <video src="medien/demo.mp4" controls poster="medien/demo-standbild.jpg" data-audio-description="not-needed">
            <track kind="captions" src="medien/demo.vtt" srclang="de" label="Deutsch">
          </video>
        </figure>
        """)
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
        #expect(ReferenceCheck.check(Deck(language: "de", slides: [Slide(id: "s", html: "<h2>T</h2>" + html)], media: d.media)).isEmpty)
    }

    @Test func withoutToneWithDescription() {
        let html = deck("en").videoHTML(.init(medium: "demo.mp4", withTone: false, subtitle: nil, audioDescription: nil,
                                             description: "Clicking “Share” <opens> the dialog.", stillImage: nil))
        #expect(html == """
        <figure>
          <video src="medien/demo.mp4" controls muted></video>
          <figcaption>Clicking “Share” &lt;opens&gt; the dialog.</figcaption>
        </figure>
        """)
        #expect(Rules.standard.check(Slide(id: "s", html: "<h2>T</h2>" + html)).isEmpty)
    }

    @Test func subtitleLabelInTheLanguageOfTheDecks() {
        let html = deck("en").videoHTML(.init(medium: "demo.mp4", withTone: true, subtitle: "demo.vtt", audioDescription: .inTone,
                                             description: "", stillImage: nil))
        #expect(html.contains(#"<track kind="captions" src="medien/demo.vtt" srclang="en" label="English">"#))
        #expect(html.contains(#"data-audio-description="included""#))
    }

    @Test func referencesOnVideoSubtitleAndStillImage() {
        let html = #"<video src="medien/fehlt.mp4" poster="medien/fehlt.jpg" controls><track kind="captions" src="medien/fehlt.vtt"></video>"#
        let error = ReferenceCheck.check(Deck(language: "de", slides: [Slide(id: "s", html: html)]))
        #expect(Set(error.map(\.reference)) == ["medien/fehlt.mp4", "medien/fehlt.jpg", "medien/fehlt.vtt"])
        var d = deck()
        d.slides[0].html = "<h2>A</h2>" + d.videoHTML(.init(medium: "demo.mp4", withTone: true, subtitle: "demo.vtt",
                                                          audioDescription: .notNecessary, description: "", stillImage: "demo-standbild.jpg"))
        #expect(d.usages(ofMedium: "demo.vtt") == ["a"])
        #expect(d.usages(ofMedium: "demo-standbild.jpg") == ["a"])
    }

    @Test func textVersionTakesTheImageCaption() {
        let slide = Slide(id: "a", html: #"<h2>A</h2><figure><video src="medien/demo.mp4" controls muted></video><figcaption>Der Dialog öffnet sich.</figcaption></figure>"#)
        let html = TextVersion.html(for: Deck(language: "de", slides: [slide]), withNotes: false)
        #expect(html.contains("Der Dialog öffnet sich."))
        #expect(!html.contains("<video") && !html.contains("demo.mp4"))
    }

    @Test func scaffoldFitsVideosA() {
        #expect(SlidesScaffold.slidesStyle.contains("img, svg, video { max-width: 100%; }"))
    }

    @Test func elementInTheGallery() {
        #expect(SlidesElement.video.group == "Medien")
        #expect(SlidesElement.video.needsDialog)
        #expect(SlidesElement.video.name == "Video")
    }

    @Test func agentKnowsTheRule() {
        #expect(AgentContext.systemPrompt.contains("data-audio-description"))
        #expect(AgentContext.systemPrompt.contains(#"kind="captions""#))
    }
}

@Suite("Video im HTML-Export")
struct VideoExportTests {
    private var script: String {
        String(decoding: HTMLExport.files(for: Deck(language: "de", slides: []))["steuerung.js"]!, as: UTF8.self)
    }

    @Test func spaceBarInTheVideoControlsPagesNot() {
        #expect(script.contains(#"if (ereignis.target.closest?.("video")) return;"#))
    }

    @Test func keyVStartsAndStopsTheVideo() {
        #expect(script.contains(#"else if (taste === "v" || taste === "V") video();"#))
    }

    @Test func slideChangeHoldsVideosAn() {
        // A video on a slide that has been left must not keep playing invisibly.
        #expect(script.contains(#"for (const v of document.querySelectorAll("video")) v.pause();"#))
    }

    @Test func videoAndSubtitleAreCarriedOver() {
        var d = Deck(language: "de", slides: [])
        d.addMediumAdd(fileName: "demo.mp4", data: Data([1]))
        d.addMediumAdd(fileName: "demo.vtt", data: Data([2]))
        let files = HTMLExport.files(for: d)
        #expect(files["medien/demo.mp4"] != nil && files["medien/demo.vtt"] != nil)
    }
}
