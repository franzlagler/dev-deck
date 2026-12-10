---
status: accepted
---

# Callout label on the symbol instead of in the text

Replaces the visible label at the start of a callout in ADR 0023, and rule 14.

**What:** A callout contains only its text, e.g. `<div class="callout-error"><p>Typ ist nicht Sendable</p></div>`. When displaying, the app puts the variant's symbol in front as its own element: `<span class="callout-symbol" role="img" aria-label="Fehler"></span>`, with the label in the deck's language. Screen readers read "Error, image" or "Error" before the text; sighted people recognize the variant by shape (circle with i, circle with checkmark, triangle, octagon) and color – so the meaning does not hang on color alone (WCAG 1.4.1).

**Why:** The visible label repeated what symbol and color already show, and cost space on every slide. Because the app sets the label itself, it cannot be missing – rule 14, which reported a missing label, is dropped. Rejected: alternative text via CSS (`content: "" / "Fehler"`) – in the stylesheet it would exist in one language only, and browser support is inconsistent.

## Consequences

- In Windows contrast mode the symbol stays visible (in the system color of the text); otherwise the variant would be lost there.
- The `Textfassung` (text version) has no symbol and writes the label as text before the callout.
- When a deck is opened, an existing label at the start (`<strong>Warning:</strong>`, in German or English) is removed so it is not read out twice.
- Insert dialog, examples, sample slides and agent guidelines no longer write a label.
