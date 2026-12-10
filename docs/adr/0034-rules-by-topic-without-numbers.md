---
status: accepted
---

# Rules by topic, without numbers, with type of check

Replaces the gapless numbering in ADR 0033. Supplements ADR 0031 and 0032.

**No numbers.** A rule is called "Text alternatives", not "rule 3". The rules page groups by topic (Structure, Images and media, Color and contrast, Language and links, Motion, App structure) and is built like the class reference: on the left only the groups with symbol and count, on the right the rules of the selected group as cards, at the top a filter by check type. The jump from a `Finding` opens the group and expands the rule. Numbers shifted with every new rule and invited the question of what is missing (the earlier gaps 8, 11, 14). Instead, each rule has a **stable identifier** (`RuleID`, e.g. `textAlternative`), which appears in code, tests and in the JSON for the agent (`rule`, `identifier`). ADRs before 0034 and `docs/plan-v1.md` give the old numbers as history.

**Type of check.** Each rule says how far the app checks it itself:
- **Automatically checked**: The app checks completely and produces findings.
- **Partially checked**: The app checks a part (e.g. `<br><br>` as a paragraph, but not every stray `<div>`); the rest is up to the user. The rule text says openly what the app detects and what not.
- **Check yourself**: There is no finding; the rule stands as guidance (e.g. "Color and position not as the only means", WCAG 1.4.1). It applies to users and the agent.

The type of check is not the level of a finding (ADR 0031): "to check" is a finding where the app does not judge reliably; a rule to check yourself has none at all.

**New check rules:** "Paragraphs and lists" (only clear error patterns: `<br><br>` as a paragraph, custom list characters), "Use building blocks fittingly" (under "App structure"), "Empty elements", "Reading order", "Good alternative texts"; also `<blink>` under Motion. Where the app detects only a part, the findings are "to check". Deliberately no rules for identical slide title or identical link texts and no check for stray text in `<div>`: in talks, repeated titles ("Agenda", "Demo") and `<div>` for columns and sizes are normal, and the notes would almost always be false alarms. **Rules to check yourself:** "Descriptive titles", "Color and position not as the only means", "Complex images" (long description), "Text as text, not as an image", "Nothing flashes".

The agent reads everything with `rules_read`; the writing aids from ADR 0033 remain only for it.
