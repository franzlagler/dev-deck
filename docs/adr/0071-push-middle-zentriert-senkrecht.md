# 0071 – `push-middle` zentriert senkrecht

Status: angenommen. Ergänzt ADR 0016.

## Entscheidung

Die Klasse `push-middle` setzt ein Element in die senkrechte Mitte des Raums unter dem Titel. Sie ist ein Modifikator wie `push-bottom`: nur die Optik, die Lesereihenfolge bleibt. Technik: Der Bereich (Folie oder Spalte) wird zur Spalte (`display: flex; flex-direction: column`), das Element bekommt `margin-block: auto`.

Wer mehrere Elemente gemeinsam zentrieren will, packt sie in ein `<div class="push-middle">`.

`push-center` bleibt waagerecht. Seine Beschreibung in der Klassen-Referenz sagt jetzt ausdrücklich „waagerecht“.

## Warum

Folien mit wenig Inhalt (ein Ablauf mit einem Satz) ließen die untere Hälfte leer. `push-bottom` schiebt nach unten, eine Klasse für die Mitte fehlte. `push-center` auszuweiten hätte das Verhalten bestehender Decks geändert.
