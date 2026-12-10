---
status: accepted
---

# Mitgelieferte Schriften: Inter und JetBrains Mono

**Entscheidung:** Die App liefert Inter (Überschriften und Text, Variable Font, Gewichte 100 bis 900) und JetBrains Mono (Code: Regular, Bold, Italic) mit. Beide stehen unter der SIL Open Font License; die Lizenztexte liegen neben den Dateien (`Core/Sources/Resources/schriften/`) und im HTML-Export. Das Gerüst deklariert sie mit `@font-face` (`folienStil`); die Vorschau liefert sie über das Medien-Schema (`schriften/<Name>`), der Export legt sie unter `schriften/` ab. Alle mitgelieferten Themes und die Standardwerte neuer Themes verweisen auf `"Inter"` und `"JetBrains Mono"`, mit Systemschrift als Rückfall.

**Warum:** Jede Installation und jeder Export soll dasselbe Bild liefern, auch auf Windows, Linux und im PDF. Die SF-Schriften von Apple dürfen nicht weitergegeben oder in fremde Dokumente eingebettet werden; die Themes verwiesen bisher nur auf ihren Namen, ein Export sah ohne SF anders aus.

**Folgen:** Das Paket wächst um etwa 1,7 MB. Weich verliert die runde Überschrift (SF Pro Rounded) und nutzt Inter; Terminal setzt Überschriften in JetBrains Mono. Zeilenumbrüche ändern sich leicht, weil Inter breiter ist als SF. Wer ein Theme mit eigener Schrift baut, trägt sie weiter als Text ein; sie muss auf dem Rechner des Publikums vorhanden sein.
