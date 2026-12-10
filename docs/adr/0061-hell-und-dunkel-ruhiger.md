# 0061 – Hell und Dunkel ruhiger

**Entscheidung:** Ändert ADR 0025 und 0060 für das Paar Hell und Dunkel (Version 4). Sie bleiben gleich gestaltet, nur die Farben unterscheiden sich.

- Section und Statement in `2xl` statt `3xl`; das Statement steht mittig.
- Die Dachzeile der Section in der Textschrift statt der Code-Schrift.
- Die Agenda zählt mit „1.“, „2.“ in Akzentfarbe und kleiner Größe, in der Textschrift, senkrecht; das Zeichen „//“ entfällt. Nur Dunkel setzt die Zahlen in der Überschriftenfarbe: Das Akzentblau erreicht auf Anthrazit 3,5 : 1, Text braucht 4,5 : 1.
- Callouts mit Streifen statt Rahmen. Kästen, Callouts und Code-Blöcke haben keinen Rahmen (`border-width` und `code-border-width` 0 px); die Fläche grenzt ab. Linien bleiben 2 px.

**Warum:** Die Werte stammen aus dem Feinabstimmen im Theme-Editor (ADR 0060) und sind ruhiger als der erste Entwurf im Stil eines Code-Editors. Die Kontrastprüfung der mitgelieferten Themes bleibt Bedingung.

**Folgen:** Decks mit einer Kopie von Hell oder Dunkel bekommen das Update angeboten.
