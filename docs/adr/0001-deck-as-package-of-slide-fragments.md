---
status: accepted
---

# Deck as a package of slide fragments

A deck is a macOS package in which each slide is its own HTML fragment; order and language are kept in a manifest, and the theme sits next to it as a copy. The surrounding document scaffold with slide semantics and screen reader announcements is generated exclusively by the app – only this way can accessibility be enforced instead of being left to the author or agent. At the same time, the agent can edit individual slides with a small context and cleanly diffable results.

## Considered Options

- **One HTML document per deck** (`<section>` per slide): scaffold and semantics would be in the hands of the author or agent; every agent change would affect the whole file.
- **Standalone HTML pages without a shared theme**: no control over semantics, and every slide invents its own design.

## Consequences

Outside the app, slides are not runnable HTML; the HTML export is used for sharing.
