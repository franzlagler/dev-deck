import Foundation

/// Themes, die fest zur App gehören – nicht änderbar, aber duplizierbar (ADR 0025).
/// Ein fertiges Theme wird hier eingetragen; seine Kennung bleibt dauerhaft gleich, und wer es ändert,
/// erhöht `version`, damit Decks das Update angeboten bekommen. Jedes muss ohne Kontrast-Befund durchkommen
/// (Test „Mitgelieferte Themes“).
extension ThemeBibliothek {
    /// Feste Themes neben „Hell“, das die Kennung des früheren „Standard“ trägt.
    public static let mitgeliefert: [Theme] = [dunkel, usecase, terminal, studio, weich, signal]

    /// Hell, dann die mitgelieferten, genau wie im Quelltext.
    public static var festeOriginale: [Theme] { [hell] + mitgeliefert }

    /// Alle festen Themes: Hell, dann die mitgelieferten, mit den Änderungen des Entwicklermodus (ADR 0060).
    public static var fest: [Theme] {
        let aenderungen = ThemeUeberschreibungen.aktuell
        return festeOriginale.map { aenderungen.angewandt(auf: $0) }
    }

    /// Die festen Themes lassen sich weder ändern noch löschen.
    public static func istFest(_ kennung: String) -> Bool {
        kennung == standardKennung || mitgeliefert.contains { $0.kennung == kennung }
    }
}

extension Theme {
    /// Name in der Oberfläche: Feste Themes werden übersetzt („Hell“ → „Light“), eigene heißen, wie man sie nennt.
    public var anzeigename: String {
        ThemeBibliothek.istFest(kennung) ? Lokalisierung.anzeige(name) : name
    }
}

extension ThemeBibliothek {
    /// Gemeinsamer Aufbau von Hell und Dunkel im Stil eines Code-Editors: Inter und JetBrains Mono, Titel unten links,
    /// Section und Statement in 2xl, Statement mittig, Agenda mit Zahlen 1. 2. in Akzentfarbe, Kästen, Callouts und Code-Blöcke ohne Rahmen (die Fläche grenzt ab), Callouts mit Streifen, Linien 2 px.
    private static let editorStil: [String: String] = [
        "font-heading": inter,
        "font-body": inter,
        "font-code": mono,
        "font-weight-heading": "700", "letter-spacing-heading": "-0.01em",
        "line-height-text": "1.45", "line-height-heading": "1.15",
        "size-base": "40px", "size-scale": "1.25", "size-code": "0.8",
        "space-slide": "96px", "space-block": "32px", "space-gap": "48px",
        "radius": "12px", "radius-small": "6px", "border-width": "0px", "line-width": "2px", "code-border-width": "0px",
        "callout-style": CalloutStil.streifen.wert,
        "table-lines-weight": TabellenLinienstaerke.kopf.wert,
    ]

    private static let editorGestaltung: [String: String] = [
        "title-background": "color", "title-align": "start", "title-valign": "bottom", "title-size": "3xl",
        "section-background": "color", "section-align": "start", "section-valign": "bottom", "section-size": "2xl",
        "section-kicker-color": "muted", "section-kicker-font": "text",
        "statement-background": "color", "statement-align": "center", "statement-size": "2xl",
        "content-title-align": "start", "content-title-size": "2xl", "subtitle-color": "muted",
        "nested-lists": "smaller",
        "agenda-direction": "vertical", "agenda-numbers": "decimal", "agenda-number-color": "accent",
        "agenda-number-font": "text", "agenda-number-size": "sm",
        "split-gap": "normal",
    ]

    private static func editorTheme(_ name: String, kennung: String, version: Int, gestaltung: [String: String] = [:], farben: [String: String]) -> Theme {
        var t = Theme(name: name, werte: editorStil.merging(farben) { $1 }, gestaltung: editorGestaltung.merging(gestaltung) { $1 },
                      kennung: kennung, version: version)
        t.hintergruende = [
            "title-background": .farbe("var(--color-background)"),
            "section-background": .farbe("var(--color-background)"),
            "statement-background": .farbe("var(--color-background)"),
        ]
        return t
    }

