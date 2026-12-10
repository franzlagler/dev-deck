# 0048 – Beschriftung von Tabellen und Diagrammen

**Entscheidung:** Die `<caption>` jeder Tabelle – normale Tabelle, Matrix, Vergleich und die Tabelle hinter einem Diagramm – verhält sich gleich:

| Wunsch | Schreibweise |
|---|---|
| links (Standard) | nichts, oder `class="push-left"` |
| mittig | `class="push-center"` an der `<caption>` |
| rechts | `class="push-right"` an der `<caption>` |
| unter der Tabelle | `class="push-bottom"` an der `<caption>`, oder die `<caption>` steht als letztes Element der Tabelle |

**Technik:** Bei Tabellen setzt das Gerüst `caption-side: bottom` (für das letzte Kind und für `push-bottom`) und den Textfluss der Beschriftung. Beim Diagramm zeichnet die App den Titel selbst im SVG und ahmt dasselbe nach: links, mittig oder rechts, oben oder in einem eigenen Streifen unter der Zeichenfläche. Den Titel des Donuts setzt sie wie bei den Balken links; mittig nur mit `push-center`.

**Hinweis:** HTML verlangt die `<caption>` als erstes Kind der Tabelle. Browser behalten sie aber dort, wo sie steht, auch ganz am Ende; darauf stützt sich „als Letztes steht sie unten“.

**Dazu:** `push-left` und `push-center` gibt es auch für Blöcke (so breit wie ihr Inhalt, am linken Rand bzw. mittig), ergänzend zu `push-right`.
