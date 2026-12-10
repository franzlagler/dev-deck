# 0062 – Lines of tables and inner padding of boxes in the theme

Status: angenommen (accepted); the vertical lines between the columns are dropped since ADR 0077

## Context

Tables had fixed header cells in the accent color, an outer border with radius and row lines. That did not fit the character of all themes.

## Decision

- Tables work with lines, everywhere: no border, no fill. Header row and row header carry a thick line (at least the line width) in the heading color, all other lines are thin (1 px) in the grid color (`color-chart-grid`).
- The empty cell at the top left with header row and row header belongs to both headers and carries their lines.
- Two tokens in the tab "Diagramme und Tabellen" (section "Tabellen", since ADR 0065; first in the tab "Kästen"): `table-lines-vertical` (`off`, `on`: vertical lines between the columns) and `table-lines-weight` (`header`: only the header thick; `all`: all lines thick). Default in all themes: `off` and `header`.
- The matrix consists of individual boxes. Its headers are only a label in the heading color, without surface and without line; the cells stay boxes.
- Rule of thumb for the three table Bausteine (building blocks): lines read data, boxes place fields. Table and comparison (`comparison`: equally wide, centered columns) have the same lines and follow the same theme options; the matrix consists of boxes.
- Callout style gets "Ohne" (neither stripe nor border). The border follows the border width of the boxes: without a border for the boxes, none for the callout either.
- Boxes, flows, groups, hierarchies and matrices have inner paddings of their own (`space-box-y`, `space-box-x`).

## Consequences

Tables look built the same in all themes and take over only colors, fonts and line width from the theme. Filled header cells and the table border are dropped; fills (light or in the tone of the accent) would be a later option. The versions of the bundled themes are raised.
