# 0064 – Die Fernbedienung beendet den Vortrag

Status: angenommen. Ergänzt ADR 0020.

## Kontext

Die Seite der Fernbedienung konnte nur weiter und zurück. Auf der letzten Folie blieb „weiter“ stehen, und beendet wurde der Vortrag nur mit Esc am Mac. Wer mit dem iPhone vor dem Publikum steht, braucht das Ende in der Hand.

## Entscheidung

- Neuer Befehl `beenden` (nur per POST und mit Token, wie `weiter` und `zurueck`).
- Ein kleiner Knopf „Vortrag beenden“ ist immer da; auf der letzten Folie wird zusätzlich die große Taste zum Beenden.
- Beides öffnet einen Drawer von unten mit Countdown (6 Sekunden). Nach Ablauf schickt das Handy den Befehl, „Abbrechen“ hält ihn auf und hat den Fokus, „Jetzt beenden“ gilt sofort. Statt eines Dialogs, der die Hand bindet, und statt zweimal Tippen, das nach einem Versehen nichts anzeigt.
- Barrierefrei: VoiceOver hört beim Öffnen einmal, was passiert; das Steuerfeld dahinter ist gesperrt; bei „Reduzierte Bewegung“ gibt es keine Animation.
- Der Server antwortet zuerst und beendet dann, weil das Beenden alle Verbindungen schließt.
- Die Zurück-Taste ist auf der ersten Folie gesperrt.

## Folgen

Ein Versehen beendet den Vortrag nach 6 Sekunden, wenn niemand abbricht. Das nehmen wir in Kauf, der Countdown ist groß und deutlich.
