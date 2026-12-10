# 0049 – Vorlagen gallery without a switch, six Vorlagen

**Decision:** The popover "Neue Slide" (new slide) offers six Vorlagen (layouts) in a grid, in this order: Titelfolie, Agenda, Section, Statement (framed, ADR 0047), Vollbild (full image) and Leer (blank; free). The digits 1 to 6 choose directly. The separation into framed and free appears only in the theme editor, not in the popover.

**Zwei Spalten is dropped:** The Baustein "Spalten" (columns) under "Einfügen" (insert) does the same, on a Leer slide.

**Without switches:** "Titel sichtbar" and "Mit Untertitel" are dropped. Every new slide has a visible title and, where the Vorlage provides one (Leer, Zwei Spalten, Agenda; the Titelfolie always has it), a subtitle as `<hgroup>`. A title visible only to screen readers you write yourself when needed (`class="visually-hidden"`).

**Titel + Inhalt is dropped:** It merges into **Leer**, which contains only title and subtitle, without a list. Both change ADR 0037, which named eight Vorlagen.

**Preview:** The cards look like the preview in the theme editor: slide with rounded corners and hairline on a calm surface. The hairline lies on a ring of its own around the image, because it is semi-transparent and would otherwise look different over light and dark parts of the image. Instead of a colorful sample image, the Vollbild shows a mountain landscape in tones of the theme's muted text and background (only in the gallery; the slide is created with a media item, ADR 0027).
