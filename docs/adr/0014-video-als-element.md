---
status: accepted
---

# Video als Element, genau nach WCAG 2.1 AA

Videos gibt es als Element im Inhalt einer Folie, nicht als Hintergrund. Ein Hintergrundvideo (in ADR 0009 noch für später vorgesehen) ist verworfen: Bewegung hinter Text erschwert das Lesen, und der Nutzen rechtfertigt den Aufwand nicht.

Wir erfüllen, was WCAG 2.1 AA verlangt, und nicht mehr. Regel 13 „Video“ prüft jedes `<video>`:

- Immer `controls` – die Bedienelemente des Browsers sind mit Tastatur und Screenreader bedienbar und erlauben das Anhalten (2.1.1, 2.2.2).
- `autoplay` nur zusammen mit `muted` – nichts startet von selbst mit Ton (1.4.2).
- **Mit Ton:** Untertitel als `<track kind="captions" src="medien/….vtt">` (1.2.2). Ein Transkript ersetzt sie nicht. Dazu die Angabe zur Audiodeskription (1.2.5) als `data-audio-description`: `not-needed` (das Bild zeigt nichts, was man nicht hört) oder `included` (im Ton enthalten). Ob die Angabe stimmt, kann die App nicht prüfen; sie verlangt nur, dass sie bewusst gemacht wird.
- **Ohne Ton (`muted`):** eine Beschreibung, was zu sehen ist – `<figcaption>` in der umgebenden `<figure>` oder `aria-describedby` (1.2.1).

Kein Transkript als Zusatz, kein Editor für Untertitel: Die `.vtt`-Datei bringt man selbst mit.

Videos (MP4, MOV, M4V) sind Medien des Decks. Standbild und Untertitel (WebVTT) **gehören zu ihrem Video**: Das Deck hält die Zuordnung im Manifest (`zubehoer`), die Dateien liegen wie alle Medien in `medien/`. In der Medienliste erscheinen sie nicht eigens, sondern nur in den Details des Videos; Löschen und Umbenennen des Videos nehmen sie mit. Beim Hinzufügen eines Videos erzeugt die App das Standbild aus dem ersten Bild; in den Details des Videos lässt es sich durch ein eigenes Bild ersetzen (als JPEG unter demselben Namen, damit Folien ihren Verweis behalten) oder wieder aus dem ersten Bild erzeugen; es steht im `poster`-Attribut und erscheint im PDF, in Vorschaubildern und solange das Video nicht läuft. Untertitel fügt man in den Details des Videos oder im Dialog „Video“ hinzu; eine lose hinzugefügte `.vtt` gehört zum Video gleichen Namens (`demo.vtt`, `demo.de.vtt` → `demo.mp4`). Beim Präsentieren startet und stoppt die Taste V das Video der aktuellen Folie; die Leertaste blättert weiter. Der HTML-Export nimmt Videos und Untertitel mit und läuft offline.

## Consequences

Das Medien-Schema der App liefert Byte-Bereiche aus, weil WebKit Videos stückweise lädt. Die Textfassung enthält statt des Videos dessen Bildunterschrift. Pakete werden mit Videos groß; eine Größengrenze gibt es vorerst nicht.
