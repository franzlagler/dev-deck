---
status: superseded by 0018
---

# Schriftgrößen als Typo-Skala aus Grundgröße und Verhältnis

Ein Theme legt Schriftgrößen nicht mehr einzeln fest, sondern über eine Typo-Skala wie in Design-Systemen: eine **Grundgröße** (`--size-base`, in Folienpixeln, Standard 40 px, mindestens 24 px) und ein **Verhältnis** (`--size-scale`, Auswahl 1,2 Minor Third · 1,25 Major Third · 1,333 Perfect Fourth · 1,5 Perfect Fifth; Standard 1,333). Daraus abgeleitet: Text = Grundgröße, Überschrift 3. Ebene = × Verhältnis, 2. Ebene = × Verhältnis², Folientitel = × Verhältnis³. Ändert man die Grundgröße, wächst alles mit. Die abgeleiteten Größen stehen weiter als `--size-text`, `--size-h3`, `--size-h2` und `--size-h1` im CSS, sodass Slides und Gestaltung sie unverändert nutzen.

Die Grundgröße gilt in Folienpixeln statt der im Web üblichen 16 px: Eine 1920 px breite Folie wird aus Metern Entfernung gelesen; 16 px wären dort Fußnotengröße, übliche Grundschrift auf Folien liegt bei 32–44 px.

Was relativ zu Größen der Skala gesetzt wird (Titelgrößen der Vorlagen, Untertitel, Dachzeile, verschachtelte Listen), hat immer eine Untergrenze: nie kleiner als 24 px bzw. als die Grundgröße. Weil das Verhältnis größer als 1 ist, liegen alle Überschriften über der Grundgröße; die Mindestgröße bleibt damit direkt an der Grundgröße prüfbar.

Die bisherigen Einzeltokens `--size-text`, `--size-h1`, `--size-h2` und `--size-h3` entfallen als Einstellung. Bestehende Themes werden beim Laden umgerechnet: Grundgröße = bisherige Textgröße, Verhältnis = das nächstgelegene zu (Folientitel / Text)^(1/3). Verworfen: beide Modelle nebeneinander („Eigene Größen“) – zwei Modelle wären schwerer zu verstehen, und Themes im Einzelmodus wüchsen nicht mit.

## Consequences

Überschriften bestehender Themes verschieben sich um einige Pixel; das Standard-Theme bekommt Folientitel von 95 statt 88 px. Eine einzelne Überschriftenebene lässt sich nicht mehr unabhängig einstellen.
