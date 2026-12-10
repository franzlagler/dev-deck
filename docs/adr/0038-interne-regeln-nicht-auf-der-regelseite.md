# 0038 – Interne Regeln nicht auf der Regelseite

**Entscheidung:** Die Regelseite und `regeln_lesen` zeigen nur Regeln, die Nutzer selbst beachten und nachvollziehen. Ausgenommen sind:

- **Aufbau der App:** „Bausteine passend verwenden“ und „Folienart“. Sie betreffen, wie die App ihr eigenes HTML aufbaut.
- **Bewegung:** „Bewegung“ und „Nichts blitzt“. Das Theme hat noch kein Konzept für Bewegung; bis das geklärt ist, steht dazu nichts auf der Seite.

**Was bleibt:** Die Prüfungen laufen unverändert und erzeugen Befunde. Sie haben nur keinen Verweis auf die Regelseite. Ihre Titel stehen weiter im Katalog für `Regelkatalog.info(kennung:)`, aber nicht in `Regelkatalog.alle`. Das ändert ADR 0034 (Gruppen „Aufbau der App“ und „Bewegung“ entfallen).

**Style-Attribute:** Animation in einem `style`-Attribut ist nur ein „Hinweis“, nie ein Verstoß. Feste Farben regelt ADR 0040.
