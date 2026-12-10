---
status: accepted
---

# Signal als festes Theme

Ergänzt ADR 0025 und 0060.

**Entscheidung:** Aus dem eigenen Theme „Signal“ wird ein mitgeliefertes Theme (Kennung `signal`, Version 1, nach Weich): bläulich-weißer Grund, tiefes Schwarz, Blau als Akzent, 10 px dicke Rahmen und Linien, alle Tabellenlinien dick, Inter Tight für Überschriften, Inter für Text, JetBrains Mono für Code, Titelfolie und Section oben links, beide auf demselben Wellenbild (`signal-titel.jpg`, 2560 × 1440, unverändert, helle Schrift; Text darauf bleibt wie bei Terminal und Studio ein Hinweis nach ADR 0029). Dafür liefert die App auch Inter Tight mit (ADR 0078). Die Werte stammen aus dem eigenen Theme; Optionen, die es im Schema nicht gibt (`box-border`, `box-fill`, `box-radius`) und der veraltete Wert `shadow` entfallen.

Außerdem sind die Feinabstimmungen aus dem Entwicklermodus (ADR 0060) übernommen: Hell und Dunkel mit Agenda-Zahlen in `md` (Dunkel mit Punkten im Diagramm-Raster), Use Case mit Diagrammrahmen `#4a4a55`, enger Überschrift (`-0.04em`), allen Tabellenlinien dick und Agenda-Zahlen in `lg`, Studio mit eigenem Agenda-Format, Weich ohne Rahmen um Code-Blöcke.

**Folgen:** Das eigene Theme mit gleichem Namen bleibt in der Bibliothek, bis es jemand löscht. Die Herkunft des Wellenbildes ist nicht belegt (es stammt aus dem eigenen Theme und ähnelt einem Apple-Hintergrund); vor einer Veröffentlichung klären oder ersetzen. „Senkrechte Linien“ für Dunkel entfallen mit ADR 0077.