    /// Hell: Weiß, fast schwarzer Text, Systemblau (eine Spur dunkler für weiße Schrift), Syntaxfarben eines hellen
    /// Editors. Trägt die Kennung des früheren „Standard“.
    public static let hell = editorTheme("Hell", kennung: standardKennung, version: 1, gestaltung: ["chart-grid": "dots", "agenda-number-size": "md"], farben: [
        "shadow-offset": "0px",
        "space-box-x": "32px", "space-box-y": "16px",
        "color-background": "#ffffff", "color-surface": "#f5f5f7", "color-text": "#1d1d1f",
        "color-text-muted": "#6e6e73", "color-heading": "#1d1d1f", "color-link": "#0064d2",
        "color-accent": "#0064d2", "color-on-accent": "#ffffff", "color-border": "#8e8e93",
        "color-box-border": "#c7c7cc",
        "color-code-background": "#f5f5f7", "color-code-text": "#1d1d1f",
        "syntax-keyword": "#9b2393", "syntax-string": "#c41a16", "syntax-number": "#1c00cf",
        "syntax-function": "#326d74", "syntax-comment": "#5d6c79",
        "color-info": "#0064d2", "color-info-surface": "#f2f7ff",
        "color-success": "#248a3d", "color-success-surface": "#f0f9f2",
        "color-warning": "#a85f00", "color-warning-surface": "#fff8eb",
        "color-error": "#d70015", "color-error-surface": "#fff2f2",
        // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
        "color-chart-2": "#a95f1e", "color-chart-3": "#0f5236", "color-chart-4": "#b21f81", "color-chart-5": "#52450f", "color-chart-6": "#16647e",
    ])

    /// Dunkel: Anthrazit, Systemblau als Fläche mit weißer Schrift, hellere Links, Syntaxfarben eines dunklen
    /// Editors (für 4,5 : 1 leicht aufgehellt). Trägt die Kennung des früheren „Editor“.
    public static let dunkel = editorTheme("Dunkel", kennung: "editor", version: 1, gestaltung: [
        "title-size": "2xl", "chart-grid": "dots", "agenda-number-size": "md",
        // Das Akzentblau trägt weiße Schrift (Fläche) und erreicht auf Anthrazit nur 3,5 : 1; Zahlen sind Text und brauchen 4,5 : 1.
        "agenda-number-color": "heading",
    ], farben: [
        "color-background": "#1f1f24", "color-surface": "#2c2c31", "color-text": "#dfdfe0",
        "color-text-muted": "#a8a8ad", "color-heading": "#ffffff", "color-link": "#5aa9ff",
        "color-accent": "#0071e3", "color-on-accent": "#ffffff", "color-border": "#8e8e93",
        "color-box-border": "#5a5a60",
        "color-code-background": "#16161a", "color-code-text": "#dfdfe0",
        "syntax-keyword": "#fc5fa3", "syntax-string": "#fc6a5d", "syntax-number": "#d0bf69",
        "syntax-function": "#67b7a4", "syntax-comment": "#8a99a6",
        "color-info": "#0a84ff", "color-info-surface": "#1a2230",
        "color-success": "#30d158", "color-success-surface": "#1a2a20",
        "color-warning": "#ffd60a", "color-warning-surface": "#2a2618",
        "color-error": "#ff453a", "color-error-surface": "#2e1d1f",
        // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
        "color-chart-2": "#ecbc93", "color-chart-3": "#1ca05e", "color-chart-4": "#f2b5de", "color-chart-5": "#a0861c", "color-chart-6": "#2194ba",
    ])
}

extension ThemeBibliothek {
    /// Mitgelieferte Schriften (ADR 0078, `Schriften`): Inter für Überschriften und Text, JetBrains Mono für Code.
    private static let inter = "\"Inter\", system-ui, -apple-system, sans-serif"
    private static let mono = "\"JetBrains Mono\", ui-monospace, Menlo, monospace"

