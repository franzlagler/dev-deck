---
status: accepted
---

# Indenting HTML: only the whitespace at the start of a line

Supplements the indentation in the HTML editor (two spaces per level).

A button at the top right of the HTML field (also ⌃⌘I) indents the slide's HTML according to its nesting. **It changes only the whitespace at the start of a line:** lines are not wrapped or joined, nothing is added, repaired or rewritten. This is deliberately kept narrow, because in some places whitespace is content in HTML.

In `<pre>`, `<style>`, `<script>`, `<textarea>`, in comments and in tags spanning several lines, everything stays as it is, so that code blocks and `data-schritte` (lines in the code) remain unchanged. Open `<li>`, `<dt>`, `<dd>`, `<td>`, `<th>`, `<tr>` and `<option>` close at the next tag of the same kind. The result is repeatable: indenting again changes nothing. The text is replaced as a single edit; Undo reverts it in one step. Repairing or "tidying up" errors (e.g. `<br><br>` to `<p>`) is explicitly not part of it.
