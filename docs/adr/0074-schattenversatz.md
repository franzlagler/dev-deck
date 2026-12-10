---
status: accepted (ersetzt ADR 0046)
---

# Schattenversatz für Kästen

Ersetzt ADR 0046 „Kein Schatten“, das den Schatten aus dem Theme entfernt hat.

**Entscheidung:** Das Theme bekommt einen Token `shadow-offset` (Versatz in px, 0 bis 16, Standard 0 = kein Schatten) in der Gruppe „Kästen“, im Editor „Schattenversatz“. Es ist kein weicher Schatten wie in 0046 (Stufen Aus, Sm, Md, Lg), sondern ein **harter**: derselbe Umriss, nach rechts unten verschoben, ohne Unschärfe, in der Rahmenfarbe (`--color-box-border`). Eine eigene Schattenfarbe gibt es nicht.

**Wo er wirkt:** Kästen von Abläufen und Gruppen, Knoten der Hierarchie, `box`, Zyklus, Pyramide und Matrix (Kopf- und Datenzellen, nicht leere Zellen) in der Rahmenfarbe der Kästen. Code-Blöcke werfen ihn in der Farbe ihres Rahmens (`--color-code-border`). Callouts im Stil „Rahmen“ werfen ihn in der Farbe ihrer Variante (Info, Erfolg, Warnung, Fehler); beim Streifen und bei „Ohne“ bleibt es bei `box-shadow: none` bzw. dem Streifen als innerem Schatten. **Nicht:** Tabellen und Diagramme.

**Warum:** Ein Theme mit dicken Rahmen und einem harten Versatz (Use-Case-Theme) braucht ihn; der Versatz ist ohne Zusatz nicht zu ersetzen. Die Sonderfälle, wegen denen 0046 den Schatten gestrichen hat, bleiben klein, weil er nur an wenigen Stellen wirkt.

**Sonderfälle, die damit gelöst sind:**

- **Pfeile in der Lücke:** Der Pfeil eines Ablaufs oder Zyklus beginnt hinter dem Schatten und wird um den Versatz kürzer (`left`/`top` plus, `width`/`height` minus `shadow-offset`). Ein Test prüft, dass bei allen mitgelieferten Themes der doppelte Versatz in die Lücke (`space-gap`) passt.
- **Callouts mit Rahmen:** Sie bekommen den Schatten statt `box-shadow: none`.
- **Diagramme:** Sie werfen keinen; die Achsen werden nicht abgeschnitten.

**Folgen:** Themes ohne den Wert bleiben unverändert (0 px, ein Schatten ohne Versatz ist unsichtbar). Der Token hat keine Migration.
