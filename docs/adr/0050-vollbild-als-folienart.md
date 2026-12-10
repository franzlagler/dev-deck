# 0050 – Vollbild as a Folienart

**Decision:** Vollbild (full image) is a framed Folienart (slide type; ADR 0047), no longer a class. The HTML is `<h2 class="visually-hidden">Titel</h2>` and `<figure><img …><figcaption>…</figcaption></figure>` without a class; the scaffold marks the figure itself when rendering (`figure.fullscreen` is internal). The caption is optional.

**Why:** The slide consists only of the image: it fills the whole slide, the title is invisible, the caption sits fixed in the box. That is a kind of slide of its own like Titelfolie and Statement and does not belong in the HTML as a class. The class `fullscreen` is dropped from the class catalog and from the hints for the agent; it sets the Folienart with `folienart_setzen`.

**Consequences:**

- Older slides with `<figure class="fullscreen">` become the Folienart Vollbild when opened; the class is dropped.
- In the Vorlagen gallery Vollbild is framed; only Leer is still free (ADR 0049).
- ADR 0027 (Vollbild Vorlage with a dialog for the image and text alternative) otherwise applies unchanged.
