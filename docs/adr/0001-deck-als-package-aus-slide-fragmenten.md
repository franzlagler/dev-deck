---
status: accepted
---

# Deck als Package aus Slide-Fragmenten

Ein Deck ist ein macOS-Package, in dem jede Slide ein eigenes HTML-Fragment ist; Reihenfolge und Sprache stehen in einem Manifest, das Theme liegt als Kopie daneben. Das umgebende Dokumentgerüst mit Folien-Semantik und Screenreader-Ansagen erzeugt ausschließlich die App – nur so lässt sich Barrierefreiheit erzwingen, statt sie Autor oder Agent zu überlassen. Zugleich kann der Agent einzelne Slides mit kleinem Kontext und sauber diffbar bearbeiten.

## Considered Options

- **Ein HTML-Dokument pro Deck** (`<section>` je Folie): Gerüst und Semantik lägen in der Hand von Autor bzw. Agent; jede Agent-Änderung beträfe die ganze Datei.
- **Eigenständige HTML-Seiten ohne gemeinsames Theme**: Keine Kontrolle über Semantik, und jede Folie erfindet ihr eigenes Design.

## Consequences

Slides sind außerhalb der App kein lauffähiges HTML; zum Weitergeben dient der HTML-Export.
