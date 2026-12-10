import Foundation

/// Bundled fonts (ADR 0078): Inter and Inter Tight (Signal) for headings and text, JetBrains Mono for code.
/// Both are under the SIL Open Font License; the license texts sit next to the files and in the export.
/// Every installation thus shows the same picture, including export and PDF.
public enum Schriften {
    static let verzeichnis = Deck.schriftenOrdner

    /// Files under their reference (`schriften/<Name>`), for preview, presentation, PDF and export.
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

    /// `@font-face` rules; the addresses are relative to the page (export) or to the media scheme of the preview.
    static let fontFace = [
        #"@font-face { font-family: "Inter"; src: url("schriften/Inter.ttf") format("truetype"); font-weight: 100 900; font-style: normal; }"#,
        #"@font-face { font-family: "Inter Tight"; src: url("schriften/InterTight.ttf") format("truetype"); font-weight: 100 900; font-style: normal; }"#,
        #"@font-face { font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Regular.ttf") format("truetype"); font-weight: 400; font-style: normal; }"#,
        #"@font-face { font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Bold.ttf") format("truetype"); font-weight: 700; font-style: normal; }"#,
        #"@font-face { font-family: "JetBrains Mono"; src: url("schriften/JetBrainsMono-Italic.ttf") format("truetype"); font-weight: 400; font-style: italic; }"#,
    ].joined(separator: "\n          ")
}
