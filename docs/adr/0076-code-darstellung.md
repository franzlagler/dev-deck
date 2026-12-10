---
status: accepted
---

# Dateiname, Zeilennummern und Diff bei Code-Blöcken

**Entscheidung:** Ein Code-Block kann `data-file="Name"` am `<pre>` tragen (Kopfzeile aus CSS-`attr()`) und `data-line-numbers` am `<code>` (CSS-Zähler mit leerem Alternativtext, damit Kopieren und Screenreader sie auslassen). `language-diff` zerlegt den Code in Zeilen und markiert `+`/`-` mit `diff-added`/`diff-removed`. Die Zeichen bleiben im Text, die Hintergrundfarbe unterstützt nur (WCAG 1.4.1).

**Verworfen:** Automatische Einrückung beim Tippen und Einfügen; Markierung einzelner Wörter (nicht gewünscht).

**Folgen:** Alles liegt im Gerüst, die Slide-Datei bleibt frei von Farben. Ein Schalter im Theme für Zeilennummern ist nicht nötig.
