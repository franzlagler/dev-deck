# 0050 – Full screen as a slide type

**Decision:** Full screen is a framed slide type (ADR 0047), no longer a class. The HTML is `<h2 class="visually-hidden">Title</h2>` and `<figure><img …><figcaption>…</figcaption></figure>` without a class; the scaffold marks the figure itself when rendering (`figure.fullscreen` is internal). The caption is optional.

**Why:** The slide consists only of the image: it fills the whole slide, the title is invisible, the caption sits fixed in the box. That is a kind of slide of its own like title slide and Statement and does not belong in the HTML as a class. The class `fullscreen` is dropped from the class catalog and from the hints for the agent; it sets the slide type with `slide_type_set`.

**Consequences:**

- Older slides with `<figure class="fullscreen">` become the slide type Full screen when opened; the class is dropped.
- In the layouts gallery Full screen is framed; only Blank is still free (ADR 0049).
- ADR 0027 (Full screen layout with a dialog for the image and text alternative) otherwise applies unchanged.
