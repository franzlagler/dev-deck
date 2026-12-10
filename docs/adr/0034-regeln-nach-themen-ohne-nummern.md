---
status: accepted
---

# Rules by topic, without numbers, with type of check

Replaces the gapless numbering in ADR 0033. Supplements ADR 0031 and 0032.

**No numbers.** A rule is called "Textalternativen" (text alternatives), not "rule 3". The rules page groups by topic (Struktur, Bilder und Medien, Farbe und Kontrast, Sprache und Links, Bewegung, Aufbau der App – structure, images and media, color and contrast, language and links, motion, structure of the app) and is built like the class reference: on the left only the groups with symbol and count, on the right the rules of the selected group as cards, at the top a filter by `Prüfart` (type of check). The jump from a `Befund` opens the group and expands the rule. Numbers shifted with every new rule and invited the question of what is missing (the earlier gaps 8, 11, 14). Instead, each rule has a **stable identifier** (`RegelID`, e.g. `textalternative`), which appears in code, tests and in the JSON for the agent (`regel`, `kennung`). ADRs before 0034 and `docs/plan-v1.md` give the old numbers as history.

**Type of check.** Each rule says how far the app checks it itself:
- **Automatisch geprüft** (automatically checked): The app checks completely and produces findings.
- **Teilweise geprüft** (partially checked): The app checks a part (e.g. `<br><br>` as a paragraph, but not every stray `<div>`); the rest is up to the user. The rule text says openly what the app detects and what not.
- **Selbst prüfen** (check yourself): There is no finding; the rule stands as guidance (e.g. "Farbe nicht als einziges Mittel", color not as the only means, WCAG 1.4.1). It applies to users and the agent.

The type of check is not the level of a finding (ADR 0031): "Zu prüfen" is a finding where the app does not judge reliably; a rule to check yourself has none at all.

**New check rules:** Absätze und Listen (paragraphs and lists; only clear error patterns: `<br><br>` as a paragraph, custom list characters), Bausteine passend verwenden (use building blocks appropriately; under "Aufbau der App"), Leere Elemente (empty elements), Lesereihenfolge (reading order), Gute Alternativtexte (good alternative texts); also `<blink>` under Bewegung. Where the app detects only a part, the findings are "Zu prüfen". Deliberately no rules for identical `Folientitel` or identical link texts and no check for stray text in `<div>`: in talks, repeated titles ("Agenda", "Demo") and `<div>` for columns and sizes are normal, and the notes would almost always be false alarms. **Rules to check yourself:** Beschreibende Titel (descriptive titles), Hinweise ohne Farbe und Position (notes without color and position), Langbeschreibung bei Diagrammen (long description for charts), Text als Text (text as text), Farbe nicht als einziges Mittel (color not as the only means), Nichts blitzt (nothing flashes).

The agent reads everything with `regeln_lesen`; the `Schreibhilfen` from ADR 0033 remain only for it.
