---
status: accepted
---

# Rules page with WCAG links in the browser

Supplements ADR 0031. Touches the boundary "no network access to the outside" from CLAUDE.md.

The app shows all rules of the `Regelwerk` (rule set) on a page of their own (Help ▸ Regeln, also from the "Befunde" tab): title, what is checked, how to fix a `Befund`, and which WCAG 2.1 criteria stand behind it. The content lives in the domain logic (`RegelID.info`), is bilingual and available offline.

Each criterion links to the W3C's explanation (`https://www.w3.org/WAI/WCAG21/Understanding/…`). The link opens **only on click in the user's default browser**. The app itself loads nothing, embeds nothing and connects to nothing; it opens no page on its own. All links go to `www.w3.org` over https; a test checks this.

This is not an exception to the rule that the app does not go online, but a hand-off to the browser. Because CLAUDE.md words the boundary narrowly, it is stated there explicitly.

Rules that the app prescribes itself and that trace back to no WCAG criterion (today the `Folienart`) show this openly instead of inventing a criterion.
