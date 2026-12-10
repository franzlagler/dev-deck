# 0057 – Tables need a name (note only)

**Decision:** New rule "Tables with names" (`tables-names`, WCAG 1.3.1). Every data table needs a `<caption>` with text, an `aria-label` or an `aria-labelledby`; otherwise there is a notice (at the time the level "to check", ADR 0031). Tables with `role="presentation"`/`none` or `aria-hidden` are exempt. For tables with a `chart-…` class, the message says that the chart's title is missing.

**Why only a note:** WCAG does not require a name for every table; it is a best practice. For a slide already explained by its title, a violation would be excessive, a blocking agent error all the more. Whether an existing name is meaningful the app cannot judge anyway.

**Why a rule of its own:** "Table headers" (header cells) stays a violation; name and headers are different properties with different certainty.

**Consequences:** Existing decks show notes for tables without a caption; nothing is blocked.
