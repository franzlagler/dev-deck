---
status: accepted
---

# Signal as a fixed theme

Supplements ADR 0025 and 0060.

**Decision:** The custom theme "Signal" becomes a bundled theme (identifier `signal`, version 1, after Weich): bluish-white ground, deep black, blue as accent, 10 px thick borders and lines, all table lines thick, Inter Tight for headings, Inter for text, JetBrains Mono for code, title slide and section at the top left, both on the same wave image (`signal-titel.jpg`, 2560 × 1440, unchanged, light text; text on it remains, as with Terminal and Studio, a note according to ADR 0029). For this the app also bundles Inter Tight (ADR 0078). The values come from the custom theme; options that do not exist in the schema (`box-border`, `box-fill`, `box-radius`) and the outdated value `shadow` are dropped.

In addition, the fine-tuning from developer mode (ADR 0060) is adopted: Hell and Dunkel with agenda numbers in `md` (Dunkel with dots in the chart grid), Use Case with chart border `#4a4a55`, tight heading (`-0.04em`), all table lines thick and agenda numbers in `lg`, Studio with its own agenda format, Weich without a border around code blocks.

**Consequences:** The custom theme with the same name stays in the library until someone deletes it. The origin of the wave image is not documented (it comes from the custom theme and resembles an Apple wallpaper); clarify or replace it before a release. "Senkrechte Linien" for Dunkel are dropped with ADR 0077.
