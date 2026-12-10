---
status: accepted
---

# HTML einrücken: nur der Leerraum am Zeilenanfang

Ergänzt die Einrückung im HTML-Editor (zwei Leerzeichen je Ebene).

Ein Knopf oben rechts im HTML-Feld (auch ⌃⌘I) rückt das HTML der Folie nach seiner Verschachtelung ein. **Er ändert nur den Leerraum am Zeilenanfang:** Zeilen werden nicht umbrochen oder zusammengefügt, nichts wird ergänzt, repariert oder umgeschrieben. Das ist bewusst eng gehalten, denn Leerraum ist in HTML an manchen Stellen Inhalt.

In `<pre>`, `<style>`, `<script>`, `<textarea>`, in Kommentaren und in Tags über mehrere Zeilen bleibt alles, wie es ist, damit Code-Blöcke und `data-schritte` (Zeilen im Code) unverändert bleiben. Offene `<li>`, `<dt>`, `<dd>`, `<td>`, `<th>`, `<tr>` und `<option>` schließen sich beim nächsten Tag gleicher Art. Das Ergebnis ist wiederholbar: Nochmal einrücken ändert nichts. Der Text wird als eine Bearbeitung ersetzt, Undo macht sie in einem Schritt rückgängig. Reparieren oder „Aufräumen“ von Fehlern (z. B. `<br><br>` zu `<p>`) ist ausdrücklich nicht Teil davon.