    /// Use Case: sehr schlicht, ein leicht gelblicher Grund, fette serifenlose Schrift in SF Pro, Tinte für alles. Akzente setzen
    /// dicke Rahmen (6 px) und ein harter Schatten (ADR 0074) statt Farben. Für Fallstudien, Architektur-Reviews und Vorträge,
    /// die Fälle durchgehen.
    public static let usecase: Theme = {
        var t = Theme(name: "Use Case", werte: [
            "font-heading": inter,
            "font-body": inter, "font-code": mono,
            "font-weight-heading": "800", "letter-spacing-heading": "-0.04em",
            "line-height-text": "1.3", "line-height-heading": "1.05",
            "size-base": "48px", "size-scale": "1.333", "size-code": "0.8",
            "space-slide": "120px", "space-block": "36px", "space-gap": "48px",
            "space-box-x": "40px", "space-box-y": "34px",
            "radius": "0px", "radius-small": "0px", "border-width": "6px", "line-width": "6px", "code-border-width": "6px",
            "shadow-offset": "12px",
            "callout-style": CalloutStil.rahmen.wert,
            "table-lines-weight": TabellenLinienstaerke.alle.wert, "color-chart-border": "#4a4a55",
            "color-background": "#fbf4d6", "color-surface": "#fbf4d6", "color-text": "#1b1b17",
            "color-text-muted": "#55534a", "color-heading": "#11110e", "color-link": "#11110e",
            "color-accent": "#11110e", "color-on-accent": "#fbf4d6", "color-border": "#11110e",
            "color-box-border": "#11110e",
            "color-code-background": "#fbf4d6", "color-code-text": "#1b1b17", "color-code-border": "#11110e",
            "syntax-keyword": "#7a2e6b", "syntax-string": "#2f6b3a", "syntax-number": "#7a4f00",
            "syntax-function": "#1f4d6b", "syntax-comment": "#55534a",
            "color-info": "#1f4d6b", "color-info-surface": "#fbf4d6",
            "color-success": "#1f5a2c", "color-success-surface": "#fbf4d6",
            "color-warning": "#7a4f00", "color-warning-surface": "#fbf4d6",
            "color-error": "#8f2217", "color-error-surface": "#fbf4d6",
            // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
            "color-chart-2": "#16537e", "color-chart-3": "#0d4a2b", "color-chart-4": "#9421ba", "color-chart-5": "#52410f", "color-chart-6": "#157565",
        ], gestaltung: [
            "title-background": "color", "title-align": "start", "title-valign": "bottom", "title-size": "3xl",
            "section-background": "color", "section-align": "start", "section-valign": "bottom", "section-size": "3xl",
            "section-kicker-color": "muted", "section-kicker-font": "text",
            "statement-background": "color", "statement-align": "start", "statement-size": "3xl",
            "content-title-align": "start", "content-title-size": "2xl", "subtitle-color": "muted",
            "nested-lists": "smaller", "chart-grid": "solid",
            "agenda-numbers": "leading-zero", "agenda-number-color": "accent", "agenda-number-font": "heading", "agenda-number-size": "lg",
            "split-gap": "wide",
        ], kennung: "usecase", version: 1)
        t.hintergruende = [
            "title-background": .farbe("var(--color-background)"),
            "section-background": .farbe("var(--color-background)"),
            "statement-background": .farbe("var(--color-background)"),
        ]
        return t
    }()

