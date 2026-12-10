---
status: accepted (ersetzt Teile von ADR 0015)
---

# Hintergrundbild im Theme nur bei Titelfolie und Section

Ersetzt den Teil von ADR 0015, der Statement und Agenda ein Hintergrundbild im Theme gibt.

**Entscheidung:** Farbe und Verlauf gibt es als Hintergrund für jeden gerahmten Folientyp – Titelfolie, Section, Statement und Agenda. Ein Bild gibt es im Theme nur für **Titelfolie** und **Section**.

- **Statement** behält Farbe und Verlauf, verliert das Bild. Die Optionen „Bild abschwächen“ und „Textfarbe auf Bild“ sind dort fest (nicht mehr im Theme-Editor).
- **Agenda** bekommt wie Statement die Option „Hintergrund“ mit Farbe und Verlauf (`agenda-background`). Die Option „Hintergrundbild: Ohne | Bild“ (`agenda-background-image`) entfällt. Die Schriftfarben der Agenda – Titel, Untertitel, Aufzählungszeichen – folgen dem Hintergrund wie bei den anderen Folientypen; die Kontrastpaare und die Prüfung der Verläufe gelten auch für sie.
- **Ältere Themes** mit `image` bei Statement oder Agenda laden weiter. Die Wahl gilt als Farbe, es erscheint kein Platzhalterbild, die Werte bleiben im Theme-Paket.
- **Die einzelne Folie** ist nicht betroffen: Jede Folie kann weiter ihr eigenes Hintergrundbild haben (ADR 0015 bleibt dafür gültig), mit Schleier und dem Hinweis „Prüfe selbst“.

**Warum:** Eine Agenda und ein Statement tragen Text und stehen für sich; ein Bild gehört im Theme zu den Folien, die ein Thema eröffnen. Farbe und Verlauf sichern den Kontrast an jeder Stelle (ADR 0012), das Bild nur mit Schleier und Prüfhinweis.
