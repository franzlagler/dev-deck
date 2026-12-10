---
status: accepted
---

# Vollbild als Vorlage

**Was:** Eine neue Vorlage „Vollbild“ (englisch „Full screen“) zeigt ein Bild randlos über die ganze Folie. Das HTML ist gewöhnlich, mit einer Klasse an der Abbildung:

```html
<h1 class="visually-hidden">Moodboard</h1>
<figure class="fullscreen">
  <img src="medien/moodboard.jpg" alt="…">
  <figcaption>Abb. 1 – Farben und Formen der App</figcaption>
</figure>
```

Das Bild ist **Inhalt**, kein Dekor: Es hat eine Textalternative (Regel 3) und erscheint in der Textfassung. Darin unterscheidet es sich vom Hintergrundbild (ADR 0015), das immer dekorativ ist. Der Folientitel ist nur für Screenreader da – das Bild ist die Aussage. Eine Bildunterschrift steht, falls vorhanden, unten links in einem Kasten in Hintergrund- und Textfarbe des Themes, also einem geprüften Farbpaar; Text direkt auf dem Bild gibt es nicht. Das Bild füllt die Folie und wird dazu am Rand beschnitten (`object-fit: cover`).

**Warum als Vorlage mit Klasse und nicht als Folienart:** Die Folienart steuert eine Hülle um Text (Titelfolie, Section, Statement). Ein Vollbild ist nur eine anders gestaltete Abbildung; als Klasse bleibt es gewöhnliches HTML, das der Agent schreiben kann, und ein Wechsel der Folienart zerstört nichts. Verworfen: das Hintergrundbild dafür zu nutzen – es hat bewusst keine Textalternative.

## Consequences

Beim Anlegen fragt die App nach Bild, Textalternative, Titel und optionaler Bildunterschrift. Ein Bildmosaik (mehrere Bilder als Kacheln) ist vorerst zurückgestellt; mehrere Bilder lassen sich mit `columns` anordnen, ohne Beschnitt.
