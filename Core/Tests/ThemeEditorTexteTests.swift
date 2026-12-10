import Foundation
import Testing
@testable import DevDeckCore

/// Texts of the values in the Theme editor: the title says what it is; the description only where it takes effect or what to
/// watch out for – without group names and without repeating the title.
@Suite("Texte im Theme-Editor")
struct ThemeEditorTexteTests {
    @Test func beschreibungWiederholtWederTitelNochGruppe() {
        for token in TokenSchema.tokens {
            let beschreibung = token.beschreibungText.lowercased()
            #expect(!beschreibung.hasPrefix(token.editorTitel.lowercased()), "\(token.name)")
            #expect(!beschreibung.hasPrefix(token.titelText.lowercased()), "\(token.name)")
            for veraltet in ["callout ", "code:", "kacheln"] { #expect(!beschreibung.contains(veraltet), "\(token.name)") }
        }
    }

    @Test func kurzeTitelImKontextDerGruppe() {
        // Within the group „Text“ suffices; messages outside it (contrast) still use the unambiguous title.
        #expect(TokenSchema.token("font-body")?.editorTitel == "Text")
        #expect(TokenSchema.token("font-code")?.editorTitel == "Code")
        #expect(TokenSchema.token("color-code-background")?.editorTitel == "Hintergrund")
        #expect(TokenSchema.token("color-code-background")?.titelText == "Code-Hintergrund")
        #expect(TokenSchema.token("color-box-border")?.editorTitel == "Rahmen")
        #expect(TokenSchema.token("color-info-surface")?.editorTitel == "Info · Fläche")
        // „Links“ in German is also the direction (English „Left“) – hence „Hyperlinks“.
        #expect(TokenSchema.token("color-link")?.titelText == "Hyperlinks")
        for gruppe in TokenGruppe.allCases {
            let titel = gruppe.tokens.map(\.editorTitel)
            #expect(Set(titel).count == titel.count, "\(gruppe)")
        }
    }

    @Test func leereBeschreibungWennNichtsZuErgaenzenIst() {
        for name in ["color-background", "color-link", "color-on-accent", "font-body", "font-weight-heading", "color-code-text", "syntax-function"] {
            #expect(TokenSchema.token(name)?.beschreibung == "", "\(name)")
        }
        #expect(TokenSchema.token("space-gap")?.beschreibung == "Zwischen Spalten und den Kästen von Abläufen und Gruppen")
    }

    @Test func calloutsHabenEinenEigenenAbschnitt() throws {
        let abschnitte = TokenGruppe.kaesten.abschnitte
        #expect(abschnitte.map(\.titel) == [nil, "Callouts"])
        let callouts = abschnitte[1]
        #expect(callouts.titel == "Callouts")
        #expect(callouts.tokens.map(\.name) == ["callout-style", "color-info", "color-info-surface", "color-success", "color-success-surface",
                                                "color-warning", "color-warning-surface", "color-error", "color-error-surface"])
        #expect(callouts.fussnote == "Farbe: Streifen oder Rahmen und Symbol. Fläche: getönter Hintergrund.")
        for token in callouts.tokens where token.art == .farbe { #expect(token.beschreibung == "", "\(token.name)") }
        // The tables sit with the charts, in a section of their own below the chart tokens.
        let diagramme = TokenGruppe.diagramme.abschnitte
        #expect(diagramme.map(\.titel) == [nil, "Tabellen"])
        #expect(diagramme[1].tokens.map(\.name) == ["table-lines-weight"])
        #expect(diagramme.flatMap(\.tokens) == TokenGruppe.diagramme.tokens)
        // All other groups: one section with all tokens; the font has three (Schriften, Überschriften, Text), which together contain all of them.
        for gruppe in TokenGruppe.allCases where gruppe != .kaesten && gruppe != .schrift && gruppe != .diagramme {
            #expect(gruppe.abschnitte.map(\.tokens) == [gruppe.tokens], "\(gruppe)")
        }
        #expect(TokenGruppe.schrift.abschnitte.flatMap(\.tokens) == TokenGruppe.schrift.tokens)
        #expect(abschnitte.flatMap(\.tokens) == TokenGruppe.kaesten.tokens)
    }

