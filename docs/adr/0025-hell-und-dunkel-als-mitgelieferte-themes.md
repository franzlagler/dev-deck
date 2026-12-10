---
status: accepted
---

# Hell und Dunkel als mitgelieferte Themes

Die App bringt zwei feste Themes als Paar mit: **Hell** und **Dunkel** (englisch „Light“ und „Dark“). Beide folgen dem Stil eines Code-Editors wie Xcode: SF Pro und SF Mono, Titel unten links, Section mit `// Teil 2` in der Code-Schrift, Agenda mit `//`, Kästen und Code-Blöcke mit feinem 2-px-Rahmen, Systemblau als Akzent und Syntaxfarben wie in den Standardschemata eines Editors. Hell und Dunkel unterscheiden sich nur in den Farben; ihre Gestaltungsoptionen sind gleich, damit ein Deck ohne Überraschung umschalten kann. Es ist ein Stil, kein Nachbau – der Name nennt keine Marke.

Hell ersetzt „Standard“, Dunkel ersetzt „Editor“. Die Kennungen bleiben (`standard`, `editor`), damit Decks ihr Theme wiederfinden; beide stehen in Version 2, sodass Decks mit einer älteren Kopie das neue Aussehen als Update angeboten bekommen statt ungefragt umgestellt zu werden. „Editor“ kollidierte zudem mit dem Theme-Editor der App.

Die Werte stehen ausdrücklich in den Themes. Die Standardwerte des Token-Schemas bleiben unverändert: Eigene Themes und Deck-Kopien, die auf ihnen aufbauen, sehen weiter aus wie bisher.

Callouts bekommen einen wählbaren Stil (Token „Callout-Stil“): **Streifen** links wie bisher (Standard) oder **Rahmen**, eine feine Linie rundum in der Variantenfarbe. Hell und Dunkel nutzen den Rahmen.

## Consequences

Die Namen der festen Themes werden in der Oberfläche übersetzt. Jede Farbe von Hell und Dunkel muss die Kontrastprüfung bestehen (Test „Mitgelieferte Themes“). Verworfen: den Look über die Standardwerte des Schemas zu ändern – das hätte jedes Deck beim Öffnen umgestellt.
