# 0068 – Neue Präsentation beginnt mit der Theme-Auswahl

Status: angenommen.

## Entscheidung

Startet Dev Deck ohne offenes Deck, zeigt die App statt des Öffnen-Dialogs das Fenster „Neue Präsentation“: alle Themes der Bibliothek als Karten mit derselben Vorschau wie in der Theme-Bibliothek. Ein Klick legt ein neues Deck mit diesem Theme an. „Öffnen …“ und „Abbrechen“ stehen im Fenster. Dasselbe Fenster öffnet Datei ▸ Neu … (⌘N). „Öffnen …“ (⌘O) und „Benutzte Präsentationen“ stehen als eigene Menüeinträge daneben.

Das Theme aus den Einstellungen („Neue Decks“) gilt nur noch, wenn ein neues Deck ohne Auswahl entsteht.

## Warum

Das Theme prägt ein Deck von der ersten Folie an. Wer es erst später im Deck wählt, sieht zuerst ein Deck, das er so nicht wollte. Der Öffnen-Dialog am Start zeigt dagegen nur Dateien.

## Umsetzung und Grenzen

- `DocumentGroupLaunchScene` gibt es unter macOS nicht, deshalb ein eigenes `Window` als erste Szene und `applicationShouldOpenUntitledFile` mit „false“.
- Eine Unterklasse von `NSDocumentController` stürzt beim Start ab, weil SwiftUI seinen eigenen Controller anlegt. Auch ein Zugriff auf `NSDocumentController.shared` beim Aufbau der Menüs tut das. Menüeinträge greifen deshalb erst nach dem Start darauf zu.
- Das gewählte Theme gibt die Auswahl über eine kleine Variable (`GewaehltesTheme`) an `DeckDocument.neuesDeck()` weiter und wird einmal verbraucht.
