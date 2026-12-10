---
status: accepted
---

# Untertitel in jeder Reihenfolge

Ersetzt in ADR 0022 den Satz, dass ein Absatz vor dem Titel in der Gruppe unberührt bleibt.

**Was:** Jeder Absatz in einer `<hgroup>` ist ein Untertitel, gleich ob er vor oder nach dem Titel steht. Das Gerüst und die Gestaltung wählen ihn mit `hgroup > p` statt mit `hgroup > h2 ~ p`; Größe, Farbe und Abstand sind dieselben.

**Warum:** Die Reihenfolge im Quelltext sollte den Stil nicht ändern. Wer den Absatz über den Titel setzt, etwa für eine Zeile wie „Workshop 2026“, bekam bisher die allgemeine Gestaltung der Titelfolie und damit eine andere Größe und Farbe, ohne dass es erkennbar war. Der HTML-Standard erlaubt in einer `<hgroup>` Absätze vor und nach der Überschrift.

## Consequences

Eine Dachzeile über dem Titel in einer `<hgroup>` sieht wie ein Untertitel aus. Die Dachzeile der Section (`<p>` vor dem `<h2>`, nicht in einer Gruppe) behält ihre eigene Gestaltung. Bestehende Decks ändern sich nur dort, wo ein Absatz vor dem Titel in der Gruppe stand. Vorlagen und Agent-Vorgaben schreiben den Untertitel weiter nach dem Titel.
