---
status: abgelöst durch ADR 0008
---

# Visuelle Exporte mit Textfassung statt PDF/UA

PDF und PNG werden als visuelle Exporte angeboten, im Export-Dialog ausdrücklich als nicht barrierefrei gekennzeichnet und immer zusammen mit einer Textfassung ausgeliefert; die barrierefreie Fassung des Decks ist der HTML-Export. Ein getaggtes PDF/UA bräuchte eine eigene Pipeline, weil der Standard-Druckweg unter macOS untaggte PDFs erzeugt – ein PDF, das barrierefrei wirkt, es aber nicht ist, wäre schlimmer als ein offen visueller Export. PDF/UA bleibt Ziel für eine spätere Version.

## Consequences

Wer nur das PDF weitergibt, gibt eine nicht barrierefreie Fassung weiter; die Textfassung muss bewusst mitgegeben werden.
