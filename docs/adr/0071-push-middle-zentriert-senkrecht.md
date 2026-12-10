# 0071 – `push-middle` centers vertically

Status: accepted. Supplements ADR 0016.

## Decision

The class `push-middle` puts an element in the vertical middle of the space below the title. It is a modifier like `push-bottom`: only the look, the reading order stays. Technique: the area (slide or column) becomes a column (`display: flex; flex-direction: column`), and the element gets `margin-block: auto`.

Anyone who wants to center several elements together wraps them in a `<div class="push-middle">`.

`push-center` stays horizontal. Its description in the class reference now says "horizontal" explicitly.

## Why

Slides with little content (a flow with one sentence) left the lower half empty. `push-bottom` pushes down, but a class for the middle was missing. Extending `push-center` would have changed the behavior of existing decks.
