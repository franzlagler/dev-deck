# 0045 – Eigene Tokens und eine eigene Gruppe für Diagramme

**Entscheidung:** Der Theme-Editor bekommt hinter „Kästen“ die Gruppe **Diagramme** mit eigenen Tokens. Ohne eigenen Wert erben sie, damit bestehende Themes gleich aussehen wie vorher.

| Token | Titel im Editor | Gilt für | Erbt von |
|---|---|---|---|
| `color-chart-grid` | Hilfslinien | Linien hinter den Werten, Linien zwischen den Zeilen normaler Tabellen | `color-box-border` |
| `color-chart-border` | Rahmen und Achse | Rahmen von Balken, Segmenten und Legende, Nulllinie, Außenrahmen und Kopfzeilenlinie normaler Tabellen | `color-box-border` |
| `color-chart-1` … `color-chart-6` | Reihe 1 … 6 | Füllung der Reihen, beim Donut je Teil | Akzent, Text, Info, Erfolg, Warnung, Fehler |

**Kontrast:** Die Reihenfarben stehen nicht fest im Zeichner, sondern kommen aus den Tokens. Setzt ein Theme eine Reihenfarbe selbst, gilt für sie 3 : 1 gegen den Hintergrund (WCAG 1.4.11) und für den Text darauf (Werte in gestapelten Balken, in der Hintergrundfarbe) 4,5 : 1. Geerbte Reihenfarben sind über Akzent, Text, Info … schon abgedeckt. Der Rahmen der Diagramme braucht kein eigenes Paar: Jeder Wert ist direkt beschriftet, die Füllung trägt die Bedeutung.

**Die Form der Hilfslinien** (Keine, Punkte, Striche, Durchgezogen) bleibt eine Gestaltungsoption bei den Vorlagen im Bereich Diagramme (ADR 0043), weil sie eine Auswahl ist und kein Wert.

**Musterfolien** der Gruppe: ein Balkendiagramm mit drei Reihen und ein Donut mit sechs Teilen, damit alle Reihenfarben zu sehen sind.

**Tabellen:** Normale Tabellen nutzen dieselben Tokens: Außenrahmen und die Linie unter den Spaltenköpfen in `color-chart-border` mit `--border-width`, die Linien zwischen den Zeilen in `color-chart-grid` mit `--line-width`. Die Matrix (ein Baustein aus Kästen) bekommt keinen Tabellenrahmen.

**Aussehen der Tabellen:** Sie sind abgerundet wie die Kästen (`--radius`), mit dem Rahmen aus `color-chart-border` und durchgezogenen Zeilenlinien in `color-chart-grid` (die Form der Hilfslinien aus ADR 0043 gilt nur für Diagramme). Alle Kopfzellen stehen in Akzent mit Text auf Akzent: Spaltenköpfe oben, Zeilenköpfe in der linken Kopfspalte (ein ruhiger Versuch mit grauer Fläche war weniger klar). Jede Spaltenkopfzelle hat unten den Rahmen der Tabelle (mindestens in der Linienstärke, damit die Linie zwischen zwei Kopfzeilen bei Themes ohne Rahmen nicht verschwindet), auch zwischen mehreren Kopfzeilen; die Zeilenköpfe grenzen rechts mit dem Rahmen ab, mit Linien in derselben Farbe dazwischen. Die leere Eckzelle einer Kopfzeile ist in Akzent mit Rahmen unten und rechts (rechts mindestens in der Linienstärke, damit die senkrechte Linie bei zwei Kopfzeilen in Themes ohne Rahmen nicht fehlt), damit der Kopfblock zusammenhängt. Die vier Eckzellen runden selbst (Radius minus Rahmenstärke), weil das Abschneiden durch den Tabellenrahmen allein in der Vorschau nicht überall greift. Bei der Matrix, die aus einzelnen Kästen besteht, sind Spalten- und Zeilenköpfe Kästen in Akzent mit Rahmen und Radius wie ihre Zellen, die Eckzelle bleibt leer, und sie bekommt keinen Tabellenrahmen.
