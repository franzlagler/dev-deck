# 0060 – Mitgelieferte Themes im Entwicklermodus ändern

**Entscheidung:** Ergänzt ADR 0025. Die mitgelieferten Themes (Hell, Dunkel, Papier, Terminal, Studio, Weich) bleiben für Nutzer gesperrt. Wer sie feinabstimmen will, schaltet den Entwicklermodus ein (`defaults write com.example.devdeck themesEntsperrt -bool YES`, versteckt, nicht in den Einstellungen). Dann sind sie im Theme-Editor änderbar, mit einer orangen Leiste „Änderungen kopieren“ und „Auf Original zurücksetzen“.

Gespeichert wird nur der **Unterschied zum Original** (Werte, entfernte Werte, Gestaltungsoptionen, Hintergründe) in den Einstellungen (`themeAenderungen`). Er liegt über den Werten im Quelltext und gilt für alle Ansichten, auch wenn der Modus wieder aus ist: Das Theme ist dann wieder gesperrt, hat aber die neuen Werte. Jede Änderung hebt die Version des Themes, damit Decks mit einer Kopie das Update angeboten bekommen.

**Warum:** Die festen Themes stehen im Quelltext, ihre Werte lassen sich nur dort ändern. Zum Abstimmen von Farben und Gestaltung ist ein Wechsel zwischen Editor und Quelltext zu langsam. Der Unterschied statt einer vollen Kopie hält die Änderung klein und übertragbar.

**Folgen:** „Änderungen kopieren“ liefert die geänderten Tokens als Text; daraus wird der Quelltext angepasst (Versionssprung, Test „Mitgelieferte Themes“), danach „Auf Original zurücksetzen“. Verworfen: die Themes für alle entsperren (Nutzer verlören die feste Gestalt) und eine vollständige Kopie je Theme (zu groß, unübersichtlich).
