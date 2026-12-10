---
status: accepted (numbering replaced by ADR 0034; the separation into check rules and `Schreibhilfen` still applies)
---

# Gapless rule numbers, writing aids only for the agent

Supplements ADR 0032. Changes the numbers of the rules that earlier ADRs refer to.

**Numbers without gaps.** The rules of the `Regelwerk` (rule set) are numbered 1 to 13. The old gaps (8, 11, 14: discarded or replaced rules) stood out on the rules page and in findings and invited the question of what is missing. Whoever discards a rule renumbers instead of leaving the gap.

| before | now | Rule |
|---|---|---|
| 1–7 | 1–7 | unchanged |
| 9 | 8 | Bewegung (motion) |
| 10 | 9 | Farben aus dem Theme (colors from the theme) |
| 12 | 10 | Hintergrund (background) |
| 13 | 11 | Videos |
| 15 | 12 | Folienart (slide type) |
| 16 | 13 | Text auf Bild (text on image) |

ADRs 0012 to 0031 and `docs/plan-v1.md` keep their numbers as history; if a number greater than 8 is cited there, the new one is given here. Code, tests, `CONTEXT.md` and `CLAUDE.md` use the new numbers. The field `regel` in the agent's findings now carries the new number.

**Two kinds of rules.**
- **Check rules** are numbered, produce findings and appear on the users' rules page. These are all 13, because each can trigger a finding that a user sees; a finding always points to a rule that can be looked up.
- **`Schreibhilfen`** (writing aids) are guidance on how the agent writes slides correctly (code as text, colors via the theme, building blocks, properties of the slide). They are not numbered, never produce a finding and do not appear on the rules page. The agent reads them with the tool `regeln_lesen`, together with all check rules, their fixes and the WCAG criteria.

Users thus see only what concerns them. The agent sees more, without the system inventing rules that nobody checks.
