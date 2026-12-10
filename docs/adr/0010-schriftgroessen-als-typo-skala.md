---
status: superseded by 0018
---

# Font sizes as a type scale (Typo-Skala) from base size and ratio

A theme no longer sets font sizes individually but through a type scale as in design systems: a **base size** (`--size-base`, in slide pixels, default 40 px, at least 24 px) and a **ratio** (`--size-scale`, choice of 1.2 Minor Third · 1.25 Major Third · 1.333 Perfect Fourth · 1.5 Perfect Fifth; default 1.333). Derived from these: text = base size, level-3 heading = × ratio, level-2 = × ratio², slide title (Folientitel) = × ratio³. When the base size changes, everything grows with it. The derived sizes remain in the CSS as `--size-text`, `--size-h3`, `--size-h2` and `--size-h1`, so slides and design use them unchanged.

The base size is measured in slide pixels instead of the 16 px common on the web: a slide 1920 px wide is read from several meters away; 16 px would be footnote size there, and the usual base font on slides is 32–44 px.

Whatever is set relative to sizes of the scale (title sizes of the layouts, subtitle, kicker, nested lists) always has a lower bound: never smaller than 24 px or than the base size. Because the ratio is greater than 1, all headings lie above the base size; the minimum size thus stays directly checkable against the base size.

The previous individual tokens `--size-text`, `--size-h1`, `--size-h2` and `--size-h3` cease to exist as a setting. Existing themes are converted on loading: base size = previous text size, ratio = the one closest to (slide title / text)^(1/3). Rejected: both models side by side ("custom sizes") – two models would be harder to understand, and themes in the individual mode would not grow along.

## Consequences

Headings of existing themes shift by a few pixels; the default theme gets a slide title of 95 instead of 88 px. A single heading level can no longer be set independently.
