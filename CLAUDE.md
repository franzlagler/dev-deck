# Dev Deck

Native macOS-App (SwiftUI, ab macOS 26), mit der Developer barrierefreie Präsentationen in HTML/CSS erstellen – manuell oder mit Claude als Agent, der über MCP aus Claude Desktop oder Claude Code auf das Deck zugreift.

Dieses Projekt wird vollständig mit KI entwickelt. Die folgenden Regeln sind verbindlich.

## Vor jeder Arbeit lesen

- `CONTEXT.md` – das Glossar. Begriffe exakt so verwenden, in Code, Tests, Commits, UI-Texten und Agent-Prompts. Unter `_Avoid_` gelistete Wörter nicht verwenden (z. B. nie „Template“, immer „Theme“).
- `docs/adr/` – getroffene Architekturentscheidungen. Nicht stillschweigend davon abweichen; wer eine ADR ändern will, fragt zuerst und legt eine neue ADR an, die die alte ersetzt.

Taucht ein neuer Fachbegriff auf oder wird ein bestehender unscharf, zuerst klären und `CONTEXT.md` aktualisieren, dann implementieren.

## Aufbau

- **Swift Package** (Fachlogik): Deck, Slide, Theme, Token-Schema, Regelwerk, Befunde, Agent-Tools, Export-Aufbereitung. Keine Abhängigkeit von SwiftUI, AppKit oder WebKit.
- **App-Hülle** (SwiftUI, `DocumentGroup`): Views, WKWebView-Rendering, Präsentieren, MCP-Anbindung.
- **Xcode-Projekt** wird von XcodeGen aus `project.yml` erzeugt und nie eingecheckt. Änderungen am Projekt nur in `project.yml`, nie in `.xcodeproj`.

## Befehle

```bash
swift test                 # Fachlogik testen
xcodegen generate          # Xcode-Projekt erzeugen
xcodebuild -scheme DevDeck build
```

## Debugging

- App-Logs lesen mit `/usr/bin/log show …` – in zsh ist `log` ein eingebauter Befehl und liefert nichts. Debug-Meldungen werden nicht gespeichert; für Diagnosen `notice` oder höher verwenden.
- Die App läuft in der Sandbox. WKWebView braucht dort ausgehende Verbindungen (`com.apple.security.network.client` in `project.yml`), sonst stürzt der WebKit-Prozess ab und die Vorschau bleibt schwarz.
- MCP-Anbindung (ADR 0005) von Hand testen: In den Einstellungen unter „Agent“ den Zugriff erlauben (standardmäßig aus), App starten, dann JSON-RPC-Zeilen per `printf … | ~/.devdeck/devdeck-mcp` (die App kopiert das Hilfsprogramm dorthin, ADR 0055) schicken. Port und Geheimnis stehen in `~/.devdeck/verbindung.json`; Log-Kategorie `MCP`.
- Im Hilfsprogramm nie einen normalen `Task` aus Top-Level-Code auf einen Semaphor warten lassen – Top-Level-Code läuft auf dem Main Actor (Deadlock). `Task.detached` verwenden.

## Arbeitsweise

- **Test zuerst.** Fachlogik entsteht im Red-Green-Refactor-Zyklus mit `swift test`. Keine Fachlogik ohne Test.
- **Vertikale Scheiben.** Jede Änderung liefert ein kleines, lauffähiges Stück Funktion durch alle Schichten, statt eine Schicht vollständig vorzubauen.
- **Kleine Commits** mit Nachricht in der Fachsprache des Glossars.
- **Zweisprachig (ADR 0013).** Neue Texte der Oberfläche bekommen eine englische Übersetzung im String Catalog, neue Meldungen und Namen der Fachlogik eine in `Core/Sources/Resources/en.lproj` (der Test „Englische Texte der Fachlogik“ prüft das). Texte im Deck selbst gehören in `Decktexte` und folgen der Sprache des Decks. Englische Begriffe stehen im Glossar.

## Barrierefreiheit – nicht verhandelbar

- Maßstab ist WCAG 2.1 AA (EN 301 549) für den **Inhalt** der Decks.
- Jede Regel des Regelwerks gilt für manuelle und Agent-Änderungen gleich. Für den Agent ist ein Befund der Stufe „Verstoß“ eine harte Sperre, für manuelle Änderungen eine Anzeige; „Hinweis“ (die App kann es nicht sicher beurteilen) sperrt nicht und warnt nicht, bleibt aber sichtbar (ADR 0031).
- Keine Abkürzung, die eine Regel abschwächt, umgeht oder abschaltet, um einen Test grün zu bekommen.
- Farben im HTML einer Slide kommen aus dem Theme, gestaltet wird über Klassen (ADR 0019); feste Farben sind ein Hinweis, kein Verstoß (Regel „Farben aus dem Theme“, ADR 0040). Einzige Ausnahme ist der Hintergrund einer Folie als eigene Eigenschaft: Dort sind freie Farben und Verläufe erlaubt, weil die App ihren Kontrast vollständig prüft (ADR 0012).
- Diagramme nie ohne Textalternative.
- Die App selbst muss mit VoiceOver und Tastatur bedienbar sein.

## Grenzen

- Das Repo liegt auf GitHub (`franzlagler/dev-deck`, privat, Lizenz siehe `LICENSE`). Gepusht wird nur auf ausdrücklichen Wunsch der Person, nie von allein. In Commits steht ausschließlich die GitHub-noreply-Adresse, keine andere Mailadresse.
- Keine Netzwerkzugriffe nach außen; die App ruft keine KI-API selbst auf. Einzige Ausnahme: Während des Präsentierens lauscht die App auf Wunsch im lokalen Netz für die Fernbedienung (ADR 0020) – sie verbindet sich nie selbst. Auf der Regelseite öffnen Links zum W3C nur auf Klick im Browser des Nutzers; die App selbst lädt nichts (ADR 0032). Der Agent kommt ausschließlich über die lokale MCP-Anbindung. Syntax-Highlighting ist gebündelt, Präsentieren funktioniert offline.
