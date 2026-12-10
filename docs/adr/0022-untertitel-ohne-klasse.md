---
status: accepted
---

# Untertitel without a class

Replaces the class `subtitle` in the class system of ADR 0016.

**What:** An `Untertitel` (subtitle) follows from the structure, as the HTML standard intends: a paragraph after the `Folientitel` (slide title) in the same `<hgroup>` is the subtitle – `<hgroup><h1>Titel</h1><p>Untertitel</p></hgroup>`. The scaffold styles it through the selector `hgroup > h1 ~ p`; color and size are still set by the design. A paragraph before the title in the group is left untouched.

**Why:** The class only repeated what the markup already says. Without it, nobody can forget it – neither by hand nor the agent – and the class system gets one entry smaller.

## Consequences

`Vorlage` (layout) templates, agent guidelines and class suggestions no longer know `subtitle`. When a deck is opened, the app removes the class from existing slides; an empty `class` attribute is dropped in the process.
