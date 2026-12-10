---
status: accepted
---

# Untertitel ohne Klasse

Ersetzt in ADR 0016 die Klasse `subtitle` im Klassensystem.

**Was:** Ein Untertitel ergibt sich aus der Struktur, wie im HTML-Standard vorgesehen: Ein Absatz nach dem Folientitel in derselben `<hgroup>` ist der Untertitel – `<hgroup><h1>Titel</h1><p>Untertitel</p></hgroup>`. Das Gerüst gestaltet ihn über den Selektor `hgroup > h1 ~ p`; Farbe und Größe legt wie bisher die Gestaltung fest. Ein Absatz vor dem Titel in der Gruppe bleibt unberührt.

**Warum:** Die Klasse wiederholte nur, was das Markup schon sagt. Ohne sie kann sie niemand vergessen – weder von Hand noch der Agent –, und das Klassensystem wird um einen Eintrag kleiner.

## Consequences

Vorlagen, Agent-Vorgaben und Klassen-Vorschläge kennen `subtitle` nicht mehr. Beim Öffnen eines Decks entfernt die App die Klasse aus bestehenden Slides; ein leeres `class`-Attribut fällt dabei weg.
