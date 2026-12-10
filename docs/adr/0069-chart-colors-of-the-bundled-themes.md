# 0069 – Chart colors of the bundled themes

Status: accepted. Supplements ADR 0045.

## Decision

Each bundled theme defines series 2 to 6 of the charts itself; series 1 remains the accent. The colors are chosen specifically and are no longer derived from the text, info, success, warning and error colors.

Requirements that a test checks for every fixed theme:

- Each series has at least 3 : 1 against the background; the rule "Contrast in the theme" demands 4.5 : 1 for chart series and blocks below that.
- No color appears twice.
- Series 2 to 6 resemble neither the text color nor a status color.

During design the colors were additionally checked for distinguishability under normal vision as well as red-green color deficiency (deuteranopia, protanopia); the smallest color distance (ΔE) between two series is at least 19 for all themes.

## Why

Before, there were duplicate series (Light, Studio, Terminal), barely distinguishable ones (Dark, Paper) and status colors as data series, which suggest a meaning.

## Consequences

Existing decks carry a copy of their theme and keep the old colors until the theme is updated.
