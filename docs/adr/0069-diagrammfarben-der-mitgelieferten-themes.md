# 0069 – Diagrammfarben der mitgelieferten Themes

Status: angenommen. Ergänzt ADR 0045.

## Entscheidung

Jedes mitgelieferte Theme legt die Reihen 2 bis 6 der Diagramme selbst fest; Reihe 1 bleibt der Akzent. Die Farben sind eigens gewählt und nicht mehr aus Text-, Info-, Erfolgs-, Warn- und Fehlerfarbe abgeleitet.

Anforderungen, die ein Test für jedes feste Theme prüft:

- Jede Reihe hat mindestens 3 : 1 zum Hintergrund; die Regel „Kontrast im Theme“ verlangt für Diagramm-Reihen 4,5 : 1 und sperrt darunter.
- Keine Farbe kommt doppelt vor.
- Die Reihen 2 bis 6 gleichen weder der Textfarbe noch einer Statusfarbe.

Beim Entwurf wurden die Farben zusätzlich auf Unterscheidbarkeit bei normalem Sehen sowie Rot-Grün-Schwäche (Deuteranopie, Protanopie) geprüft; der kleinste Farbabstand (ΔE) zwischen zwei Reihen liegt bei allen Themes bei mindestens 19.

## Warum

Vorher gab es doppelte Reihen (Hell, Studio, Terminal), kaum unterscheidbare (Dunkel, Papier) und Statusfarben als Datenreihen, die eine Bedeutung nahelegen.

## Folgen

Bestehende Decks tragen eine Kopie ihres Themes und behalten die alten Farben, bis das Theme aktualisiert wird.
