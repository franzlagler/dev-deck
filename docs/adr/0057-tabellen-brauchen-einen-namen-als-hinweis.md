# 0057 – Tabellen brauchen einen Namen (nur Hinweis)

**Entscheidung:** Neue Regel „Tabellen mit Namen“ (`tabellen-namen`, WCAG 1.3.1). Jede Datentabelle braucht eine `<caption>` mit Text, ein `aria-label` oder ein `aria-labelledby`; sonst gibt es einen Hinweis (Stufe „zu prüfen“, ADR 0031). Tabellen mit `role="presentation"`/`none` oder `aria-hidden` sind ausgenommen. Bei Tabellen mit `chart-…`-Klasse sagt die Meldung, dass der Titel des Diagramms fehlt.

**Warum nur ein Hinweis:** WCAG verlangt keinen Namen für jede Tabelle; er ist eine Best Practice. Bei einer Folie, die schon durch ihren Titel erklärt ist, wäre ein Verstoß übertrieben, ein sperrender Agent-Fehler erst recht. Ob ein vorhandener Name aussagekräftig ist, kann die App ohnehin nicht beurteilen.

**Warum eigene Regel:** „Tabellenköpfe“ (Kopfzellen) bleibt ein Verstoß; Name und Köpfe sind verschiedene Eigenschaften mit verschiedener Sicherheit.

**Folgen:** Bestehende Decks zeigen Hinweise bei Tabellen ohne Beschriftung; nichts wird gesperrt.
