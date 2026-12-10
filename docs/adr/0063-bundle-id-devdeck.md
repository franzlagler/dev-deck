# 0063 – Bundle-ID `com.example.devdeck`, keine `.accessdeck`-Dateien mehr

Status: angenommen. Ersetzt die Teile von ADR 0017, die „Access Deck“ erhalten wollten.

**Entscheidung:** Der Name „Access Deck“ kommt nirgends mehr vor. Die Bundle-ID ist `com.example.devdeck`, die App liest und schreibt nur noch `.devdeck`-Decks (Typ `com.example.devdeck.deck`), und die Übernahme des alten Ordners `AccessDeck` aus Application Support entfällt.

**Warum:** Die App ist noch nicht verbreitet, und vor einer Beta soll die Bundle-ID endgültig stehen. Später würde jede Änderung den Sandbox-Container (Themes, Einstellungen) und die Dateizuordnung verschieben.

**Folgen:** Die App bekommt einen neuen Sandbox-Container. Daten aus dem Container `com.example.accessdeck` (Theme-Bibliothek, Einstellungen) müssen einmalig von Hand hinübergeholt werden. Alte `.accessdeck`-Decks lassen sich nicht mehr öffnen; wer eines hat, benennt die Endung in `.devdeck` um.
