# 0047 – Framed and free slides, agenda as a slide type

**Decision:** Slides are **framed** or **free**. This supplements ADR 0016 (slide type as a property) and ADR 0037 (fewer layouts).

| | slide type | Who determines the layout |
|---|---|---|
| **Framed** | title slide, Agenda, Section, Statement | the theme alone (alignment, vertical position, size, numbers, background) |
| **Free** | (internally `standard`) | the HTML with classes (`columns`, `push-…`); the theme supplies only tokens |

**Agenda as a slide type:** The HTML is only `<h2>Agenda</h2>` and an ordinary `<ol>`; each item is `<li>Main text</li>` or `main text, sub line`; the sub line is optional. The scaffold marks the list itself; there is no class in the HTML. Older slides with `<ol class="agenda">` become the slide type Agenda when opened.

**Agenda options in the theme:**

| Option | Values |
|---|---|
| Direction | Vertical (number to the left of the text) or Horizontal (items side by side, number above the text) |
| List marker | 1., 01, I., A., –, Custom format |
| Custom format | up to 12 characters; `{n}` stands for the number (e.g. `No. {n}`, `// {n}`), without `{n}` a fixed character |
| Size | Md, Lg, XL, 2XL |
| Color, font | as before |

The sub line is shown muted (`--color-text-muted`) below the main text.

**Interface:** "Standard" is now called "Free". The grid lines of the charts are in the tab "Charts and tables" (ADR 0045), no longer with the layouts.

**Theme editor:** Under "Layouts" there are only the framed slides left: title slide, Agenda, Section, Statement. The areas "Title + Content" and "Two Columns" are dropped. Their options are **fixed** and are no longer stored or read: title left in 2xl, nested lists smaller per level, normal column gap, no background image from the theme. An image can still be the own background of any slide (ADR 0012). Older themes load unchanged; the values of these options no longer apply. The color of the subtitle now belongs to the title slide; on free slides the subtitle is always muted.

**Not yet implemented:** Layout classes on framed slides give a note and have no effect there; `push-*` becomes the complete set (`top`, `bottom`, `left`, `right`, `center`).