    /// Terminal: neutrales Schwarz, Grün nur als Akzent, Titel in SF Mono, Fließtext in SF Pro für Lesbarkeit.
    /// Agenda mit „❯“ wie eine Eingabeaufforderung. Für Live-Coding und einen spielerischen Ton.
    public static let terminal: Theme = {
        var t = Theme(name: "Terminal", werte: [
            "font-heading": mono, "font-body": inter, "font-code": mono,
            "font-weight-heading": "700", "letter-spacing-heading": "0em",
            "line-height-text": "1.45", "line-height-heading": "1.15",
            "size-base": "40px", "size-scale": "1.25", "size-code": "0.8",
            "space-slide": "96px", "space-block": "32px", "space-gap": "48px",
            "radius": "0px", "radius-small": "0px", "border-width": "0px", "line-width": "2px", "code-border-width": "0px",
            "callout-style": CalloutStil.streifen.wert,
            "table-lines-weight": TabellenLinienstaerke.kopf.wert,
            "color-background": "#0d1110", "color-surface": "#161c19", "color-text": "#d5dfd8",
            "color-text-muted": "#93a39a", "color-heading": "#f2fff6", "color-link": "#5fd38a",
            "color-accent": "#5fd38a", "color-on-accent": "#0d1110", "color-border": "#6f8579",
            "color-box-border": "#2c3a31",
            "color-code-background": "#090c0b", "color-code-text": "#d5dfd8",
            "syntax-keyword": "#ff8fb1", "syntax-string": "#e6c07b", "syntax-number": "#f78c6c",
            "syntax-function": "#82aaff", "syntax-comment": "#7f8c86",
            "color-info": "#82aaff", "color-info-surface": "#141c2b",
            "color-success": "#5fd38a", "color-success-surface": "#13221a",
            "color-warning": "#e6c07b", "color-warning-surface": "#241f12",
            "color-error": "#ff6b6b", "color-error-surface": "#2a1416",
            // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
            "color-chart-2": "#3c7fdd", "color-chart-3": "#d47725", "color-chart-4": "#efa4d6", "color-chart-5": "#987f1b", "color-chart-6": "#d693ec",
        ], gestaltung: [
            "title-background": "color", "title-align": "start", "title-valign": "bottom", "title-size": "3xl",
            "section-background": "color", "section-align": "start", "section-valign": "bottom", "section-size": "3xl",
            "section-kicker-color": "accent", "section-kicker-font": "code",
            "statement-background": "color", "statement-align": "start", "statement-size": "3xl",
            "content-title-align": "start", "content-title-size": "2xl", "subtitle-color": "muted",
            "nested-lists": "smaller",
            "agenda-numbers": "custom", "agenda-marker": "❯", "agenda-number-color": "accent", "agenda-number-font": "code",
            "split-gap": "normal",
        ], kennung: "terminal", version: 1)
        t.hintergruende = [
            "statement-background": .farbe("var(--color-background)"),
        ]
        // Titelfolie und Section zeigen dasselbe Bild, unverändert; die App prüft den Text darauf (ADR 0029, 0053).
        t.gestaltungswerte["title-background"] = "image"; t.gestaltungswerte["section-background"] = "image"
        t.gestaltungswerte["title-image-soften"] = "off"; t.gestaltungswerte["section-image-soften"] = "off"
        let bild = mitgeliefertesBild("terminal-titel")
        t.bilder = ["title-background": bild, "section-background": bild]
        return t
    }()
}

extension ThemeBibliothek {
    /// Ein Hintergrundbild, das zur App gehört (JPEG in `Resources/theme-bilder`).
    static func mitgeliefertesBild(_ name: String) -> Data {
        guard let url = Bundle.module.url(forResource: name, withExtension: "jpg", subdirectory: "theme-bilder"),
              let daten = try? Data(contentsOf: url) else { preconditionFailure("Hintergrundbild \(name) fehlt im Paket") }
        return daten
    }

    /// Studio: helles Warmgrau, viel Weißraum, sehr große, eng gesetzte Titel in SF Pro Display, ein kräftiges Blau
    /// als Akzent; Kästen nur als Fläche, ohne Rahmen. Für Fallstudien, Portfolios und Designsysteme.
    public static let studio: Theme = {
        var t = Theme(name: "Studio", werte: [
            "font-heading": inter,
            "font-body": inter, "font-code": mono,
            "font-weight-heading": "800", "letter-spacing-heading": "-0.03em",
            "line-height-text": "1.45", "line-height-heading": "1",
            "size-base": "40px", "size-scale": "1.333", "size-code": "0.8",
            "space-slide": "128px", "space-block": "36px", "space-gap": "64px",
            "radius": "16px", "radius-small": "8px", "border-width": "0px", "line-width": "2px", "code-border-width": "0px",
            "callout-style": CalloutStil.rahmen.wert,
            "table-lines-weight": TabellenLinienstaerke.kopf.wert,
            "color-background": "#f6f5f2", "color-surface": "#ecebe6", "color-text": "#111111",
            "color-text-muted": "#5c5c5c", "color-heading": "#111111", "color-link": "#2449e0",
            "color-accent": "#2449e0", "color-on-accent": "#ffffff", "color-border": "#8a8a8a",
            "color-box-border": "#d6d4ce",
            "color-code-background": "#ecebe6", "color-code-text": "#111111",
            "syntax-keyword": "#b0127a", "syntax-string": "#17703a", "syntax-number": "#9a5200",
            "syntax-function": "#2449e0", "syntax-comment": "#646464",
            "color-info": "#2449e0", "color-info-surface": "#eef1fd",
            "color-success": "#17703a", "color-success-surface": "#ecf5ef",
            "color-warning": "#9a5200", "color-warning-surface": "#fbf1e3",
            "color-error": "#c0262d", "color-error-surface": "#fbecec",
            // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
            "color-chart-2": "#a05a1c", "color-chart-3": "#0d4a30", "color-chart-4": "#a01c74", "color-chart-5": "#4a3e0d", "color-chart-6": "#155d75",
        ], gestaltung: [
            "title-background": "color", "title-align": "start", "title-valign": "bottom", "title-size": "4xl",
            "section-background": "color", "section-align": "start", "section-valign": "bottom", "section-size": "4xl",
            "section-kicker-color": "text", "section-kicker-font": "text",
            "statement-background": "color", "statement-align": "start", "statement-size": "3xl",
            "content-title-align": "start", "content-title-size": "2xl", "subtitle-color": "muted",
            "nested-lists": "smaller",
            "agenda-numbers": "custom", "agenda-number-color": "accent", "agenda-number-font": "text",
            "split-gap": "wide",
        ], kennung: "studio", version: 1)
        t.hintergruende = [
            "statement-background": .farbe("var(--color-background)"),
        ]
        // Titelfolie und Section zeigen dasselbe Bild, unverändert; die App prüft den Text darauf (ADR 0029, 0053).
        t.gestaltungswerte["title-background"] = "image"; t.gestaltungswerte["section-background"] = "image"
        t.gestaltungswerte["title-image-soften"] = "off"; t.gestaltungswerte["section-image-soften"] = "off"
        let bild = mitgeliefertesBild("studio-titel")
        t.bilder = ["title-background": bild, "section-background": bild]
        return t
    }()

