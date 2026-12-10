import Testing
@testable import DevDeckCore

/// Images and videos fit into the space of the slide without overflowing or being scaled up.
@Suite("Medien einpassen")
struct MediaFitTests {
    private let style = SlidesScaffold.slidesStyle
    private let container = ":is(section[aria-roledescription], :is(.columns, .columns-2-1, .columns-1-2) > *)"

    @Test func onlyWithMediaIsTheSlideForColumn() {
        #expect(style.contains("\(container):has(> figure, > img:not(.background), > video) { display: flex; flex-direction: column; min-height: 0; }"))
    }

    @Test func mediaShrinkOnlyAndKeepTheirAspectRatio() {
        #expect(style.contains("\(container) > figure { flex: 0 1 auto; min-height: 0; display: flex; flex-direction: column; align-items: flex-start; }"))
        #expect(style.contains("\(container) > figure > :is(img, video), \(container) > :is(img:not(.background), video) { flex: 0 1 auto; min-height: 0; max-width: 100%; object-fit: contain; align-self: flex-start; }"))
    }

    @Test func imageCaptionStaysVisible() {
        #expect(style.contains("\(container) > figure > figcaption { flex: none; }"))
    }

    @Test func columnsLimitTheirHeight() {
        #expect(style.contains("section[aria-roledescription] > :is(.columns, .columns-2-1, .columns-1-2) { flex: 1; min-height: 0; grid-auto-rows: minmax(0, 1fr); margin: 0; }"))
    }
}
