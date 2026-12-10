# 0049 – Vorlagen-Galerie ohne Schalter, sechs Vorlagen

**Entscheidung:** Das Popover „Neue Slide“ bietet sechs Vorlagen in einem Raster, in dieser Reihenfolge: Titelfolie, Agenda, Section, Statement (gerahmt, ADR 0047), Vollbild und Leer (frei). Die Ziffern 1 bis 6 wählen direkt. Die Trennung in gerahmt und frei steht nur im Theme-Editor, nicht im Popover.

**Zwei Spalten entfällt:** Der Baustein „Spalten“ unter „Einfügen“ leistet dasselbe, auf einer Leer-Folie.

**Ohne Schalter:** „Titel sichtbar“ und „Mit Untertitel“ entfallen. Jede neue Slide hat einen sichtbaren Titel und, wo die Vorlage einen vorsieht (Leer, Zwei Spalten, Agenda; die Titelfolie hat ihn immer), einen Untertitel als `<hgroup>`. Einen nur für Screenreader sichtbaren Titel schreibt man bei Bedarf selbst (`class="visually-hidden"`).

**Titel + Inhalt entfällt:** Es geht in **Leer** auf, das nur Titel und Untertitel enthält, ohne Liste. Beides ändert ADR 0037, die acht Vorlagen nannte.

**Vorschau:** Die Karten sehen aus wie die Vorschau im Theme-Editor: Folie mit abgerundeten Ecken und Haarlinie auf einer ruhigen Fläche. Die Haarlinie liegt auf einem eigenen Ring um das Bild, weil sie halbtransparent ist und sonst über hellen und dunklen Bildstellen verschieden aussähe. Das Vollbild zeigt statt eines bunten Beispielbilds eine Berglandschaft in Tönen aus Nebentext und Hintergrund des Themes (nur in der Galerie; angelegt wird die Folie mit einem Medium, ADR 0027).