    /// Weich: zartes Lavendel, Titel in SF Pro Rounded, große Radien, Kästen als Pastellflächen ohne Rahmen.
    /// Freundlich und modern, für Produkt- und UX-Präsentationen.
    public static let weich: Theme = {
        var t = Theme(name: "Weich", werte: [
            "font-heading": inter,
            "font-body": inter, "font-code": mono,
            "font-weight-heading": "800", "letter-spacing-heading": "-0.01em",
            "line-height-text": "1.5", "line-height-heading": "1.1",
            "size-base": "40px", "size-scale": "1.25", "size-code": "0.8",
            "space-slide": "112px", "space-block": "32px", "space-gap": "48px",
            "radius": "24px", "radius-small": "12px", "border-width": "0px", "line-width": "2px", "code-border-width": "0px",
            "callout-style": CalloutStil.streifen.wert,
            "table-lines-weight": TabellenLinienstaerke.kopf.wert,
            "color-background": "#fbf7ff", "color-surface": "#efe6ff", "color-text": "#2a2340",
            "color-text-muted": "#5f5675", "color-heading": "#2a2340", "color-link": "#6b3fd4",
            "color-accent": "#6b3fd4", "color-on-accent": "#ffffff", "color-border": "#8c80a6",
            "color-box-border": "#e2d6f7",
            "color-code-background": "#f3edff", "color-code-text": "#2a2340",
            "syntax-keyword": "#9c1f85", "syntax-string": "#1b6f4a", "syntax-number": "#a14a00",
            "syntax-function": "#3d5bd9", "syntax-comment": "#6e6585",
            "color-info": "#3d5bd9", "color-info-surface": "#eef1ff",
            "color-success": "#1b6f4a", "color-success-surface": "#e6f6ee",
            "color-warning": "#a14a00", "color-warning-surface": "#fff1e2",
            "color-error": "#c22f4f", "color-error-surface": "#ffe9ee",
            // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
            "color-chart-2": "#7e4616", "color-chart-3": "#0d4a35", "color-chart-4": "#cc246a", "color-chart-5": "#4a3e0d", "color-chart-6": "#13476c",
        ], gestaltung: [
            "title-background": "gradient", "title-align": "center", "title-valign": "middle", "title-size": "3xl",
            "section-background": "gradient", "section-align": "center", "section-valign": "middle", "section-size": "3xl",
            "section-kicker-color": "text", "section-kicker-font": "text",
            "statement-background": "color", "statement-align": "center", "statement-size": "3xl",
            "content-title-align": "start", "content-title-size": "2xl", "subtitle-color": "muted",
            "nested-lists": "smaller",
            "agenda-numbers": "decimal", "agenda-number-color": "accent", "agenda-number-font": "text",
            "split-gap": "normal",
        ], kennung: "weich", version: 1)
        // Kräftig in den Farben des Themes: Akzent zu Info, diagonal. Die Schrift darauf wählt die App (ADR 0012).
        let kraeftigerVerlauf = Hintergrund.verlauf("var(--color-accent)", "var(--color-info)", richtung: .diagonal)
        t.hintergruende = [
            "title-background": kraeftigerVerlauf,
            "section-background": kraeftigerVerlauf,
            "statement-background": .farbe("var(--color-background)"),
        ]
        return t
    }()

