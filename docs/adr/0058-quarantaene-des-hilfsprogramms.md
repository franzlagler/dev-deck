# 0058 – Quarantäne des Hilfsprogramms

**Entscheidung:** Die App erkennt, wenn die Kopie `~/.devdeck/devdeck-mcp` die Markierung `com.apple.quarantine` trägt (Zustand „gesperrt“), und führt in den Einstellungen in Schritten durch die Einrichtung: Hilfsprogramm bereit, Freigeben (fertiger `xattr`-Befehl zum Kopieren), Mit Claude verbinden. Der letzte Schritt ist ausgegraut, solange die Datei gesperrt ist. „Zurücksetzen“ löscht `~/.devdeck` und installiert neu. Die Ansicht aktualisiert sich, wenn die App wieder aktiv wird.

**Warum:** Die Sandbox markiert jede Datei, die die App schreibt; macOS startet das Hilfsprogramm dann nicht („Operation not permitted“), Claude meldet nur „Server disconnected“.

**Verworfen:** Die App entfernt die Markierung selbst (`removexattr` schlägt in der Sandbox mit EPERM fehl). `LSFileQuarantineEnabled = false` in der Info.plist (geprüft: Die Datei wird trotzdem markiert).

**Folgen:** Nach jeder Neuinstallation und jedem Update der Kopie braucht es den Freigabebefehl einmal, bis das Hilfsprogramm signiert und notarisiert ausgeliefert wird; dann entfällt der Schritt.
