---
status: accepted
---

# Subtitle in any order

Replaces the sentence in ADR 0022 saying that a paragraph before the title in the group is left untouched.

**What:** Every paragraph in an `<hgroup>` is a subtitle, whether it comes before or after the title. The scaffold and the styling select it with `hgroup > p` instead of `hgroup > h2 ~ p`; size, color and spacing are the same.

**Why:** The order in the source should not change the style. Anyone who puts the paragraph above the title, for example for a line like "Workshop 2026", used to get the general styling of the title slide and thus a different size and color, without it being apparent. The HTML standard allows paragraphs before and after the heading in an `<hgroup>`.

## Consequences

A kicker above the title in an `<hgroup>` looks like a subtitle. The kicker of the section (`<p>` before the `<h2>`, not in a group) keeps its own styling. Existing decks change only where a paragraph stood before the title in the group. Layouts and agent guidelines continue to write the subtitle after the title.
