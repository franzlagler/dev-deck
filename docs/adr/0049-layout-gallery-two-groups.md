# 0049 – Layouts gallery without a switch, six layouts

**Decision:** The popover "New slide" offers six layouts in a grid, in this order: title slide, Agenda, Section, Statement (framed, ADR 0047), Full screen and Blank (free). The digits 1 to 6 choose directly. The separation into framed and free appears only in the theme editor, not in the popover.

**Two Columns is dropped:** The building block "Columns" under "Insert" does the same, on a Blank slide.

**Without switches:** "Title visible" and "With subtitle" are dropped. Every new slide has a visible title and, where the layout provides one (Blank, Two Columns, Agenda; the title slide always has it), a subtitle as `<hgroup>`. A title visible only to screen readers you write yourself when needed (`class="visually-hidden"`).

**Title + Content is dropped:** It merges into **Blank**, which contains only title and subtitle, without a list. Both change ADR 0037, which named eight layouts.

**Preview:** The cards look like the preview in the theme editor: slide with rounded corners and hairline on a calm surface. The hairline lies on a ring of its own around the image, because it is semi-transparent and would otherwise look different over light and dark parts of the image. Instead of a colorful sample image, the Full screen layout shows a mountain landscape in tones of the theme's muted text and background (only in the gallery; the slide is created with a media item, ADR 0027).
