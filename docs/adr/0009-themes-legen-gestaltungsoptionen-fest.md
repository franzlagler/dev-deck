---
status: accepted (Abschnitt „Hintergrundbilder“ ersetzt durch ADR 0012; „Text auf Hintergrundbild“ ersetzt durch ADR 0029)
---

# Themes legen Gestaltungsoptionen fest, kein eigenes CSS

Ein Theme bestimmt neben den Tokens auch, wie die Vorlagen aussehen – ähnlich dem Folienmaster in Keynote. Die Grenze: **Ein Theme darf alles festlegen, was sich als Auswahl aus wenigen Möglichkeiten beschreiben lässt und nur Tokens nutzt; nichts, was freie Werte, eigenes CSS oder eigenes HTML braucht.** Solche Auswahlen heißen Gestaltungsoptionen, etwa Hintergrund (Hintergrundfarbe, Fläche, Akzent), Ausrichtung, Titelgröße, Stil der Aufzählungszeichen (`1.`, `01`, `–`), Farbe des Untertitels oder der Abstand in Layouts. Einzige Ausnahme von der reinen Auswahl ist ein kurzes eigenes Zeichen (höchstens drei Zeichen, ohne CSS-Sonderzeichen) als Aufzählungszeichen der Agenda: Es ist reine Gestaltung, wird nicht vorgelesen, und Farbe und Schrift kommen weiter aus Tokens. Fehlt eine Gestaltung, kommt eine neue Gestaltungsoption hinzu – wie beim wachsenden Token-Schema; fehlt sie in einem Theme, gilt ihr Standardwert.

Verworfen: freies CSS pro Vorlage im Theme (Regelwerk müsste beliebiges CSS prüfen, Kontraste wären nicht mehr garantiert) und Themes mit eigenen Vorlagen samt HTML (der Folieninhalt hinge am Theme, ein Theme-Wechsel könnte Slides zerstören, der Agent bräuchte je Theme andere Klassen).

Hintergrundbilder gehören nicht ins Theme, sondern in die Slide: `<img class="background" src="medien/…" alt="">`, randlos hinter dem Inhalt. Hintergrundbilder gibt es auf Titelfolie und Section; der Kontrast bleibt dabei garantiert, auf eine von zwei Arten (Gestaltungsoption „Text auf Hintergrundbild“): **Kasten** – der Text steht auf einer Fläche in der Flächenfarbe der Vorlage, also einem geprüften Farbpaar; oder **Schleier** – über dem Bild liegt die Flächenfarbe halbdurchsichtig, und die App wählt die Deckkraft so, dass der Text auch im schlimmsten Fall (Bild an dieser Stelle reines Weiß oder reines Schwarz) seinen Mindestkontrast hält. Einen schwächeren, frei wählbaren Schleier gibt es nicht. (Ergänzt mit Scheibe 16; ursprünglich war nur der Kasten vorgesehen.) (Hintergrundvideos sind verworfen, siehe ADR 0014: Videos gibt es nur als Element.)

## Consequences

Jede Kombination von Gestaltungsoptionen muss das Regelwerk prüfen können; eine Option, die ein neues Farbpaar erzeugt (z. B. Nummern in Akzentfarbe auf dem Hintergrund), bringt ihr Kontrastpaar mit. Ein Theme-Wechsel ändert nie das HTML einer Slide.
