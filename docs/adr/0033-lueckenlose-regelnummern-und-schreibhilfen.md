---
status: accepted (Nummerierung ersetzt durch ADR 0034; die Trennung in Prüfregeln und Schreibhilfen gilt weiter)
---

# Lückenlose Regelnummern, Schreibhilfen nur für den Agent

Ergänzt ADR 0032. Ändert die Nummern der Regeln, auf die frühere ADRs verweisen.

**Nummern ohne Lücke.** Die Regeln des Regelwerks sind von 1 bis 13 durchnummeriert. Die alten Lücken (8, 11, 14: verworfene oder ersetzte Regeln) fielen auf der Regelseite und in Befunden auf und luden zur Frage ein, was fehlt. Wer eine Regel verwirft, nummeriert neu, statt die Lücke zu lassen.

| bisher | jetzt | Regel |
|---|---|---|
| 1–7 | 1–7 | unverändert |
| 9 | 8 | Bewegung |
| 10 | 9 | Farben aus dem Theme |
| 12 | 10 | Hintergrund |
| 13 | 11 | Videos |
| 15 | 12 | Folienart |
| 16 | 13 | Text auf Bild |

Die ADRs 0012 bis 0031 und `docs/plan-v1.md` behalten ihre Nummern als Geschichte; gilt eine dort genannte Nummer größer 8, steht hier die neue. Code, Tests, `CONTEXT.md` und `CLAUDE.md` verwenden die neuen Nummern. Das Feld `regel` in den Befunden des Agents trägt jetzt die neue Nummer.

**Zwei Arten von Regeln.**
- **Prüfregeln** sind nummeriert, erzeugen Befunde und stehen auf der Regelseite der Nutzer. Das sind alle 13, denn jede kann einen Befund auslösen, den ein Nutzer sieht; ein Befund verweist immer auf eine Regel, die er nachlesen kann.
- **Schreibhilfen** sind Anleitungen, wie der Agent Slides richtig schreibt (Code als Text, Farben über das Theme, Bausteine, Eigenschaften der Folie). Sie sind nicht nummeriert, erzeugen nie einen Befund und stehen nicht auf der Regelseite. Der Agent liest sie mit dem Werkzeug `regeln_lesen`, zusammen mit allen Prüfregeln, ihrer Behebung und den WCAG-Kriterien.

Nutzer sehen so nur, was sie betrifft. Der Agent sieht mehr, ohne dass das System Regeln erfindet, die niemand prüft.
