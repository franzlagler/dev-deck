# 0047 – Framed and free slides, agenda as a Folienart

**Decision:** Slides are **framed** (gerahmt) or **free** (frei). This supplements ADR 0016 (`Folienart` (slide type) as a property) and ADR 0037 (fewer Vorlagen (layouts)).

| | Folienart | Who determines the layout |
|---|---|---|
| **Framed** | Titelfolie (title slide), Agenda, Section, Statement | the theme alone (alignment, vertical position, size, numbers, background) |
| **Free** | Frei (internally `standard`) | the HTML with classes (`columns`, `push-…`); the theme supplies only tokens |

**Agenda as a Folienart:** The HTML is only `<h2>Agenda</h2>` and an ordinary `<ol>`; each item is `<li>Haupttext</li>` or `<li>Haupttext<p>Unterzeile</p></li>` (main text, sub line); the sub line is optional. The scaffold marks the list itself; there is no class in the HTML. Older slides with `<ol class="agenda">` become the Folienart Agenda when opened.

**Agenda options in the theme:**

| Option | Values |
|---|---|
| Richtung (direction) | Senkrecht (vertical; number to the left of the text) or Waagerecht (horizontal; items side by side, number above the text) |
| Aufzählungszeichen (list marker) | 1., 01, I., A., –, Eigenes Format (custom format) |
| Eigenes Format | up to 12 characters; `{n}` stands for the number (e.g. `No. {n}`, `// {n}`), without `{n}` a fixed character |
| Größe (size) | Md, Lg, XL, 2XL |
| Color, font | as before |

The sub line is shown muted (`--color-text-muted`) below the main text.

**Interface:** "Standard" is now called "Frei" (English "Free"). The grid lines of the charts are in the tab "Diagramme und Tabellen" (ADR 0045), no longer with the Vorlagen.

**Theme editor:** Under "Vorlagen" there are only the framed slides left: Titelfolie, Agenda, Section, Statement. The areas "Titel + Inhalt" and "Zwei Spalten" are dropped. Their options are **fixed** and are no longer stored or read: title left in 2xl, nested lists smaller per level, normal column gap, no background image from the theme. An image can still be the own background of any slide (ADR 0012). Older themes load unchanged; the values of these options no longer apply. The color of the Untertitel (subtitle) now belongs to the Titelfolie; on free slides the subtitle is always muted.

**Not yet implemented:** Layout classes on framed slides give a note and have no effect there; `push-*` becomes the complete set (`top`, `bottom`, `left`, `right`, `center`).
