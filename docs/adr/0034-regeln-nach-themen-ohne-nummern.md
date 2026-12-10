---
status: accepted
---

# Regeln nach Themen, ohne Nummern, mit Prüfart

Ersetzt in ADR 0033 die lückenlose Nummerierung. Ergänzt ADR 0031 und 0032.

**Keine Nummern.** Eine Regel heißt „Textalternativen“, nicht „Regel 3“. Die Regelseite gruppiert nach Themen (Struktur, Bilder und Medien, Farbe und Kontrast, Sprache und Links, Bewegung, Aufbau der App) und baut wie die Klassen-Referenz auf: links nur die Gruppen mit Symbol und Anzahl, rechts die Regeln der gewählten Gruppe als Karten, oben ein Filter nach Prüfart. Der Sprung aus einem Befund öffnet die Gruppe und klappt die Regel auf. Nummern verschoben sich bei jeder neuen Regel und luden zur Frage ein, was fehlt (die früheren Lücken 8, 11, 14). Jede Regel hat stattdessen eine **stabile Kennung** (`RegelID`, z. B. `textalternative`), die in Code, Tests und im JSON für den Agent steht (`regel`, `kennung`). ADRs vor 0034 und `docs/plan-v1.md` nennen die alten Nummern als Geschichte.

**Prüfart.** Jede Regel sagt, wie weit die App sie selbst prüft:
- **Automatisch geprüft:** Die App prüft vollständig und erzeugt Befunde.
- **Teilweise geprüft:** Die App prüft einen Teil (z. B. `<br><br>` als Absatz, aber nicht jedes lose `<div>`); der Rest liegt beim Nutzer. Der Regeltext sagt offen, was die App erkennt und was nicht.
- **Selbst prüfen:** Es gibt keinen Befund, die Regel steht als Anleitung da (z. B. „Farbe nicht als einziges Mittel“, WCAG 1.4.1). Sie gilt für Nutzer und Agent.

Die Prüfart ist nicht die Stufe eines Befunds (ADR 0031): „Zu prüfen“ ist ein Befund, bei dem die App nicht sicher urteilt; eine Regel zum Selbstprüfen hat gar keinen.

**Neue Prüfregeln:** Absätze und Listen (nur eindeutige Fehlmuster: `<br><br>` als Absatz, eigene Listenzeichen), Bausteine passend verwenden (unter „Aufbau der App“), Leere Elemente, Lesereihenfolge, Gute Alternativtexte; dazu `<blink>` in Bewegung. Wo die App nur einen Teil erkennt, sind die Befunde „Zu prüfen“. Bewusst keine Regeln für gleiche Folientitel oder gleiche Linktexte und keine Prüfung auf losen Text in `<div>`: In Vorträgen sind wiederholte Titel („Agenda“, „Demo“) und `<div>` für Spalten und Größen normal, die Hinweise wären fast immer Fehlalarme. **Regeln zum Selbstprüfen:** Beschreibende Titel, Hinweise ohne Farbe und Position, Langbeschreibung bei Diagrammen, Text als Text, Farbe nicht als einziges Mittel, Nichts blitzt.

Der Agent liest alles mit `regeln_lesen`; die Schreibhilfen aus ADR 0033 bleiben nur für ihn.
