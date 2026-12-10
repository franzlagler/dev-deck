---
status: accepted (sichtbare Bezeichnung und Regel 14 ersetzt durch ADR 0026)
---

# Callout als eine Klasse je Variante

Ersetzt in ADR 0016 die Kombination `callout` + Variante (`info`, `success`, `warning`, `error`).

**Was:** Ein getönter Hinweis ist eine einzige Klasse: `callout-info`, `callout-success`, `callout-warning`, `callout-error`. Er beginnt weiterhin mit einer sichtbaren Bezeichnung (Regel 14), z. B. `<div class="callout-warning"><p><strong>Warnung:</strong> …</p></div>`.

**Warum:** Zwei Klassen, die nur zusammen wirken, ließen sich halb schreiben – `callout` ohne Variante oder eine Variante ohne `callout`. Eine Klasse je Variante ist kürzer, eindeutig und in Vorschlägen und Referenz leichter zu finden. Verworfen: `notification-…` (klingt nach einer Meldung, die erscheint und verschwindet, und ist lang), `alert-…` (`role="alert"` ist in ARIA eine Live-Meldung), `note-…` (verwechselbar mit den Speaker Notes).

## Consequences

Beim Öffnen eines Decks wird `callout` samt Variante zur einen Klasse. Das frühere neutrale `callout` ohne Variante bleibt dargestellt, wird aber nicht angeboten. Stylesheet, Regel 14, Einfügen-Dialog, Klassen-Vorschläge, Referenz und Agent-Vorgaben kennen nur noch die neuen Klassen.
