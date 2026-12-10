import Foundation

/// Mitgelieferte Schriften (ADR 0078): Inter und Inter Tight (Signal) für Überschriften und Text, JetBrains Mono für Code.
/// Beide stehen unter der SIL Open Font License; die Lizenztexte liegen neben den Dateien und im Export.
/// Jede Installation zeigt so dasselbe Bild, auch Export und PDF.
public enum Schriften {
    static let verzeichnis = Deck.schriftenOrdner

    /// Dateien unter ihrem Verweis (`schriften/<Name>`), für Vorschau, Präsentation, PDF und Export.
    public static let alle: [String: Data] = {
        var daten: [String: Data] = [:]
        for datei in ["Inter.ttf", "InterTight.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Bold.ttf", "JetBrainsMono-Italic.ttf",
                      "OFL-Inter.txt", "OFL-InterTight.txt", "OFL-JetBrainsMono.txt"] {
            let teile = datei.split(separator: ".").map(String.init)
            guard let url = Bundle.module.url(forResource: teile[0], withExtension: teile[1], subdirectory: verzeichnis),
                  let inhalt = try? Data(contentsOf: url) else { continue }
            daten["\(verzeichnis)/\(datei)"] = inhalt
        }
        return daten
    }()

    /// `@font-face`-Regeln; die Adressen sind relativ zur Seite (Export) bzw. zum Medien-Schema der Vorschau.
    static let fontFace = [
        #"@font-face { font-family: "Inter"; src: url("schriften/Inter.ttf") format("truetype"); font-weight: 100 900; font-style: normal; }"#,
        #"@font-face { font-family: "Inter Tight"; src: url("schriften/InterTight.ttf") format("truetype"); font-weight: 100 900; font-style: normal; }"#,
        #"@font-face { font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Regular.ttf") format("truetype"); font-weight: 400; font-style: normal; }"#,
        #"@font-face { font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Bold.ttf") format("truetype"); font-weight: 700; font-style: normal; }"#,
        #"@font-face { font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Italic.ttf") format("truetype"); font-weight: 400; font-style: italic; }"#,
    ].joined(separator: "\n          ")
}
