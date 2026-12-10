# 0039 – Level "Notice" instead of "To check"

**Decision:** The second level of a Finding is called "Notice", no longer "To check". Replaces the name from ADR 0031; its content still applies: a notice does not block the agent and does not warn before presenting and export, but stays visible.

**Why:** "To check" was ambiguous, because there are also rules that only the user can check (check type "Check yourself"). "Warning" is in the glossary under `_Avoid_` and already means the warning before presenting and export. "Suspicion" and "Caution" did not sound good.

**Unchanged:** Identifier `to_check` in the agent's JSON, the enum case `Finding.Step.toCheck`, orange color and warning triangle. The check type "Check yourself" keeps its name. "notice bar" in the theme is a different thing.
