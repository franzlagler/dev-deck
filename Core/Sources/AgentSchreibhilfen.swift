/// Eine Anleitung, wie der Agent Slides richtig schreibt. Anders als eine Prüfregel hat sie keine Nummer, löst nie
/// einen Befund aus und erscheint nicht auf der Regelseite der Nutzer (ADR 0033).
public struct AgentSchreibhilfe: Equatable, Sendable {
    public let titel: String
    public let text: String
}

/// Schreibhilfen nur für den Agent; er liest sie mit dem Werkzeug `regeln_lesen`. Sie sind deutsch wie der Agent-Prompt.
public enum AgentSchreibhilfen {
    public static let alle: [AgentSchreibhilfe] = [
        AgentSchreibhilfe(titel: "Code als Text",
                          text: "Code steht immer als Text in <pre><code class=\"language-swift\">…</code></pre>, nie als Bild. Im Code stehen <, > und & als &lt;, &gt; und &amp;. Färbe ihn nie selbst ein – die App nutzt die Syntax-Tokens des Themes. Für schrittweise Hervorhebung beim Vortrag setze data-schritte am <code>, z. B. data-schritte=\"2 | 3-5 | 7, 9\"."),
        AgentSchreibhilfe(titel: "Farben über das Theme",
                          text: "Gestalte über Klassen wie muted, box oder hinweis, möglichst nicht über feste Farben (#…, rgb(), Farbnamen), Transparenz oder color-mix – auch nicht in Inline-SVG; sie ergeben einen Hinweis, und der Nutzer muss den Kontrast selbst prüfen, also nenne ihm die Stelle (dort fill=\"var(--color-…)\" oder currentColor). Überschriften, Links, Code-Blöcke und Tabellen sind schon gestaltet."),
        AgentSchreibhilfe(titel: "Bausteine statt Bilder",
                          text: "Für Abläufe, Gruppen und Strukturen nimm <ol class=\"flow-horizontal\">, <ul class=\"group-horizontal\">, <ul class=\"hierarchy\"> mit verschachtelten Listen, <ol class=\"cycle\"> für einen Kreislauf, <ol class=\"pyramid\"> für aufeinander aufbauende Ebenen (erster Eintrag ist die Spitze), <table class=\"matrix\"> für eine 2×2-Matrix oder <table class=\"comparison\"> für einen Vergleich (Tabellen mit Kopfzellen und <caption>) oder <div class=\"box\">. Zahlen als Diagramm schreibst du als Tabelle mit class chart-bar, chart-bar-horizontal, chart-bar-stacked oder chart-donut (mit <caption> und <th scope>); die App zeichnet das Bild. ol, wenn die Reihenfolge zählt, sonst ul. Pfeile schreibst du nie als Text – die zeichnet die App."),
        AgentSchreibhilfe(titel: "Abstände, Rundung, Spalten",
                          text: "Abstände über var(--space-block) und var(--space-gap), Rundung über var(--radius) für große Flächen und var(--radius-small) für kleine Elemente. Mehrspaltiges mit den Klassen spalten und kacheln."),
        AgentSchreibhilfe(titel: "Eigenschaften der Folie bleiben außerhalb des HTML",
                          text: "Hintergrund setzt du mit hintergrund_setzen, die Folienart mit folienart_setzen und Speaker Notes mit notizen_schreiben. Schreibe nie ein <img class=\"background\">, eine Hülle der Folienart oder Sprechtext ins HTML."),
        AgentSchreibhilfe(titel: "Medien und Diagramme",
                          text: "Verwende nur Medien, die medien_auflisten nennt, mit src=\"medien/<name>\". Ein Diagramm hat immer eine Textalternative."),
        AgentSchreibhilfe(titel: "Mit dem Nutzer gleichzeitig arbeiten",
                          text: "Lies eine Slide mit slide_lesen, bevor du sie änderst, und ändere bevorzugt mit slide_ersetzen. Bei einem Schreibkonflikt hat der Nutzer die Slide geändert: Lies sie neu, übernimm seine Änderung und versuche es erneut."),
    ]
}
