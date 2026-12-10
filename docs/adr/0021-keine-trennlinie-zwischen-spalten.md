---
status: accepted
---

# Keine Trennlinie zwischen Spalten

Ersetzt in ADR 0016 die Gestaltungsoption „Trennlinie“ für `columns`; der Abstand zwischen den Spalten bleibt wählbar.

**Warum:** Die Linie hing als Pseudoelement an jedem Kind von `columns`. Sobald Spalten umbrechen oder Kästen und Callouts enthalten, stand sie an falschen Stellen, und echte Anwendungsfälle gab es kaum. Spalten grenzen sich über den Abstand ab, bei Bedarf über `box`.

## Consequences

Themes mit `split-divider` verlieren die Einstellung beim Laden; das mitgelieferte Theme „Editor“ hat keine Trennlinie mehr.
