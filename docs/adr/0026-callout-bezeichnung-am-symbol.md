---
status: accepted
---

# Callout-Bezeichnung am Symbol statt im Text

Ersetzt in ADR 0023 die sichtbare Bezeichnung am Anfang eines Callouts und Regel 14.

**Was:** Ein Callout enthält nur seinen Text, z. B. `<div class="callout-error"><p>Typ ist nicht Sendable</p></div>`. Beim Anzeigen setzt die App das Symbol der Variante als eigenes Element davor: `<span class="callout-symbol" role="img" aria-label="Fehler"></span>`, die Bezeichnung in der Sprache des Decks. Screenreader lesen „Fehler, Bild“ bzw. „Fehler“ vor dem Text; sehende Menschen erkennen die Variante an Form (Kreis mit i, Kreis mit Haken, Dreieck, Achteck) und Farbe – die Bedeutung hängt damit nicht allein an der Farbe (WCAG 1.4.1).

**Warum:** Die sichtbare Bezeichnung wiederholte, was Symbol und Farbe schon zeigen, und kostete auf jeder Folie Platz. Weil die App die Bezeichnung selbst setzt, kann sie nicht fehlen – Regel 14, die eine fehlende Bezeichnung meldete, entfällt. Verworfen: Alternativtext über CSS (`content: "" / "Fehler"`) – im Stylesheet stünde er nur in einer Sprache, und die Unterstützung der Browser ist uneinheitlich.

## Consequences

- Im Kontrastmodus von Windows bleibt das Symbol sichtbar (in der Systemfarbe des Texts), sonst ginge dort die Variante verloren.
- Die Textfassung hat kein Symbol und schreibt die Bezeichnung als Text vor den Callout.
- Beim Öffnen eines Decks entfällt eine bisherige Bezeichnung am Anfang (`<strong>Warnung:</strong>`, auf Deutsch oder Englisch), damit sie nicht doppelt vorgelesen wird.
- Einfügen-Dialog, Beispiele, Musterfolien und Agent-Vorgaben schreiben keine Bezeichnung mehr.
