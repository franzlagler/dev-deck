---
status: accepted (visible label and rule 14 replaced by ADR 0026)
---

# Callout as one class per variant

Replaces the combination `callout` + variant (`info`, `success`, `warning`, `error`) in ADR 0016.

**What:** A tinted `Hinweis` (callout) is a single class: `callout-info`, `callout-success`, `callout-warning`, `callout-error`. It still begins with a visible label (rule 14), e.g. `<div class="callout-warning"><p><strong>Warnung:</strong> …</p></div>`.

**Why:** Two classes that only work together could be written halfway – `callout` without a variant, or a variant without `callout`. One class per variant is shorter, unambiguous and easier to find in suggestions and the reference. Rejected: `notification-…` (sounds like a message that appears and disappears, and is long), `alert-…` (`role="alert"` is a live announcement in ARIA), `note-…` (easily confused with the speaker notes).

## Consequences

When a deck is opened, `callout` plus variant becomes the one class. The former neutral `callout` without a variant is still rendered but is no longer offered. Stylesheet, rule 14, Insert dialog, class suggestions, reference and agent guidelines know only the new classes.
