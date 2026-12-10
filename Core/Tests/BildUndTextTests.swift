import CoreGraphics
import Foundation
import ImageIO
import Testing
import UniformTypeIdentifiers
@testable import DevDeckCore

/// Dim image, title in a box, text checked on the unchanged image (ADR 0029).
@Suite("Image and text")
struct BildUndTextTests {
    /// PNG 160 × 90: `links` on the left, `rechts` on the right (gray values 0…1).
    static func bild(links: CGFloat, rechts: CGFloat) -> Data {
        let ctx = CGContext(data: nil, width: 160, height: 90, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: links, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 80, height: 90))
        ctx.setFillColor(CGColor(gray: rechts, alpha: 1)); ctx.fill(CGRect(x: 80, y: 0, width: 80, height: 90))
        let daten = NSMutableData()
        let ziel = CGImageDestinationCreateWithData(daten, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(ziel, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(ziel)
        return daten as Data
    }

    /// PNG 160 × 90: on the left `dunkel` (share 0…1 of the width) almost black, the rest almost white – an image with two zones.
    static func zweiZonen(dunkel: CGFloat) -> Data {
        let ctx = CGContext(data: nil, width: 160, height: 90, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 0.97, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 160, height: 90))
        ctx.setFillColor(CGColor(gray: 0.05, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 160 * dunkel, height: 90))
        let daten = NSMutableData()
        let ziel = CGImageDestinationCreateWithData(daten, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(ziel, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(ziel)
        return daten as Data
    }

    /// PNG 640 × 360: white with fine black lines (2 px wide, every 8 px) – like text or a fine pattern.
    static func feinesMuster() -> Data {
        let ctx = CGContext(data: nil, width: 640, height: 360, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 640, height: 360))
        ctx.setFillColor(CGColor(gray: 0, alpha: 1))
        for x in stride(from: 0, to: 640, by: 8) { ctx.fill(CGRect(x: x, y: 0, width: 2, height: 360)) }
        let daten = NSMutableData()
        let ziel = CGImageDestinationCreateWithData(daten, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(ziel, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(ziel)
        return daten as Data
    }

    private func titelfolie(_ html: String = "<hgroup><h2>Titel</h2><p>Untertitel</p></hgroup>") -> Slide {
        Slide(id: "t", html: html, hintergrund: .bild("foto.png"), folienart: .titelfolie)
    }

    private func deck(_ slide: Slide, bild: Data, theme: Theme = ThemeBibliothek.hell) -> Deck {
        Deck(sprache: "de", slides: [slide], medien: ["foto.png": bild], theme: theme)
    }

    private func befunde(_ d: Deck) -> [Befund] { Regelwerk.standard.pruefe(d).filter { $0.regel == .textAufBild } }

    // MARK: Options

    @Test func optionenJeBereich() throws {
        for p in ["title", "section", "statement", "content", "split", "agenda"] {
            let abschwaechen = try #require(GestaltungsSchema.option("\(p)-image-soften"), "\(p)")
            #expect(abschwaechen.standardwert == "on" && abschwaechen.auswahl.map(\.wert) == ["on", "off"])
            #expect(abschwaechen.istBildEinstellung)
            let farbe = try #require(GestaltungsSchema.option("\(p)-image-color"), "\(p)")
            #expect(farbe.standardwert == "auto" && farbe.auswahl.map(\.wert) == ["auto", "light", "dark"])
        }
        #expect(!GestaltungsSchema.optionen.contains { $0.name.hasSuffix("-image-text") })
    }

    @Test func alteOptionEntfaellt() throws {
        let json = #"{"name":"T","werte":{},"gestaltung":{"title-image-text":"box"}}"#
        let t = try JSONDecoder().decode(Theme.self, from: Data(json.utf8))
        #expect(t.gestaltungswerte["title-image-text"] == nil)
        #expect(t.bildAbgeschwaecht(fuer: titelfolie()))
    }

    @Test func folieUeberschreibtUndWirdGespeichert() throws {
        var s = titelfolie()
        #expect(ThemeBibliothek.hell.bildAbgeschwaecht(fuer: s))
        s.bildAbschwaechen = false
        s.bildTextfarbe = .hell
        #expect(!ThemeBibliothek.hell.bildAbgeschwaecht(fuer: s))
        let gelesen = try Deck(package: deck(s, bild: Self.bild(links: 0, rechts: 0)).package()).slides[0]
        #expect(gelesen.bildAbschwaechen == false && gelesen.bildTextfarbe == .hell)
        var t = ThemeBibliothek.hell
        t.gestaltungswerte["title-image-soften"] = "off"
        #expect(!t.bildAbgeschwaecht(fuer: titelfolie()))
    }

    // MARK: Stylesheet

    @Test func schleierNurWennAbgeschwaecht() {
        let css = Gestaltung.css(fuer: ThemeBibliothek.hell)
        #expect(css.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]) > .title-slide::before"))
        #expect(css.contains("section[aria-roledescription]:has(> img.background):not([data-image-plain]):not(:has(> .title-slide, > .section, > .statement))::after"))
        // The box of the Vorlage no longer exists – it is a class.
        #expect(!css.contains("max-width: 75%; }"))
        #expect(FolienGeruest.folienStil.contains(":is(.title-slide, .section, .statement) > .box { flex: none; width: fit-content; max-width: 75%; margin: 0; }"))
        var s = titelfolie(); s.bildAbschwaechen = false
        #expect(FolienGeruest.dokument(fuer: s, in: deck(s, bild: Self.bild(links: 0, rechts: 0))).contains(" data-image-plain>"))
        #expect(!FolienGeruest.dokument(fuer: titelfolie(), in: deck(titelfolie(), bild: Self.bild(links: 0, rechts: 0))).contains(" data-image-plain>"))
    }

    // MARK: Check image and text color

    @Test func automatischeTextfarbe() {
        var s = titelfolie(); s.bildAbschwaechen = false
        let dunkel = deck(s, bild: Self.bild(links: 0.05, rechts: 0.05))
        #expect(dunkel.textfarbeAufBild(fuer: s) == ThemeBibliothek.hell.wert("color-background"))
        let hell = deck(s, bild: Self.bild(links: 0.97, rechts: 0.97))
        #expect(hell.textfarbeAufBild(fuer: s) == ThemeBibliothek.hell.wert("color-text"))
        // Dimmed has no text color of its own.
        #expect(deck(titelfolie(), bild: Self.bild(links: 0.05, rechts: 0.05)).textfarbeAufBild(fuer: titelfolie()) == nil)
        // The color applies to the slide's text; boxes keep theirs.
        let html = FolienGeruest.dokument(fuer: s, in: dunkel)
        #expect(html.contains("--color-heading: \(ThemeBibliothek.hell.wert("color-background"));"))
    }

    /// For mixed images, what counts is on how much of the area a color is readable – not the single worst
    /// point, which is close to 1 : 1 for both colors and would leave the choice to chance.
    @Test func automatischWaehltDieFarbeFuerDenGroesstenTeil() {
        var s = Slide(id: "i", html: "<h2>Titel</h2>", hintergrund: .bild("foto.png")); s.bildAbschwaechen = false
        let hell = ThemeBibliothek.hell.wert("color-background"), dunkel = ThemeBibliothek.hell.wert("color-text")
        // Three quarters dark: light text.
        #expect(deck(s, bild: Self.zweiZonen(dunkel: 0.75)).textfarbeAufBild(fuer: s) == hell)
        // Three quarters light: dark text.
        #expect(deck(s, bild: Self.zweiZonen(dunkel: 0.25)).textfarbeAufBild(fuer: s) == dunkel)
    }

    /// Every unchanged image gets a general notice – never with a value.
    @Test func befundBittetUmEigenePruefung() {
        var s = titelfolie(); s.bildAbschwaechen = false
        // Calm dark image, light text: enough contrast – still a notice, without a number.
        let ruhig = befunde(deck(s, bild: Self.bild(links: 0.05, rechts: 0.05)))
        #expect(ruhig.count == 1 && ruhig.first?.stufe == .zuPruefen)
        #expect(ruhig.first?.meldung.contains("selbst") == true)
        #expect(ruhig.first?.meldung.contains("Bild abschwächen") == true)
        #expect(ruhig.first?.meldung.contains(" : 1") == false)
        // Mixed image: the same notice, here too without a value.
        let gemischt = befunde(deck(s, bild: Self.bild(links: 0.0, rechts: 1.0))).first?.meldung ?? ""
        #expect(!gemischt.contains(" : 1"))
        #expect(gemischt.contains("selbst") && gemischt.contains("Bild abschwächen"))
    }

    @Test func abgeschwaechtesBildBrauchtKeinenHinweis() {
        #expect(befunde(deck(titelfolie(), bild: Self.bild(links: 0.0, rechts: 1.0))).isEmpty)
    }

    @Test func regel13PrueftTextAufUnveraendertemBild() {
        var s = titelfolie(); s.bildAbschwaechen = false
        // Calm dark image: Automatic picks light – enough contrast, only the general notice.
        #expect(befunde(deck(s, bild: Self.bild(links: 0.05, rechts: 0.05))).allSatisfy { !$0.meldung.contains(" : 1") })
        // Forced dark on dark: the same notice, without a value.
        s.bildTextfarbe = .dunkel
        let gefunden = befunde(deck(s, bild: Self.bild(links: 0.05, rechts: 0.05)))
        #expect(gefunden.count == 1)
        #expect(gefunden.first?.meldung.contains(" : 1") == false)
        #expect(gefunden.first?.meldung.contains("Bild abschwächen") == true)
        // Half black, half white under the title (bottom left to the middle): no color suffices.
        s.bildTextfarbe = nil
        #expect(befunde(deck(s, bild: Self.bild(links: 0.0, rechts: 1.0))).count == 1)
    }

    @Test func feineDetailsWerdenNichtWeggemittelt() {
        // Text over a fine pattern is hard to read, even if the image looks light gray on average.
        var s = titelfolie(); s.bildAbschwaechen = false
        #expect(befunde(deck(s, bild: Self.feinesMuster())).count == 1)
    }

    /// PNG 90 × 160 (portrait): top third black, the rest white.
    static func hochkant() -> Data {
        let ctx = CGContext(data: nil, width: 90, height: 160, bitsPerComponent: 8, bytesPerRow: 0,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.setFillColor(CGColor(gray: 1, alpha: 1)); ctx.fill(CGRect(x: 0, y: 0, width: 90, height: 160))
        ctx.setFillColor(CGColor(gray: 0, alpha: 1)); ctx.fill(CGRect(x: 0, y: 110, width: 90, height: 50))
        let daten = NSMutableData()
        let ziel = CGImageDestinationCreateWithData(daten, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(ziel, ctx.makeImage()!, nil)
        CGImageDestinationFinalize(ziel)
        return daten as Data
    }

    @Test func geprueftWirdDerSichtbareAusschnitt() {
        // „Füllen“ shows only the middle of a portrait image; the black top third is not visible.
        // On the visible white, dark text suffices – only the general notice.
        let s = Slide(id: "i", html: "<h2>Titel</h2><p>Text</p>", hintergrund: .bild("foto.png"), bildAbschwaechen: false)
        #expect(befunde(deck(s, bild: Self.hochkant())).allSatisfy { !$0.meldung.contains(" : 1") })
        // When fitted, the whole image is visible – then the black counts too.
        let eingepasst = Slide(id: "i", html: "<h2>Titel</h2><p>Text</p>", hintergrund: .bild("foto.png", darstellung: .einpassen), bildAbschwaechen: false)
        let ganz = befunde(deck(eingepasst, bild: Self.hochkant()))
        #expect(ganz.count == 1 && ganz.first?.meldung.contains(" : 1") == false)
    }

    @Test func abgeschwaechtOderImKastenOhneBefund() {
        let unruhig = Self.bild(links: 0.0, rechts: 1.0)
        #expect(befunde(deck(titelfolie(), bild: unruhig)).isEmpty)
        var imKasten = titelfolie().mitTitelImKasten(true)
        imKasten.bildAbschwaechen = false
        #expect(befunde(deck(imKasten, bild: unruhig)).isEmpty)
    }

    @Test func themeBildWirdGeprueft() {
        var t = ThemeBibliothek.hell
        t.gestaltungswerte["title-background"] = "image"
        t.gestaltungswerte["title-image-soften"] = "off"
        t.gestaltungswerte["title-image-color"] = "dark"
        t.bilder["title-background"] = Self.bild(links: 0.05, rechts: 0.05)
        let s = Slide(id: "t", html: "<hgroup><h2>Titel</h2><p>U</p></hgroup>", folienart: .titelfolie)
        #expect(befunde(Deck(sprache: "de", slides: [s], theme: t)).count == 1)
    }

    // MARK: Title in a box

    @Test func titelImKastenAlsKlasse() {
        let t = titelfolie()
        #expect(!t.titelImKasten)
        let an = t.mitTitelImKasten(true)
        #expect(an.html == #"<hgroup class="box"><h2>Titel</h2><p>Untertitel</p></hgroup>"#)
        #expect(an.titelImKasten)
        #expect(an.mitTitelImKasten(false).html == t.html)
        // Section without hgroup: Dachzeile and title go into one box together.
        let section = Slide(id: "s", html: "<p>Teil 2</p>\n<h2>Fehler</h2>", folienart: .section)
        let sectionAn = section.mitTitelImKasten(true)
        #expect(sectionAn.html == "<div class=\"box\">\n<p>Teil 2</p>\n<h2>Fehler</h2>\n</div>")
        #expect(sectionAn.titelImKasten)
        #expect(sectionAn.mitTitelImKasten(false).html == section.html)
        #expect(Gestaltung.css(fuer: ThemeBibliothek.hell).contains(".section > .box > p:first-child"))
    }
}
