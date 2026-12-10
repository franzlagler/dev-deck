import Foundation
import Testing
@testable import DevDeckCore

/// Poster image and subtitles belong to their video and appear only in its details (ADR 0014).
@Suite("Zubehör eines Videos")
struct VideoAccessoriesTests {
    private func deck() -> Deck {
        var d = Deck(language: "de", slides: [Slide(id: "a", html: "<h2>A</h2>")])
        d.addMediumAdd(fileName: "demo.mp4", data: Data([1]))
        d.addMediumAdd(fileName: "logo.png", data: Data([2]))
        return d
    }

    @Test func stillImageBelongsToTheVideo() {
        var d = deck()
        let name = d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")
        #expect(name == "demo-standbild.jpg")
        #expect(d.media[name] == Data([3]))
        #expect(d.accessories(ofVideo: "demo.mp4").stillImage == name)
        #expect(d.isAccessories(name))
        #expect(d.mainMedia == ["demo.mp4", "logo.png"])
    }

    @Test func ownStillImageReplacesAndKeepsTheNames() {
        var d = deck()
        d.slides[0].html = "<h2>A</h2>" + d.videoHTML(.init(medium: "demo.mp4", withTone: false, subtitle: nil, audioDescription: nil,
                                                          description: "B", stillImage: d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")))
        // A self-chosen image replaces the first image – under the same name so that slides get no reference error.
        let new = d.addStillImageAdd(Data([9]), toVideo: "demo.mp4")
        #expect(new == "demo-standbild.jpg")
        #expect(d.media[new] == Data([9]))
        #expect(d.media.keys.filter { $0.contains("stillImage") }.count == 1)
        #expect(ReferenceCheck.check(d).isEmpty)
    }

    @Test func subtitleBelongToTheVideo() {
        var d = deck()
        let de = d.addSubtitleAdd(fileName: "Demo DE.vtt", data: Data("WEBVTT".utf8), toVideo: "demo.mp4")
        let en = d.addSubtitleAdd(fileName: "demo-en.vtt", data: Data("WEBVTT".utf8), toVideo: "demo.mp4")
        #expect(d.accessories(ofVideo: "demo.mp4").subtitle == [de, en])
        #expect(d.mainMedia == ["demo.mp4", "logo.png"])
        d.removeSubtitle(de, ofVideo: "demo.mp4")
        #expect(d.accessories(ofVideo: "demo.mp4").subtitle == [en])
        #expect(d.media[de] == nil)
    }

    @Test func looseSubtitleFindsBeVideoAtNames() {
        var d = deck()
        #expect(d.videoForSubtitle("demo.vtt") == "demo.mp4")
        #expect(d.videoForSubtitle("demo.de.vtt") == "demo.mp4")
        #expect(d.videoForSubtitle("anderes.vtt") == nil)
    }

    @Test func deleteTakesTheAccessoriesWith() {
        var d = deck()
        let stillImage = d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")
        let subtitle = d.addSubtitleAdd(fileName: "demo.vtt", data: Data([4]), toVideo: "demo.mp4")
        d.deleteMedium("demo.mp4")
        #expect(d.media[stillImage] == nil && d.media[subtitle] == nil)
        #expect(d.accessories.isEmpty)
    }

    @Test func renameKeepsTheMapping() throws {
        var d = deck()
        let stillImage = d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")
        let new = try d.renameMediumFor("demo.mp4", in: "Einführung")
        #expect(new == "einfuehrung.mp4")
        #expect(d.accessories(ofVideo: "einfuehrung.mp4").stillImage == stillImage)
        #expect(d.accessories["demo.mp4"] == nil)
    }

    @Test func isInPackageStored() throws {
        var d = deck()
        d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")
        d.addSubtitleAdd(fileName: "demo.vtt", data: Data([4]), toVideo: "demo.mp4")
        let loaded = try Deck(package: d.package())
        #expect(loaded == d)
        #expect(loaded.accessories(ofVideo: "demo.mp4").subtitle == ["demo.vtt"])
    }

    @Test func videoHTMLTakesTheStillImageOfTheVideos() {
        var d = deck()
        d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")
        let html = d.videoHTML(.init(medium: "demo.mp4", withTone: false, subtitle: nil, audioDescription: nil,
                                     description: "B", stillImage: d.accessories(ofVideo: "demo.mp4").stillImage))
        #expect(html.contains(#"poster="medien/demo-standbild.jpg""#))
    }
}

@Suite("Agent sieht Videos mit Zubehör")
struct AgentVideoTests {
    @Test func mediaListNamesAccessoriesOnVideo() {
        var d = Deck(language: "de", slides: [])
        d.addMediumAdd(fileName: "demo.mp4", data: Data([1]))
        d.addMediumAdd(fileName: "logo.png", data: Data([2]))
        d.addStillImageAdd(Data([3]), toVideo: "demo.mp4")
        d.addSubtitleAdd(fileName: "demo.vtt", data: Data([4]), toVideo: "demo.mp4")
        var w = AgentTools()
        let list = w.runFrom(name: "media_list", input: [:], deck: &d).content["media"]?.list ?? []
        #expect(list.map { $0["name"]?.text } == ["demo.mp4", "logo.png"])
        let video = list[0]
        #expect(video["kind"]?.text == "video")
        #expect(video["stillImage"]?.text == "medien/demo-standbild.jpg")
        #expect(video["subtitle"]?.list == ["medien/demo.vtt"])
        #expect(video["img"] == nil)
        #expect(list[1]["kind"]?.text == "image")
        #expect(list[1]["img"]?.text == #"<img src="medien/logo.png">"#)
    }
}
