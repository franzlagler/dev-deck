---
status: accepted
---

# Lesbarkeit auf Bildern als eine Wahl, Prüfung nur als Hinweis

Ergänzt ADR 0029. Ersetzt darin den Satz, die App „prüfe den Text gegen das Bild“ und melde einen Befund mit konkretem Kontrastwert, durch einen Hinweis zur eigenen Prüfung.

**Eine Wahl statt drei Einstellungen.** Im Inspektor einer Folie mit Hintergrundbild steht „Lesbarkeit“ als eine Auswahl aus Kacheln: *Abgeschwächt*, *Hell auf Bild*, *Dunkel auf Bild* und – nur auf Titelfolie, Section und Statement – *Im Kasten*. Gespeichert wird nichts Neues: Die Wahl liegt auf „Bild abschwächen“, „Textfarbe auf Bild“ und der Klasse `box` (ADR 0029). Was dem Theme entspricht, bleibt leer, damit die Folie dem Theme weiter folgt. Weicht die Folie ab, zeigt der Inspektor das und bietet das Zurücksetzen an.

**Automatisch** ist keine Kachel mehr; es bleibt als Vorgabe im Theme und wird auf der Folie auf die errechnete helle oder dunkle Farbe abgebildet. Die Wahl trifft die Farbe, die auf dem größeren Teil des Bildes im Textbereich lesbar ist (Anteil der Fläche mit mindestens 4,5 : 1); nur bei Gleichstand entscheidet der schlechteste Punkt.

**Die Prüfung gibt nichts mehr vor.** Die App kennt nicht, wo der Text auf der Folie genau steht; sie schätzt den Bereich aus Ausrichtung und Lage der Vorlage. Ein Befund (Regel 16) behauptet deshalb keinen Messwert und nicht, der Text sei unlesbar: Er sagt, dass das Bild sehr unterschiedlich hell ist, und bittet, selbst zu prüfen. Auf dem unveränderten Bild steht stets der Hinweis „Prüfe selbst, ob der Text auf dem Bild gut lesbar ist.“; zugesichert wird Lesbarkeit nur beim Abschwächen.

Verworfen: die tatsächlichen Textpositionen aus dem gerenderten Layout messen. Das wäre die einzige zuverlässige Prüfung, erforderte aber Layoutdaten im Regelwerk (der Core kennt kein WebKit), eine Neumessung bei jeder Änderung und machte den Weg des Agents asynchron.

## Consequences

Folien, die vor dieser Entscheidung „Abschwächen: aus“ mit „Textfarbe: wie im Theme“ hatten, zeigen die Kachel der errechneten Farbe. Die Meldung der Regel 16 enthält keinen Kontrastwert mehr.
