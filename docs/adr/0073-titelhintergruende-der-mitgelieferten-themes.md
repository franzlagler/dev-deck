---
status: accepted
---

# Titelhintergründe der mitgelieferten Themes

Ergänzt ADR 0028 und 0053: Mitgelieferte Themes bringen ihr Hintergrundbild selbst mit.

**Entscheidung:** Terminal, Studio und Weich haben auf Titelfolie und Section einen eigenen Hintergrund; Section hat denselben wie die Titelfolie. Statement und Agenda bleiben bei der Hintergrundfarbe. Papier bleibt ohne Bild.

- **Terminal:** Bild mit grünen Code-Zeilen und einem Cursor auf dem dunklen Grund, rechts, abseits des Titels.
- **Studio:** Bild aus vier Formen (Quadrat, Kreis, Viertelkreis, Rahmen) in Blau und Schwarz in der oberen rechten Ecke.
- **Weich:** Kein Bild, sondern ein diagonaler Verlauf von Akzent zu Info in den Farben des Themes. Die Schrift darauf wählt die App nach ADR 0012; die Dachzeile der Section steht deshalb in der Textfarbe statt im Akzent.

**Bilder im Paket:** Die zwei Bilder liegen als JPEG (1920 × 1080) in `Core/Sources/Resources/theme-bilder` und werden beim Start in `Theme.bilder` geladen, wie die Bilder eines eigenen Themes (ADR 0028). „Bild abschwächen“ ist aus, die Textfarbe automatisch.

**Kontrast:** Ein Test prüft für Titelfolie und Section, dass die gewählte Textfarbe im Textbereich 4,5 : 1 gegen das Bild erreicht. Der Hinweis „Prüfe selbst“ (ADR 0029) bleibt für jedes unveränderte Bild bestehen.

**Version:** Die Versionen bleiben 1; die Themes waren nie veröffentlicht.
