---
status: accepted
---

# Hintergrund im Theme und auf der Folie, mit freien Farben

Ersetzt den Teil „Hintergrundbilder“ von ADR 0009 und erweitert dort die Gestaltungsoption „Hintergrund“ um freie Werte.

**Im Theme** legt jede Vorlage mit eigener Fläche ihren Hintergrund fest – wie im Folienmaster von Keynote – als **Farbe**, **Verlauf** oder (Titelfolie und Section) **Bild**:

- Bei Farbe und Verlauf ist jede Farbe entweder eine **Theme-Farbe** – gespeichert als Verweis auf den Token (`var(--color-accent)`), sie zieht also mit, wenn sich der Token ändert – oder eine **eigene Farbe** (`#rrggbb`, fester Wert). Die früheren Auswahlen Hintergrundfarbe, Fläche und Akzent gelten als Farbe mit dem entsprechenden Token weiter, samt ihren bisherigen Kontrastpaaren.
- Für andere Farben und Verläufe wählt die App die Schriftfarben automatisch und prüft an jeder Stelle (unten); reicht keine Gruppe, ist das ein Befund des Themes (Regel 4). Akzentfarbige Texte, die das Theme ausdrücklich wählt (z. B. Dachzeile in Akzentfarbe), müssen auf dem Hintergrund reichen, sonst ebenfalls Regel 4.
- **Bild** heißt: Diese Vorlage hat ein Hintergrundbild, welches, wählt jede Folie selbst – ein Theme hat keine Medien. Solange eine Folie keines gewählt hat, zeigt die App beim Bearbeiten ein Platzhalterbild; in Präsentation, PDF und HTML-Export steht dort die Hintergrundfarbe. Kasten oder Schleier liegen dann in der Hintergrundfarbe des Themes.

**Auf der Folie** ist der Hintergrund eine Ausnahme vom Theme:

Er steht nicht im HTML, sondern ist eine eigene Eigenschaft der Folie (`slides/<id>.hintergrund.json`), bearbeitet im Reiter „Hintergrund“ neben HTML und Notizen. Es gibt vier Arten:

- **Wie im Theme** (kein eigener Hintergrund) – Standard; der Reiter nennt, was das Theme für diese Vorlage festlegt.
- **Farbe** – eine Theme-Farbe (als Verweis auf den Token) oder eine eigene, deckende Farbe; gleiche Theme-Farben erscheinen nur einmal.
- **Verlauf** – zwei Farben, jede Theme-Farbe oder eigene, linear (nach unten, nach rechts, diagonal) oder kreisförmig.
- **Bild** – ein Medium, randlos, wahlweise *Füllen* (`object-fit: cover`) oder *Einpassen* (`contain`). Wie bisher nur auf Titelfolie und Section und immer dekorativ; den Kontrast sichert die Gestaltungsoption „Text auf Hintergrundbild“ (Kasten oder Schleier, ADR 0009). Das `<img class="background" alt="">` fügt das Gerüst selbst ein.

**Freie Farben trotz „Farben nur über Tokens“:** Regel 10 bleibt für das HTML einer Folie unverändert. Der Hintergrund dagegen ist kein beliebiges CSS, sondern ein Wert, den die App vollständig kennt – deshalb darf er frei sein, sofern die App den Kontrast lückenlos prüft:

- Die **Schriftfarben** wählt die App automatisch: entweder die des Themes (Text, Nebentext, Überschrift, Link) oder durchgehend die Schriftfarbe auf Akzent – je nachdem, welche Gruppe auf dem Hintergrund den besseren Kontrast hat. Kästen, Code-Blöcke und andere Flächen behalten ihre geprüften Theme-Farben.
- Geprüft wird gegen **jede Stelle** des Hintergrunds; beim Verlauf an dicht verteilten Proben über die ganze Fläche (Mischung in sRGB wie im Browser), also auch an der schwächsten Stelle in der Mitte.
- Erreicht keine der beiden Gruppen den Mindestkontrast (Text 4,5 : 1, Überschriften 3 : 1), ist das ein Befund (Regel 12). Für den Agent ist er wie immer eine harte Sperre.
- Akzentfarbige Texte der Gestaltung (Untertitel, Dachzeile, Agenda-Nummern) behalten ihre Akzentfarbe nur, wenn sie auf dem Hintergrund reicht; sonst nehmen sie die Nebentextfarbe.
- Titelfolie, Section und Statement werden auf einem eigenen Hintergrund durchsichtig und übernehmen die automatisch gewählten Schriftfarben.

Ältere Decks mit `<img class="background">` im HTML werden beim Öffnen übernommen: Das Bild wird zur Eigenschaft „Bild, Füllen“, das Tag verschwindet aus dem HTML. Ein von Hand geschriebenes `<img class="background">` ist ein Befund (Regel 12), der auf den Reiter verweist.

Verworfen: Hintergründe nur pro Folie (jede Section müsste ihren Verlauf einzeln bekommen), Farben und Verläufe nur aus Theme-Tokens (zu eingeschränkt, vor allem bei Verläufen) und Hintergründe als freies CSS im HTML (Kontrast nicht mehr prüfbar).

## Consequences

Regel 12 heißt jetzt „Hintergrund“ und prüft Bild und Kontrast; der Kontrast braucht das Theme und wird deshalb auf Deck-Ebene geprüft. Gerüst, Vorschau, Präsentation, PDF und HTML-Export setzen den Hintergrund aus der Eigenschaft. Der Agent liest ihn mit `slide_lesen` und setzt ihn mit `hintergrund_setzen`. Ein Theme-Wechsel kann einen Hintergrund ungültig machen (andere Schriftfarben) – dann zeigt die Prüfung einen Befund.
