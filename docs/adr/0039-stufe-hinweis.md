# 0039 – Level "Hinweis" instead of "Zu prüfen"

**Decision:** The second level of a `Befund` (finding) is called "Hinweis" (English "Notice"), no longer "Zu prüfen". Replaces the name from ADR 0031; its content still applies: a Hinweis does not block the agent and does not warn before presenting and export, but stays visible.

**Why:** "Zu prüfen" (to be checked) was ambiguous, because there are also rules that only the user can check (`Prüfart` "Selbst prüfen", check yourself). "Warnung" (warning) is in the glossary under `_Avoid_` and already means the warning before presenting and export. "Verdacht" (suspicion) and "Vorsicht" (caution) did not sound good.

**Unchanged:** Identifier `zu_pruefen` in the agent's JSON, the enum case `Befund.Stufe.zuPruefen`, orange color and warning triangle. The `Prüfart` "Selbst prüfen" keeps its name. "Hinweisbalken" (notice bar) in the theme is a different thing.
