# 0050 – Vollbild als Folienart

**Entscheidung:** Vollbild ist eine gerahmte Folienart (ADR 0047), nicht mehr eine Klasse. Das HTML ist `<h2 class="visually-hidden">Titel</h2>` und `<figure><img …><figcaption>…</figcaption></figure>` ohne Klasse; das Gerüst markiert die Figur beim Rendern selbst (`figure.fullscreen` ist intern). Die Bildunterschrift ist optional.

**Warum:** Die Folie besteht nur aus dem Bild: Es füllt die ganze Folie, der Titel ist unsichtbar, die Unterschrift steht fest im Kasten. Das ist eine eigene Art von Folie wie Titelfolie und Statement und gehört nicht als Klasse ins HTML. Die Klasse `fullscreen` entfällt aus dem Klassenkatalog und aus den Hinweisen für den Agent; er setzt die Folienart mit `folienart_setzen`.

**Folgen:**

- Ältere Slides mit `<figure class="fullscreen">` werden beim Öffnen zur Folienart Vollbild, die Klasse fällt weg.
- In der Vorlagen-Galerie ist Vollbild gerahmt; frei ist nur noch Leer (ADR 0049).
- ADR 0027 (Vollbild-Vorlage mit Dialog für das Bild und Textalternative) gilt sonst unverändert.
