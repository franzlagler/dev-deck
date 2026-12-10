import Foundation
import Testing
@testable import DevDeckCore

/// Pixelwerte im Theme-Editor: Man ändert nur die Zahl, „px“ steht fest dahinter. Gespeichert wird weiter „12px“.
@Suite("Pixelwerte")
struct PixelwerteTests {
    @Test func welcheTokensInPixelnSind() {
        for name in ["size-base", "space-slide", "space-block", "space-gap", "radius", "radius-small", "border-width", "line-width"] {
            #expect(TokenSchema.token(name)?.inPixeln == true, "\(name)")
        }
        for name in ["color-text", "font-body", "line-height-text", "letter-spacing-heading", "size-scale", "size-code"] {
            #expect(TokenSchema.token(name)?.inPixeln == false, "\(name)")
        }
    }

    @Test func zahlOhneEinheit() {
        #expect(TokenDefinition.pixelzahl("12px") == "12")
        #expect(TokenDefinition.pixelzahl("1.5px") == "1.5")
        #expect(TokenDefinition.pixelzahl("0px") == "0")
        #expect(TokenDefinition.pixelzahl(" 40px ") == "40")
    }

    @Test func eingabeWirdZumPixelwert() {
        #expect(TokenDefinition.pixelwert(ausEingabe: "12") == "12px")
        #expect(TokenDefinition.pixelwert(ausEingabe: "0") == "0px")
        // Komma wie im Deutschen, eingefügtes „px“ und Leerraum stören nicht.
        #expect(TokenDefinition.pixelwert(ausEingabe: "1,5") == "1.5px")
        #expect(TokenDefinition.pixelwert(ausEingabe: " 24px ") == "24px")
        #expect(TokenDefinition.pixelwert(ausEingabe: "2.5.1") == "2.51px")
        // Ohne Ziffer bleibt es leer – der Editor zeigt dann die Meldung, es gilt der Standardwert.
        #expect(TokenDefinition.pixelwert(ausEingabe: "") == "")
        #expect(TokenDefinition.pixelwert(ausEingabe: "abc") == "")
    }
}

/// Rahmen und Linien getrennt: Rahmen dürfen verschwinden, Linien der Hierarchie nie (WCAG 1.4.11).
@Suite("Rahmen- und Linienstärke")
struct RahmenUndLinienTests {
    @Test func rahmenstaerkeVonNullBisZehn() throws {
        let token = try #require(TokenSchema.token("border-width"))
        #expect(token.titelText == "Rahmenstärke")
        for wert in ["0px", "1px", "2.5px", "10px"] { #expect(token.pruefe(wert) == nil, "\(wert)") }
        for wert in ["11px", "-1px"] { #expect(token.pruefe(wert) != nil, "\(wert)") }
    }

    @Test func linienstaerkeVonEinsBisZehn() throws {
        let token = try #require(TokenSchema.token("line-width"))
        #expect(token.titelText == "Linienstärke")
        #expect(token.gruppe == .kaesten)
        #expect(token.erbtVon == "border-width")
        for wert in ["1px", "10px"] { #expect(token.pruefe(wert) == nil, "\(wert)") }
        for wert in ["0px", "0.5px", "11px"] { #expect(token.pruefe(wert) != nil, "\(wert)") }
        let namen = TokenGruppe.kaesten.tokens.map(\.name)
        #expect(namen.firstIndex(of: "line-width") == namen.firstIndex(of: "border-width")! + 1)
    }

    @Test func linieErbtDieRahmenstaerkeNieUnterEinemPixel() {
        // Bestehende Themes sehen gleich aus; ohne Rahmen bleibt die Linie sichtbar.
        #expect(Theme(name: "T", werte: ["border-width": "2px"]).wert("line-width") == "2px")
        #expect(Theme(name: "T", werte: ["border-width": "0px"]).wert("line-width") == "1px")
        #expect(Theme(name: "T", werte: ["border-width": "0px", "line-width": "4px"]).wert("line-width") == "4px")
        #expect(Theme.standard.wert("line-width") == Theme.standard.wert("border-width"))
    }

    @Test func hierarchieZeichnetMitDerLinienstaerke() {
        let stil = FolienGeruest.folienStil
        // Der Rückweg des Zyklus hat die Strichstärke der Pfeile (--strich), nicht die Linienstärke des Themes: Er gehört zu den Pfeilen.
        let linien = stil.split(separator: "\n").filter { $0.contains("solid var(--color-border)") && !$0.contains("--strich") }
        #expect(linien.count >= 4)
        for linie in linien { #expect(linie.contains("var(--line-width) solid"), "\(linie)") }
        #expect(stil.contains("border: var(--border-width) solid var(--color-box-border)"))
    }
}
