---
status: accepted (Prüfung als Hinweis und Wahl der Lesbarkeit ergänzt durch ADR 0030)
---

# Bild abschwächen, Kasten als Klasse, geprüfter Text auf Bildern

Ersetzt in ADR 0009 die Gestaltungsoption „Text auf Hintergrundbild“ (Kasten oder Schleier) und den Satz „Einen schwächeren, frei wählbaren Schleier gibt es nicht“ sowie in ADR 0015 den immer vorhandenen Schleier auf Inhaltsfolien.

Bild und Text sind zwei getrennte Entscheidungen:

**Bild abschwächen** (betrifft das Bild): Je Bereich legt das Theme fest, ob über einem Hintergrundbild der Schleier liegt – an (Standard) oder aus. Eine Folie kann das überschreiben. Ist es an, liegt der Schleier in der Hintergrundfarbe darüber, seine Deckkraft weiterhin für den schlimmsten Fall berechnet; ein frei wählbarer, schwächerer Schleier bleibt verworfen. Ist es aus, steht das Bild unverändert.

**Titel im Kasten** (betrifft den Text): Auf Titelfolie, Section und Statement ist der Kasten keine Option des Themes mehr, sondern die Klasse `box` am Text der Folie – an der `<hgroup>` oder an einem `<div class="box">` um Dachzeile und Titel. Fläche, Rahmen, Ecken und Schatten kommen aus dem Theme, Text auf Fläche ist ein geprüftes Farbpaar. Ein Theme schreibt nie HTML (ADR 0009), deshalb gibt es keinen Kasten als Vorgabe des Themes; der Inspektor setzt oder entfernt die Klasse.

**Text auf unverändertem Bild:** Ohne Abschwächen und ohne Kasten prüft die App den Text gegen das Bild. Sie verkleinert das Bild auf höchstens 320 px – fein genug, dass Text oder Muster im Bild nicht zu einem mittleren Grau verschwimmen –, lässt die ungünstigsten 2 % der Pixel als Rauschen außen vor und misst im Bereich, in dem der Text steht (aus Ausrichtung und senkrechter Lage der Vorlage; bei Inhaltsfolien das ganze Bild), den schlechtesten Kontrast – gefordert sind 4,5 : 1. Reicht er nicht, ist das ein Befund (Regel 16) mit drei Auswegen: Bild abschwächen, Titel im Kasten, andere Textfarbe. Die App schaltet nie still um.

**Textfarbe auf Bild:** Hell, Dunkel oder Automatisch – Hell und Dunkel sind die hellere bzw. dunklere von Text- und Hintergrundfarbe des Themes, Automatisch nimmt die, die auf dem Bild besser abschneidet. Auf dem Bild stehen Titel, Untertitel und Dachzeile in dieser einen Farbe; Kästen auf der Folie behalten ihre Farben. Vorgabe je Bereich im Theme, überschreibbar pro Folie.

## Consequences

Bisherige Themes mit „Kasten“ oder „Schleier“ bekommen „Bild abschwächen: an“; Folien, die bisher im Kasten standen, zeigen nun den Schleier, bis man „Titel im Kasten“ setzt.
