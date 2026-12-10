import Foundation

/// Bundled fonts (ADR 0078): Inter and Inter Tight (Signal) for headings and text, JetBrains Mono for code.
/// Both are under the SIL Open Font License; the license texts sit next to the files and in the export.
/// Every installation thus shows the same picture, including export and PDF.
public enum Fonts {
    static let directory = Deck.fontsFolder

    /// Files under their reference (`schriften/<Name>`), for preview, presentation, PDF and export.
    public static let all: [String: Data] = {
        var data: [String: Data] = [:]
        for file in ["Inter.ttf", "InterTight.ttf", "JetBrainsMono-Regular.ttf", "JetBrainsMono-Bold.ttf", "JetBrainsMono-Italic.ttf",
                      "OFL-Inter.txt", "OFL-InterTight.txt", "OFL-JetBrainsMono.txt"] {
            let parts = file.split(separator: ".").map(String.init)
            guard let url = Bundle.module.url(forResource: parts[0], withExtension: parts[1], subdirectory: directory),
                  let content = try? Data(contentsOf: url) else { continue }
            data["\(directory)/\(file)"] = content
        }
        return data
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
