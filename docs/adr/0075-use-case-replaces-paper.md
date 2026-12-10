---
status: accepted
---

# Use Case replaces Paper

Supplements ADR 0025 (bundled themes) and 0060.

**Decision:** The bundled theme "Paper" (former identifier `papier`) is dropped; "Use Case" (identifier `usecase`) takes its place: slightly yellowish ground, bold SF Pro, 6 px thick borders and lines, hard shadow (ADR 0074), ink instead of an accent color. Title slide and section are left-aligned at the bottom.

**Why:** Paper was an experiment (creamy ground, Hoefler Text, red-brown) and never shipped; the draft with texture and a border around the boxes did not convince. A very plain theme whose accents are set by the borders is a better addition next to Light and Dark.

**Consequences:** A deck that uses Paper keeps its copy of the theme in the package and looks the same; in the library it no longer appears as a fixed theme. The version of Use Case is 1, because it was never published.
