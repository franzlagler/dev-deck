---
status: accepted
---

# XcodeGen-Projekt mit Fachlogik in einem Swift Package

Die gesamte Fachlogik (Deck, Regelwerk, Theme, Agent-Tools) liegt in einem Swift Package, das per `swift test` ohne Xcode-GUI getestet wird; die App selbst ist nur eine dünne SwiftUI-Hülle. Das Xcode-Projekt wird von XcodeGen aus `project.yml` erzeugt und nicht eingecheckt. Grund: Die App entsteht vollständig mit KI, und `project.pbxproj` ist für eine KI fehleranfällig zu bearbeiten, während YAML und ein Kommandozeilen-Testlauf einen selbstständigen Red-Green-Zyklus erlauben.

## Consequences

Nach dem Klonen muss `xcodegen generate` laufen, bevor die App in Xcode geöffnet werden kann. Fachlogik darf nicht von SwiftUI oder WebKit abhängen, sonst ist sie nicht mehr per `swift test` prüfbar.
