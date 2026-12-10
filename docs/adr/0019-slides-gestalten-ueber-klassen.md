---
status: accepted
---

# Slides gestalten über Klassen, Tokens sind intern

Ergänzt ADR 0016 (Klassensystem) und ADR 0018 (Größenstufen).

**Klassen sind die Schnittstelle der Slide.** Wer eine Slide schreibt – von Hand oder als Agent –, gestaltet über Klassen: `size-*` für Größen, `muted` für Nebentext, `box` für Flächen, `callout` mit Variante für Hinweise, `accent` für hervorgehobene Kästen und Schritte, `columns` für Spalten. Inline-SVG färbt sich über `currentColor` und erbt die Farbe von Text oder Klasse.

**Tokens gehören dem Theme.** `--color-*`, `--size-*`, `--space-*` und die übrigen Tokens sind die Bausteine, aus denen Gerüst und Gestaltung das Aussehen machen. Der Theme-Editor zeigt sie mit Titel und Beschreibung statt mit ihrem Namen; die Vorgaben des Agents nennen keine Tokens mehr.

**`var(--…)` in einer Slide wird geduldet, nicht beworben.** Es ist kein Befund: Bestehende Decks bleiben gültig, und ein Developer behält einen Ausweg für Sonderfälle. Regel 10 bleibt unverändert – feste Farben sind weiterhin ein Befund, Farben über Tokens nicht. Verworfen: `var(--…)` als Befund – strenger, aber ohne Gewinn an Barrierefreiheit, und der Ausweg fiele weg.

**Warum:** Ein Token-Name ist ein Implementierungsdetail des Themes. Klassen sind kürzer, prüfbar und bleiben stabil, wenn sich das Token-Schema ändert; eine Slide mit Klassen sieht in jedem Theme richtig aus.

## Consequences

Die Werkzeugbeschreibung `theme_lesen` liefert keine Verwendung je Token mehr, sondern die Größenklassen mit ihren Pixelwerten. Wo Slides bisher Tokens brauchten, ohne dass es eine Klasse gibt (z. B. Akzentfarbe für Text), entsteht bei Bedarf eine Klasse samt Kontrastpaar.