    /// Signal: bläulich-weißer Grund, tiefes Schwarz, kräftiges Blau als Akzent, 10 px dicke Rahmen und Linien, Inter Tight
    /// für Überschriften und JetBrains Mono für Code. Entstanden aus einem eigenen Theme (ADR 0079). Titelfolie und Section
    /// beginnen oben links.
    public static let signal: Theme = {
        var t = Theme(name: "Signal", werte: [
            "font-heading": "\"Inter Tight\", \"Inter\", system-ui, -apple-system, sans-serif",
            "font-body": inter, "font-code": mono,
            "font-weight-heading": "700", "letter-spacing-heading": "0em",
            "line-height-text": "1.4", "line-height-heading": "1.15",
            "size-base": "36px", "size-scale": "1.333", "size-code": "1",
            "space-slide": "112px", "space-block": "32px", "space-gap": "48px",
            "space-box-x": "32px", "space-box-y": "16px",
            "radius": "16px", "radius-small": "8px", "border-width": "10px", "line-width": "10px", "code-border-width": "8px",
            "callout-style": CalloutStil.streifen.wert,
            "table-lines-weight": TabellenLinienstaerke.alle.wert,
            "color-background": "#f6f8fe", "color-surface": "#ffffff", "color-text": "#111111",
            "color-text-muted": "#4b4e5a", "color-heading": "#111111", "color-link": "#2624f9",
            "color-accent": "#2624f9", "color-on-accent": "#ffffff", "color-border": "#111111",
            "color-box-border": "#111111",
            "color-code-border": "#111111",
            "syntax-keyword": "#2624f9", "syntax-string": "#0a6e37", "syntax-number": "#a34700",
            "syntax-function": "#6b21c8", "syntax-comment": "#5b6070",
            // Diagramm-Reihen 2 bis 6 (Reihe 1 ist der Akzent): auseinanderzuhalten auch bei Rot-Grün-Schwäche (ADR 0069).
            "color-chart-2": "#a95f1e", "color-chart-3": "#0f5236", "color-chart-4": "#b21f81", "color-chart-5": "#52450f", "color-chart-6": "#16647e",
        ], gestaltung: [
            "title-background": "color", "title-align": "start", "title-valign": "top", "title-size": "2xl",
            "section-background": "color", "section-align": "start", "section-valign": "top", "section-size": "2xl",
            "section-kicker-color": "text", "section-kicker-font": "code",
            "statement-background": "color", "statement-align": "center", "statement-size": "4xl",
            "content-title-align": "start", "content-title-size": "2xl", "subtitle-color": "muted",
            "nested-lists": "smaller", "chart-grid": "none",
            "agenda-direction": "vertical", "agenda-numbers": "leading-zero", "agenda-number-color": "accent",
            "agenda-number-font": "code", "agenda-number-size": "lg",
            "split-gap": "narrow",
        ], kennung: "signal", version: 1)
        t.hintergruende = [
            "section-background": .farbe("var(--color-background)"),
            "statement-background": .farbe("var(--color-background)"),
        ]
        // Titelfolie und Section zeigen dasselbe Wellenbild, unverändert und mit heller Schrift; die App prüft den Text darauf (ADR 0029, 0053).
        t.gestaltungswerte["title-background"] = "image"; t.gestaltungswerte["section-background"] = "image"
        t.gestaltungswerte["title-image-soften"] = "off"; t.gestaltungswerte["section-image-soften"] = "off"
        t.gestaltungswerte["title-image-color"] = "light"; t.gestaltungswerte["section-image-color"] = "light"
        let bild = mitgeliefertesBild("signal-titel")
        t.bilder = ["title-background": bild, "section-background": bild]
        return t
    }()
}
