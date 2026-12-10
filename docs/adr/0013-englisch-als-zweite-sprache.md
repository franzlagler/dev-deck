---
status: accepted
---

# Englisch als zweite Sprache: App nach macOS, Deck nach seiner Sprache

Access Deck gibt es auf Deutsch und Englisch. Es gibt drei Arten von Text, die unterschiedlich behandelt werden:

1. **Oberfläche der App** (Menüs, Dialoge, Einstellungen, VoiceOver-Ansagen der App): String Catalog (`App/Localizable.xcstrings`), Ausgangssprache Deutsch, Englisch als Übersetzung. Die Sprache folgt macOS – Systemsprache oder die Sprache pro App aus Systemeinstellungen → Allgemein → Sprache & Region. Eine eigene Umschaltung in der App gibt es nicht.
2. **Meldungen der Fachlogik** (Befunde, Verweisfehler, Schrittfehler): erscheinen in der Oberfläche und folgen deshalb ebenfalls der App-Sprache; eigener String Catalog im Swift Package.
3. **Texte im Deck selbst** (`aria-roledescription`, „Folie 3 von 12“, Steuerung und Ansagen des HTML-Exports, Textfassung, Notizenseiten im PDF, Platzhalter neuer Folien): folgen der **Sprache des Decks**, nicht der App. Ein englisches Deck muss im Screenreader „Slide 3 of 12“ sagen, auch wenn die App auf Deutsch läuft (WCAG 3.1.1/3.1.2). Diese Texte stehen als Tabelle in der Fachlogik (`Decktexte`), nicht im String Catalog, weil der Catalog nur die App-Sprache kennt. Deutsch für `de` und `de-*`, sonst Englisch.

Ein neues Deck bekommt die Sprache der App als Vorgabe (sofern in den Einstellungen keine andere gewählt ist).

Code, Bezeichner, Kommentare, Tests, Commits und das Glossar bleiben deutsch. Die englischen Begriffe der Oberfläche stehen im Glossar unter „Englische Oberfläche“.

Der Agent (Systemprompt, Beschreibungen der MCP-Werkzeuge, Protokollzeilen) bleibt vorerst deutsch: Claude versteht ihn und antwortet in der Sprache des Nutzers.

## Consequences

Neue Texte in der Oberfläche brauchen eine englische Übersetzung im String Catalog; neue Texte im Deck einen Eintrag in `Decktexte` für beide Sprachen. Texte, die als `String` statt als Literal in eine Ansicht gehen, müssen ausdrücklich lokalisiert werden (`String(localized:)`), sonst bleiben sie deutsch.
