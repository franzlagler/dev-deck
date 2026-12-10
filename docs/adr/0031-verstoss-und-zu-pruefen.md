---
status: accepted
---

# Findings: Verstoß and "Zu prüfen"

Supplements ADR 0029 and ADR 0030. Restricts the rule that every `Befund` (finding) is a hard block for the agent and warns before presenting and export.

A `Befund` has a **level**:

- **Verstoß** (violation; red, `xmark.octagon.fill`): The app has proven that the rule is not met – for example no alt text, a fixed color in the HTML or a skipped heading level. For the agent it remains a hard block, and the warning appears before presenting and export, as before.
- **Zu prüfen** (to be checked; orange, `exclamationmark.triangle.fill`, the warning symbol): The rule still applies, but the app cannot reliably judge compliance – today only rule 16, text on an unchanged background image (ADR 0030). The user checks for themselves. This does not block the agent, because it cannot fix it without guessing, and triggers no warning before presenting or export: an interruption at every image would train people to click warnings away – including the ones that are correct.

The level is never just a color (WCAG 1.4.1): it has a name and a symbol, and VoiceOver announces it. "Zu prüfen" stays visible – in the slide's list of findings, as its own number on the slide in the sidebar and in the background inspector – just without a dialog.

For the agent, every `Befund` delivers its `stufe` (`verstoss` or `zu_pruefen`); `slide_lesen` and `deck_ueberblick` count both separately. Its instruction tells it that "zu_pruefen" does not block but that it points the user to it at the end.

Which rule belongs to which level is set by the rule itself (`Befund.stufe`). A rule belongs to "Zu prüfen" only if its compliance fundamentally cannot be proven with the app's data; whoever merely wants to weaken it for convenience does not build an exception.

## Consequences

CLAUDE.md and the glossary (`Befund`) name the levels. The term "Fehler" (error) remains reserved for `Verweisfehler` (broken reference) and `Schrittfehler` (step error) (see glossary, _Avoid_ under `Befund`).
