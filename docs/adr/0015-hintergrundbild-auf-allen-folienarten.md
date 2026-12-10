---
status: accepted (Bilder im Theme ersetzt durch ADR 0028; Schleier auf Inhaltsfolien ersetzt durch ADR 0029; Bild im Theme bei Statement und Agenda ersetzt durch ADR 0053)
---

# Hintergrundbild auf allen Folienarten

Ersetzt die Beschränkung „Hintergrundbild nur auf Titelfolie und Section“ aus ADR 0012 (und ADR 0009).

Ein Hintergrundbild ist auf jeder Folienart möglich – im Theme je Vorlage und auf der einzelnen Folie. Der Kontrast bleibt garantiert:

- **Titelfolie, Section, Statement**: Der Text steht gesammelt in der Vorlage. Die Gestaltungsoption „Text auf Hintergrundbild“ sichert den Kontrast: **Kasten** oder **Schleier** (Deckkraft für den schlimmsten Fall berechnet). Statement bekommt dafür wie Titelfolie und Section die Füllung „Bild“.
- **Alle anderen Folien** (Titel + Inhalt, Zwei Spalten, Agenda …): Der Text ist über die ganze Folie verteilt, ein Kasten ginge nicht. Über dem Bild liegt immer ein **Schleier über die ganze Folie** in der Hintergrundfarbe. Seine Deckkraft hält Text, Nebentext und Links bei 4,5 : 1, Überschriften und Linien bei 3 : 1 und die Akzentfarbe, wo die Gestaltung sie als Textfarbe nutzt, bei 4,5 : 1 – auch wenn das Bild an einer Stelle reines Weiß oder reines Schwarz ist. Im Theme bekommen diese Vorlagen die Option „Hintergrundbild: Ohne | Bild“.

Auf Folien mit viel Text bleibt das Bild dadurch eine zarte Textur (Schleier meist 80–90 %). Ein schwächerer, frei wählbarer Schleier ist verworfen, er würde den Kontrast nicht garantieren. Wie bisher wählt jede Folie ihr Bild selbst; sieht das Theme ein Bild vor und die Folie hat keines, zeigt die Bearbeitung das Platzhalterbild, Präsentation und Export die Hintergrundfarbe.

## Consequences

Regel 12 meldet kein „Bild nur auf Titelfolie oder Section“ mehr. Der Agent darf ein Bild auf jede Folie setzen.
