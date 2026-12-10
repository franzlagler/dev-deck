---
status: accepted
---

# Findings: Violation and "To check"

Supplements ADR 0029 and ADR 0030. Restricts the rule that every Finding is a hard block for the agent and warns before presenting and export.

A `Finding` has a **level**:

- **Violation** (violation; red, `xmark.octagon.fill`): The app has proven that the rule is not met – for example no alt text, a fixed color in the HTML or a skipped heading level. For the agent it remains a hard block, and the warning appears before presenting and export, as before.
- **To check** (to be checked; orange, `exclamationmark.triangle.fill`, the warning symbol): The rule still applies, but the app cannot reliably judge compliance – today only rule 16, text on an unchanged background image (ADR 0030). The user checks for themselves. This does not block the agent, because it cannot fix it without guessing, and triggers no warning before presenting or export: an interruption at every image would train people to click warnings away – including the ones that are correct.

The level is never just a color (WCAG 1.4.1): it has a name and a symbol, and VoiceOver announces it. "to check" stays visible – in the slide's list of findings, as its own number on the slide in the sidebar and in the background inspector – just without a dialog.

For the agent, every `Finding` delivers its `step` (violation or `to_check`); `slide_read` and `deck_overview` count both separately. Its instruction tells it that "to_check" does not block but that it points the user to it at the end.

Which rule belongs to which level is set by the rule itself (`Finding.step`). A rule belongs to "To check" only if its compliance fundamentally cannot be proven with the app's data; whoever merely wants to weaken it for convenience does not build an exception.

## Consequences

CLAUDE.md and the glossary (`Finding`) name the levels. The term "Error" remains reserved for broken reference and step error (see glossary, _Avoid_ under `Finding`).
