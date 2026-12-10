# 0044 – Liniendiagramm vorerst zurückgenommen

**Entscheidung:** Das Liniendiagramm (`chart-line`) aus ADR 0042 entfällt vorerst. Diagramme sind Balken (senkrecht, waagerecht, gestapelt) und Donut. Die Galerie, der Klassenkatalog, die Regel „Diagramme“ und die Hinweise für den Agent kennen `chart-line` nicht mehr.

**Warum:** Die Linie braucht eigene Entscheidungen (Linienform gerade oder weich, Markierungen, Beschriftung der Enden, Farben der Reihen), die mit den Tokens des Themes zusammen geklärt werden sollen. Bis dahin lieber weniger Diagramme, die sauber zum Theme passen.

**Folgen:**

- Eine Tabelle mit `chart-line` wird nicht mehr gezeichnet, sondern bleibt als gewöhnliche Tabelle sichtbar. Es gibt keine Migration, weil das Diagramm noch nie veröffentlicht wurde.
- ADR 0042 gilt sonst unverändert; seine Tabelle der Klassen nennt `chart-line` nur noch als zurückgenommen.
