---
status: ersetzt durch ADR 0074
---

# 0046 – Kein Schatten

**Entscheidung:** Das Theme kennt keinen Schatten mehr. Der Token `shadow` (Stufen Aus, Sm, Md, Lg), seine Stufenwahl im Theme-Editor und alle `box-shadow` unter Kästen, Gruppen, Matrix-Zellen, Code-Blöcken und Callouts entfallen; die Diagramme werfen ebenfalls keinen. Callouts folgen allein dem Callout-Stil (Streifen oder Rahmen).

**Warum:** Ein harter Schatten verlangt überall Sonderfälle (Pfeile in der Lücke, Callouts mit Rahmen statt Streifen, Diagramme an der Achse abgeschnitten) und trägt nichts zur Lesbarkeit bei.

**Folgen:**

- Ein vorhandener Wert `shadow` in einem Theme wird ignoriert; es gibt keine Migration.
- Der Streifen der Callouts bleibt ein innerer `box-shadow` im CSS: Das ist der Streifen, kein Schatten.
- Frühere Entscheidungen, die den Schatten nennen (ADR 0041, 0043), gelten ohne ihn.
