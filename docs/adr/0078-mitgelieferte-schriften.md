---
status: accepted
---

# Bundled fonts: Inter and JetBrains Mono

**Decision:** The app bundles Inter (headings and text, variable font, weights 100 to 900) and JetBrains Mono (code: Regular, Bold, Italic). Both are under the SIL Open Font License; the license texts lie next to the files (`Core/Sources/Resources/schriften/`) and in the HTML export. The scaffold declares them with `@font-face` (`folienStil`); the preview delivers them through the media scheme (`schriften/<Name>`), and the export places them under `schriften/`. All bundled themes and the default values of new themes refer to `"Inter"` and `"JetBrains Mono"`, with the system font as fallback.

**Why:** Every installation and every export should deliver the same picture, also on Windows, Linux and in the PDF. Apple's SF fonts may not be passed on or embedded in other documents; the themes so far referred only to its name, and an export without SF looked different.

**Consequences:** The package grows by about 1.7 MB. Weich loses the rounded heading (SF Pro Rounded) and uses Inter; Terminal sets headings in JetBrains Mono. Line breaks change slightly, because Inter is wider than SF. Anyone who builds a theme with their own font continues to enter it as text; it has to be present on the audience's machine.
