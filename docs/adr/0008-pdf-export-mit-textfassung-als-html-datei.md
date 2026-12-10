---
status: accepted
---

# PDF-Export mit Textfassung als einzelne HTML-Datei

Der visuelle Export ist nur noch ein PDF; PNG entfällt. Das PDF bleibt untaggt und wird im Export-Dialog ausdrücklich als nicht barrierefrei gekennzeichnet – die Begründung aus ADR 0003 gilt weiter: Der Druckweg über WebKit liefert keine Tags, und ein PDF, das barrierefrei wirkt, es aber nicht ist, wäre schlimmer als ein offen visueller Export. Selbst Keynote erzeugt zwar getaggte PDFs, die aber an Barrierefreiheitsprüfungen scheitern.

Die Textfassung ist eine einzelne HTML-Datei ohne Gestaltung (kein CSS, kein JavaScript, keine Medien): echte Überschriften, Listen, Tabellen und Sprachauszeichnung, Bilder durch ihre Textalternative ersetzt, Code vollständig als Text. Als einzelne Datei lässt sie sich zusammen mit dem PDF weitergeben, etwa per Mail – ein Ordner wie beim HTML-Export bliebe dabei leicht zurück. Sie entsteht aus demselben Aufbau wie der HTML-Export, nur ohne dessen Gestaltung und Steuerung.

Im Export-Dialog ist „Barrierefreie Textfassung (HTML) beilegen“ standardmäßig angehakt und abwählbar. Die Datei ließe sich ohnehin löschen; das vorausgewählte Häkchen erhält den Anstoß, sie mitzugeben, ohne den Export zu bevormunden.

Ersetzt ADR 0003. PDF/UA mit eigener Tag-Pipeline (z. B. über die Tagging-API von Core Graphics) bleibt Ziel für eine spätere Version.

## Consequences

Wer das Häkchen entfernt oder nur das PDF weitergibt, gibt eine nicht barrierefreie Fassung weiter. Die präsentierbare, barrierefreie Fassung mit Theme bleibt der HTML-Export.