    @Test func englisch() {
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(TokenSchema.token("font-body")?.editorTitel == "Text")
            #expect(TokenSchema.token("color-link")?.titelText == "Hyperlinks")
            #expect(TokenSchema.token("color-info-surface")?.editorTitel == "Info · Surface")
            #expect(TokenGruppe.kaesten.abschnitte[1].fussnote == "Color: stripe or border and icon. Surface: tinted background.")
        }
    }
}

/// Numeric values with stepper: range and step per token; validation, typing and stepper follow the same limits.
@Suite("Wertebereiche")
struct WertebereicheTests {
    @Test(arguments: [
        ("size-base", 24.0, 72.0, 1.0), ("space-slide", 0, 240, 4), ("space-block", 0, 120, 4), ("space-gap", 0, 160, 4),
        ("space-box-y", 0, 80, 2), ("space-box-x", 0, 120, 2),
        ("radius", 0, 64, 2), ("radius-small", 0, 32, 1), ("border-width", 0, 10, 1), ("line-width", 1, 10, 1),
        ("line-height-text", 1.2, 2.0, 0.05), ("line-height-heading", 0.9, 1.6, 0.05),
        ("letter-spacing-heading", -0.1, 0.2, 0.01), ("size-code", 0.6, 1.0, 0.05),
    ])
    func bereichUndSchritt(_ name: String, _ min: Double, _ max: Double, _ schritt: Double) throws {
        let token = try #require(TokenSchema.token(name))
        #expect(token.bereich == min...max, "\(name)")
        #expect(token.schritt == schritt, "\(name)")
        #expect(token.mitStepper)
        #expect(token.pruefe(token.formatiert(max)) == nil, "\(name)")
        #expect(token.pruefe(token.formatiert(max + schritt)) != nil, "\(name)")
        #expect(token.pruefe(token.standardwert) == nil, "\(name)")
    }

    @Test func ohneStepper() {
        for name in ["color-text", "font-body", "font-weight-heading", "size-scale"] {
            #expect(TokenSchema.token(name)?.mitStepper == false, "\(name)")
        }
    }

    @Test func formatMitEinheitOhneRundungsfehler() throws {
        #expect(TokenSchema.token("radius")!.formatiert(14) == "14px")
        #expect(TokenSchema.token("line-height-text")!.formatiert(1.4 + 0.05) == "1.45")
        #expect(TokenSchema.token("letter-spacing-heading")!.formatiert(-0.01 - 0.01) == "-0.02em")
        #expect(TokenSchema.token("size-code")!.formatiert(0.8) == "0.8")
        #expect(TokenSchema.token("radius")!.zahl(aus: "12px") == 12)
        #expect(TokenSchema.token("letter-spacing-heading")!.zahl(aus: "-0.02em") == -0.02)
        #expect(TokenSchema.token("letter-spacing-heading")!.zahl(aus: "0") == 0)
        #expect(TokenSchema.token("line-height-text")!.zahl(aus: "1.4") == 1.4)
    }

    @Test func eingabeMitEinheit() {
        #expect(TokenSchema.token("letter-spacing-heading")!.wert(ausEingabe: "-0,02") == "-0.02em")
        #expect(TokenSchema.token("line-height-text")!.wert(ausEingabe: "1,5") == "1.5")
        // Minus only where the range allows negative values.
        #expect(TokenSchema.token("radius")!.wert(ausEingabe: "-4") == "4px")
        #expect(TokenSchema.token("radius")!.wert(ausEingabe: "") == "")
    }

    @Test func hoechstwertMitMeldung() {
        let meldung = TokenSchema.token("space-slide")!.pruefe("300px")
        #expect(meldung == "Höchstens 240px.")
        Lokalisierung.$ueberschrieben.withValue("en") {
            #expect(TokenSchema.token("space-slide")!.pruefe("300px") == "At most 240px.")
        }
    }
}

@Suite("Innenabstand der Kästen")
struct KastenAbstandTests {
    @Test func zweiTokensImReiterKaesten() {
        for name in ["space-box-y", "space-box-x"] {
            #expect(TokenSchema.token(name)?.gruppe == .kaesten)
        }
        #expect(TokenSchema.token("space-box-y")?.standardwert == "16px")
        #expect(TokenSchema.token("space-box-x")?.standardwert == "32px")
    }

    @Test func kaestenNutzenDenInnenabstand() {
        let css = FolienGeruest.folienStil
        #expect(css.contains("padding: var(--space-box-y) var(--space-box-x);"))
        #expect(!css.contains("padding: calc(var(--space-block) / 2) var(--space-block); align-content"))
    }
}
