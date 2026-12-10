# 0040 – Verstoß nur bei Messbarem, sonst Hinweis

**Entscheidung:** Ein Befund ist nur dann ein **Verstoß**, wenn die App den Fehler eindeutig messen oder feststellen kann und er Menschen mit Screenreader oder Sehbehinderung trifft. Alles andere ist ein **Hinweis** (ADR 0039). Ein Hinweis sperrt den Agenten nicht und warnt nicht vor Präsentieren und Export (ADR 0031). Eine Sperre, die sich von Hand umgehen lässt, schützt sonst nur vor dem Agenten, nicht vor dem Fehler.

**Verstoß:** Folientitel (kein oder leerer Titel), Textalternativen, Sprache, Tabellenköpfe, leere Überschriften (`<h3>` bis `<h6>`), Kontrast im Theme, einfarbiger Hintergrund ohne ausreichenden Kontrast, ungültige Hintergrundfarbe, `<marquee>` und `<blink>`.

**Hinweis:** mehrere `<h2>` in einer Folie, Überschriftenebenen (übersprungene Ebene, `<h1>` in der Folie; Prüfer können das als Verstoß gegen 1.3.1 werten, WCAG führt es aber nicht als Fehler), Absätze und Listen, leere Absätze, Lesereihenfolge, Gute Alternativtexte, Videos, Linktexte, Text auf Bild, Hintergrund mit Verlauf oder Bild im HTML, feste Farben, Bewegung, Bausteine und Folienart.

**Neu getrennt:** „Leere Elemente“ teilt sich in „Leere Überschriften“ (Verstoß, Kennung `leere-ueberschriften`) und „Leere Absätze“ (Hinweis, Kennung `leere-elemente`).

**Feste Farben:** Eine feste Farbe (#…, rgb(), Farbname, color-mix) im `style`-Attribut, in einem `<style>`-Block oder in Inline-SVG ist ein Hinweis, nie ein Verstoß. Das ersetzt die Härte aus ADR 0019. Farben kommen bevorzugt aus dem Theme, weil die App nur dort den Kontrast sichert. Der Agent vermeidet feste Farben und sagt dem Nutzer am Ende, wo er eine verwendet hat.

**Bewegung:** `animation`, `transition` oder `@keyframes` in einer Folie ergeben immer einen Hinweis, auch wenn `prefers-reduced-motion` dasteht, denn beim Vortrag gilt die Einstellung des Vortragenden, nicht die des Publikums. Der Hinweis nennt die Regeln: nichts länger als 5 Sekunden von selbst, nichts blitzt öfter als dreimal pro Sekunde, nichts nur in der Bewegung. Der HTML-Export schaltet Bewegung bei „Bewegung reduzieren“ des Systems automatisch ab (`@media (prefers-reduced-motion: reduce)` in `stil.css`). Die Regel steht nicht auf der Regelseite (ADR 0038), bis es ein Konzept für Folienanimation gibt.
