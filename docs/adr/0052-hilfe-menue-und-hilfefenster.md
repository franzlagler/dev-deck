# 0052 – Hilfe-Menü und Hilfefenster

**Entscheidung:** Das Hilfe-Menü hat nach dem Suchfeld von macOS vier Einträge, in drei Gruppen:

```
Dev Deck Hilfe                ⇧⌘/
──────────────────────────────
Klassen nachschlagen          ⌥⌘R
Regeln nachschlagen
──────────────────────────────
Agent einrichten …
```

- **Dev Deck Hilfe** öffnet ein Fenster mit drei Kapiteln – Erste Schritte, Folienarten, Kurzbefehle –, gebaut wie die Klassen- und die Regelseite (Kapitel links, Inhalt rechts). Es ersetzt den Standardeintrag von macOS, der ohne Hilfebuch ins Leere führt.
- **Klassen nachschlagen** und **Regeln nachschlagen** öffnen die beiden bestehenden Nachschlagewerke (Klassen-Referenz, ADR 0051; Regeln, ADR 0032). Der Menüpunkt nennt die Handlung, der Fenstertitel den Inhalt.
- **Agent einrichten …** öffnet die Einstellungen beim Reiter „Agent“, wo Erlaubnis, Befehl für Claude Code und Eintrag für Claude Desktop stehen (ADR 0005). Die Anleitung wird nicht ein zweites Mal in der Hilfe geschrieben.

**Warum nicht „Über Klassen“ oder „Referenz“:** „Über“ ist am Mac für das Info-Fenster der App reserviert. Verben („nachschlagen“, „einrichten“) sagen, was passiert.

**Inhalt als Daten:** Kapitel und Kurzbefehle stehen als Daten in der Fachlogik (`Hilfe`) und sind getestet, auch ihre englische Fassung. Die Kurzbefehle stehen dort ein zweites Mal neben den Menüs der App; ändert sich einer, muss er auch in `Hilfe.kurzbefehle` geändert werden.
