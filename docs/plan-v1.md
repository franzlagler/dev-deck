# Plan Version 1

_Historischer Plan aus der Zeit als „Access Deck“; Dateiendung, Hilfsprogramm und Bundle-ID heißen heute anders (ADR 0017, 0063)._

Version 1 entsteht in vertikalen Scheiben. Jede Scheibe liefert ein kleines, in der App vorführbares Stück Funktion durch alle Schichten (Package, App-Hülle, Tests) und wird erst begonnen, wenn die vorherige fertig ist. Begriffe siehe `CONTEXT.md`.

## Regelwerk-Nummerierung

> Nummern wie bei der Planung; seit ADR 0033 sind sie lückenlos (9→8, 10→9, 12→10, 13→11, 15→12, 16→13).

| # | Regel | ab Scheibe |
|---|---|---|
| 1 | Jede Slide hat genau einen Folientitel; ohne sichtbaren Titel als `<h1 class="visually-hidden">` | 0 |
| 2 | Überschriften überspringen keine Ebene | 2 |
| 3 | Jedes Bild hat ein `alt` – eine Textalternative oder `alt=""` für rein dekorative Bilder (kein `role` nötig) | 2 |
| 4 | Kontrast der Theme-Tokens (Text ≥ 4.5:1, großer Text ≥ 3:1) | 5 |
| 5 | Das Deck hat eine Sprache | 2 |
| 6 | Links haben einen sprechenden Text | 2 |
| 7 | Tabellen haben Kopfzellen | 2 |
| 8 | ~~Code ist Text, kein Bild von Code~~ – nicht eindeutig prüfbar, daher keine Regel, sondern feste Vorgabe im System-Prompt des Agents | 4 |
| 9 | Animationen respektieren reduzierte Bewegung | 2 |
| 10 | Slide-Farben stammen nur aus Tokens | 5 |
| 11 | ~~Jedes Diagramm hat eine Textalternative~~ – entfällt: Statt Mermaid-Diagrammen gibt es Bausteine, die Text bleiben | – |
| 12 | Hintergrund: kein `<img class="background">` im HTML; bei Farbe und Verlauf reicht eine Schriftfarbengruppe des Themes an jeder Stelle (ADR 0012). Hintergrundbilder auf allen Folienarten, Kontrast über Kasten oder Schleier (ADR 0015) | 16, 24, 27 |
| 13 | Videos: immer `controls`; `autoplay` nur mit `muted`; mit Ton Untertitel (`<track kind="captions">`) und Angabe zur Audiodeskription (`data-audio-description`); ohne Ton eine Beschreibung (ADR 0014) | 17 |
| 14 | Getönte Hinweise (`callout info/success/warning/error`) beginnen mit einer sichtbaren Bezeichnung (`<strong>` oder Überschrift) – die Farbe allein reicht nicht (WCAG 1.4.1) | 28 |
| 15 | Die Folienart (Titelfolie, Section, Statement) ist eine Eigenschaft der Folie; die Klassen `title-slide`, `section`, `statement` stehen nicht im HTML (ADR 0016) | 29 |

## Scheiben

### 0 – Durchstich ✅
Ein `.accessdeck` (heute `.devdeck`, ADR 0017) mit Manifest und einer Slide öffnen, die Slide gerendert anzeigen, Regel 1 prüfen und einen Befund anzeigen.
- Swift Package, XcodeGen-Projekt, `DocumentGroup`, WKWebView-Vorschau
- Regelwerk-Grundgerüst mit genau einer Regel
- **Fertig, wenn:** Eine Slide ohne Folientitel zeigt einen Befund; mit Folientitel verschwindet er.

### 1 – Slides bearbeiten ✅
Folienübersicht, Slide anlegen, löschen, umsortieren; HTML einer Slide manuell bearbeiten mit Live-Vorschau; Undo.
- **Fertig, wenn:** Ein Deck lässt sich vollständig von Hand erstellen, speichern und wieder öffnen.

### 2 – Regelwerk ✅
Regeln 2, 3, 5, 6, 7, 9; Befunde an der Slide und in der Folienübersicht markiert, Deck-Befunde (z. B. Regel 5) oberhalb der Folienübersicht.
- **Fertig, wenn:** Jede Regel hat Tests für Verstoß und Nicht-Verstoß, und Befunde aktualisieren sich beim Tippen.

### 3 – Medien ✅
Ordner für Medien im Deck-Package; Bilder per Drag & Drop oder Dialog ins Deck kopieren; Slides verweisen relativ darauf; die Vorschau löst diese Verweise auf; Verweise auf fehlende Medien werden gemeldet.
- **Fertig, wenn:** Ein ins Deck gezogenes Bild erscheint in der Vorschau, und das Deck zeigt es auch auf einem anderen Rechner.

### 4 – Agent über MCP ✅
Access Deck bietet die Agent-Werkzeuge als MCP-Server an; Claude Desktop und Claude Code starten dafür das Hilfsprogramm `accessdeck-mcp`, das über eine lokale, per Geheimnis geschützte Verbindung mit der App spricht (ADR 0005). Anweisungen an den Agent mit fester Vorgabe „Code immer als Code-Block, nie als Bild“ (ersetzt Regel 8) und ein Werkzeug für den aktuellen Kontext (ausgewählte Slide, Befunde). Agent-Tools: Slides lesen, anlegen, per Textstelle ersetzen, komplett schreiben, umsortieren und löschen; Deck-Sprache ändern; Medien und Befunde lesen (Medien entfernen darf er nicht). Schreibsperre bei Befunden und Verweisfehlern mit Selbstkorrektur; Schreibkonflikte statt Deck-Sperre, kein eigenes Undo (ADR 0002). Der Agent wirkt auf das aktive Deck.
- **Fertig, wenn:** In Claude Desktop und Claude Code erzeugt „Erstelle eine Slide über X“ eine befundfreie Slide im offenen Deck, und eine gleichzeitige Änderung des Nutzers an derselben Slide geht nicht verloren.

### 5 – Theme ✅
Festes, erweiterbares Token-Schema mit Standardwerten (Tabelle im Core: 8 Farben, 3 Schriften, 4 Schriftgrößen, 3 Abstände, 2 Radien); jedes Deck hat ein Theme (neu: „Standard“); Theme-Editor mit Live-Kontrast; Mindestschriftgröße 24px als Eingabegrenze im Editor (kein Befund); Regel 4 (Kontrast der Token-Paare) und Regel 10 (Farben nur aus Tokens). Agent-Tool zum Lesen des Themes.
- **Fertig, wenn:** Ein Theme mit zu geringem Kontrast wird als Befund gemeldet, und eine Slide mit fester Farbe ebenso.

### 6 – Theme-Bibliothek ✅
App-weite Theme-Bibliothek unter Einstellungen → Themes (auch Format → Themes verwalten …): Liste mit Neu, Duplizieren, Umbenennen, Löschen; Editor mit Musterfolie und Kontrastübersicht; „Standard“ fest und unveränderlich. Das Deck wählt über eine Theme-Galerie (Vorschaukarten mit Namen) in der Werkzeugleiste und trägt eine unveränderte Theme-Kopie mit Herkunft (Kennung, Version); ein Hinweisbalken im Deck-Fenster meldet Theme-Update, fremdes Theme und Kontrastprobleme; fremde oder gelöschte Themes lassen sich in die Bibliothek übernehmen. Kein Theme-Editor und keine Theme-Zeile im Deck.
- **Fertig, wenn:** Ein geändertes Bibliotheks-Theme verändert ein bestehendes Deck erst nach dem Theme-Update.

### 7 – Code-Blöcke ✅
Syntaxhervorhebung mit gebündeltem highlight.js über JavaScriptCore im Core (JavaScript im WebView bleibt aus); die Slide enthält nur `<pre><code class="language-…">` mit reinem Code, gefärbt wird beim Anzeigen. Fünf Syntax-Tokens (keyword, string, number, function, comment) mit 4.5 : 1 auf `--color-surface`, Kommentare zusätzlich kursiv. Dialog „Code-Block einfügen“ (Sprache wählen, Code unverändert einfügen, wird maskiert). HTML-Editor wird ein natives Textfeld mit Syntaxhervorhebung in eigenen, Xcode-artigen Farben für hell und dunkel, unabhängig vom Deck-Theme.
- **Fertig, wenn:** Code-Blöcke erscheinen hervorgehoben in Theme-Farben und bleiben für Screenreader lesbarer Text, und das HTML im Editor ist eingefärbt.

### 7b – HTML-Vervollständigung ⏸ zurückgestellt
In der ersten Umsetzung zu fehleranfällig und vorerst nicht Teil von Version 1. Der Stand liegt im Git-Stash „Scheibe 7b HTML-Vervollständigung“.

Vorschläge im HTML-Editor: Elemente nach `<`, Attribute im Tag, automatisch schließende Tags, Werte für `class` (Layout-, Gestaltungs- und Sprach-Klassen) und `src` (Medien des Decks). Vorschläge liefern barrierefreies HTML gleich mit (z. B. `img` mit `alt`, `table` mit `<th>`).
- **Fertig, wenn:** Ein Bild, eine Tabelle und ein Code-Block lassen sich per Vervollständigung befundfrei einfügen, vollständig per Tastatur.

### 8 – Code-Hervorhebung ✅
Schritte per `data-steps="2 | 3-5 | 7, 9"` am Code-Block; Dialog „Code-Block einfügen“ mit Zeilenliste und „Auswahl als Schritt“ (nur neue Blöcke). Hervorgehobene Zeilen mit Akzentbalken und fetter Schrift, andere Zeilen werden nicht gedimmt (Kontrast). Vorschau mit Schrittleiste (⌥⌘← / ⌥⌘→) und Ansage für VoiceOver; Schrittfehler als Hinweis, sperren Agent-Änderungen.
- **Fertig, wenn:** Ein Code-Block mit Schritten lässt sich in der Vorschau durchklicken, und die Ansage ist mit VoiceOver hörbar.

### 9 – Bausteine ✅
Grafische Darstellung von Listen über Klassen (Listen-Prinzip wie SmartArt): Ablauf (`flow`, waagrecht oder `vertical`, Kästen mit Pfeilen), Gruppe (`group`, Kästen ohne Pfeile), Hierarchie (`hierarchy`, verschachtelte Liste als Baum) und Kasten (`box`); `accent` hebt einen Eintrag hervor. `ol` und `ul` sehen gleich aus. Farben aus bestehenden Tokens, Pfeile für Screenreader stumm, Listen behalten ihre Ansage (`role="list"`). Zyklus und Zeitleiste später. Mermaid-Diagramme wurden verworfen, der Stand ist gelöscht.
- **Fertig, wenn:** Ein Ablauf aus einer nummerierten Liste erscheint als Kästen mit Pfeilen, eine verschachtelte Liste als Baum, und VoiceOver liest beides als Liste ohne Pfeile vor.

### 10 – Präsentieren ✅
Speaker Notes als eigene Datei pro Slide (`<id>.notizen.md`), Reiter „Notizen“ im Editor, Agent-Werkzeuge `notizen_lesen`/`notizen_schreiben`. Präsentieren (⌥⌘P) ab der ausgewählten Slide: zwei Bildschirme mit Publikums- und Presenter-Ansicht (S tauscht), ein Bildschirm mit P zum Umschalten. Tasten: → / Leertaste / Bild ↓ weiter (erst Code-Schritte), ← / Bild ↑ zurück, Pos1/Ende, Zahl + Enter, B schwarz, Esc. Ansage jedes Wechsels für VoiceOver; Warnung vor dem Start bei offenen Befunden, Verweis- oder Schrittfehlern.
- **Fertig, wenn:** Ein Deck lässt sich per Tastatur vollständig vorführen.

### 11 – HTML-Export ✅
Ordner mit `index.html`, `stil.css` (Theme-Werte in `:root`), `steuerung.js` und `medien/`; Export per ⇧⌘E mit Warnung bei offenen Problemen. Beim Öffnen Lesemodus (alle Folien untereinander, Notizen darunter, ohne JavaScript voll nutzbar), mit F oder Knopf Vortragsmodus (eine Folie, Code-Schritte, N für Notizen, Esc zurück). Code-Farben eingebacken, Ansagen über eine Live-Region, Folien-Anker `#folie-3`.
- **Fertig, wenn:** Der Export läuft offline im Browser und ist mit VoiceOver durchgängig bedienbar.

### 12 – Visueller Export ✅
PDF, als nicht barrierefrei gekennzeichnet; Textfassung als einzelne HTML-Datei ohne Gestaltung, standardmäßig beigelegt und abwählbar (ADR 0008); Warnung bei offenen Befunden. Im Export-Dialog: „Eine Seite pro Folie“ (Standard) oder „Eine Seite pro Schritt“; „Speaker Notes einschließen“ (standardmäßig aus) gilt für PDF und Textfassung gemeinsam. Seiten ohne Notizen im Folienformat 16:9, randlos; mit Notizen A4 hochkant, Folie oben, Notizen darunter, lange Notizen laufen auf Folgeseiten weiter. Mit Textfassung entsteht ein Ordner „<Titel> – PDF“ mit „<Titel>.pdf“ und „<Titel> – Textfassung.html“; ohne sie nur die PDF-Datei.
- **Fertig, wenn:** Das PDF zeigt jede Slide als eigene Seite, und die beigelegte Textfassung enthält alle Folientitel, Inhalte und Textalternativen – Speaker Notes genau dann, wenn sie auch im PDF stehen.

### 13 – Vorlagen ✅
Neue Slides entstehen nur noch aus einer Vorlage: Der Plus-Knopf (⌥⌘N) zeigt eine Galerie mit Vorschauen im aktuellen Theme – Titelfolie, Agenda, Section, Titel + Inhalt, Zwei Spalten, Statement, Vollbild und Leer (ADR 0037). Für Leer, Titel + Inhalt und Zwei Spalten schaltet „Titel sichtbar“ zwischen sichtbarem und unsichtbarem Folientitel (`visually-hidden`). Leer enthält nur den Folientitel. Layouts füllen die Höhe unter dem Titel; Statement zeigt die Aussage als Folientitel groß und mittig; Section steht auf der Akzentfarbe; Agenda übernimmt beim Einfügen die Titel vorhandener Section-Slides.
- **Fertig, wenn:** Jede Vorlage erzeugt eine Slide ohne Befunde, und die Galerie ist mit Tastatur und VoiceOver bedienbar.

### 14 – Folienvorschau und Medien-Bereich ✅
Die Seitenleiste zeigt die Slides als Vorschaubilder mit Nummer wie bei Keynote; Befunde und Verweisfehler erscheinen als Abzeichen, VoiceOver liest Nummer, Folientitel und Hinweise. Medien stehen nicht mehr links, sondern in einem ausklappbaren Bereich rechts (⌥⌘I): hinzufügen (auch per Drag & Drop), umbenennen, löschen (mit Rückfrage, wenn verwendet), Textalternative oder „rein dekorativ“ festlegen und Bild-HTML kopieren. Umbenennen und spätere Änderungen der Textalternative passen Slides bewusst nicht an. Der Agent sieht die Textalternativen über medien_auflisten.
- **Fertig, wenn:** Ein Bild lässt sich mit Textalternative hinzufügen und per Bild-HTML in eine Slide einsetzen, ohne dass ein Befund entsteht.

### 15 – Gestaltungsoptionen im Theme-Editor ✅
Der Theme-Editor bekommt neben den Tokens einen Bereich „Vorlagen“ mit Vorschau je Bereich und dessen Gestaltungsoptionen (ADR 0009): Titelfolie, Titel + Inhalt (Ausrichtung und Größe des Folientitels, Farbe des Untertitels), Zwei Spalten (Abstand, Trennlinie genau in der Mitte), Section (Hintergrund, Ausrichtung, Titelgröße, Farbe und Schrift der Dachzeile), Statement, Agenda (Aufzählungszeichen `1.` / `01` / `–` / eigenes Zeichen bis drei Zeichen, ihre Farbe und Schrift). Untertitel stehen mit dem Folientitel in `<hgroup>` als `<p class="subtitle">`; die Vorlagen-Galerie hat dafür „Mit Untertitel“. Neue Farbpaare kommen mit ihrem Kontrastpaar ins Regelwerk; bestehende Themes behalten über Standardwerte ihr heutiges Aussehen. Kästen haben vorerst keine Gestaltungsoptionen. Schriftgrößen kommen aus einer Typo-Skala (ADR 0010): Grundgröße `--size-base` (40 px) und Verhältnis `--size-scale` (Standard 1,333); Untertitel und Dachzeile wachsen mit der Titelgröße ihrer Vorlage, verschachtelte Listen können je Ebene eine Stufe kleiner werden (nie unter 24 px).
- **Fertig, wenn:** Das Theme „Web Components UI Kit“ lässt sich ohne eigenes CSS so einstellen, dass Titelfolie, Section, Agenda und Untertitel der Vorlage entsprechen, und jede Kombination ist auf Kontrast geprüft.

### 16 – Hintergrundbild ✅
Titelfolie und Section können ein Hintergrundbild aus den Medien haben (seit Scheibe 24 eine Eigenschaft der Folie, siehe dort; gesetzt im Reiter „Hintergrund“, durch Ziehen eines Mediums auf die Vorschau oder „Als Hintergrund der Folie verwenden“ im Medien-Bereich), randlos hinter dem Inhalt. Gestaltungsoption je Vorlage „Text auf Hintergrundbild“: **Kasten** (Standard; Text auf einer Fläche in der Flächenfarbe, positioniert nach der Ausrichtung der Vorlage) oder **Schleier** (Flächenfarbe halbdurchsichtig über dem Bild, Deckkraft automatisch für den Mindestkontrast im schlimmsten Fall). Regel 12: Ein Hintergrundbild ist immer dekorativ (`alt=""`), höchstens eines pro Slide und nur auf Titelfolie oder Section.
- **Fertig, wenn:** Eine Titelfolie und eine Section mit Hintergrundbild sind in beiden Varianten in Vorschau, Präsentation, HTML- und PDF-Export lesbar, und die Textfassung lässt das Bild weg.

### 17 – Video als Element
Element „Video“ in der Galerie (Medien): Video wählen, mit oder ohne Ton, Untertitel-Datei (WebVTT), Angabe zur Audiodeskription, Beschreibung. Regel 13 prüft genau, was WCAG 2.1 AA verlangt (ADR 0014). Standbild beim Hinzufügen automatisch, Taste V beim Präsentieren, Video und Untertitel im HTML-Export. Hintergrundvideo verworfen. Bilder und Videos passen sich ein: Sie schrumpfen auf den Platz unter Titel und Text (auch in Split-Spalten), behalten ihr Seitenverhältnis, wachsen nie über ihre natürliche Größe, die Bildunterschrift bleibt sichtbar. Größenklassen und Zuschneiden vorerst nicht.

### 18 – Elemente einfügen ✅
Der Knopf „Einfügen“ in der Werkzeugleiste (⌥⌘E) öffnet eine Liste im Stil der Xcode-Bibliothek: Suchfeld (Fokus sofort darin, ↑/↓ wählen, Enter fügt ein), darunter Zeilen mit Symbol, Name und Kurzbeschreibung, gruppiert: Text (Liste, Nummerierte Liste, Zitat), Medien (Bild, Bild mit Bildunterschrift), Daten (Tabelle, Code-Block), Bausteine (Kasten, Hinweis, Ablauf, Gruppe, Hierarchie) und Anordnung (Spalten). Einfache Elemente kommen direkt mit Platzhaltern; Bild (Medium wählen, fehlende Textalternative gleich beim Medium speichern) und Tabelle (Zeilen, Spalten, Beschriftung, Kopfzeile vorausgewählt, Kopfspalte) fragen in einem kleinen Dialog nach, der Code-Block nutzt seinen Dialog (weiter auch direkt mit ⌥⌘K). Eingefügt wird an der zuletzt gesetzten Cursorposition im HTML-Feld der Slide, eingerückt wie die Zeile; ohne Cursor am Ende der Slide. Steht der Cursor in einem Tag, kommt das Element hinter dessen `>`, in einem Code-Block hinter `</pre>`. Danach steht der Cursor hinter dem Element. Überschriften und Links sind bewusst keine Elemente.
- **Fertig, wenn:** Jedes Element lässt sich per Suche und Enter einfügen, landet an der Cursorstelle bzw. am Ende, und keines erzeugt einen Befund.

### 19 – Menüleiste und Werkzeugleiste ✅
Jede Aktion der Werkzeugleiste steht auch in der Menüleiste, mit demselben Kurzbefehl (nach dem Vorbild von Keynote): Ablage ▸ Exportieren (HTML ⇧⌘E, PDF ⌥⇧⌘E), Einfügen (Element … ⌥⌘E, alle Elemente einzeln, Code-Block ⌥⌘K, Medium hinzufügen …), Folie (Neue Folie … ⌥⌘N, nach oben/unten ⌥⌘↑/↓, Folie löschen ohne Kurzbefehl), Format (Theme ▸ mit Häkchen, Themes verwalten … ⌥⌘T), Darstellung (Medien ein-/ausblenden ⌥⌘I), Abspielen (Präsentieren ⌥⌘P). Die Werkzeugleiste: links Neue Folie, dann Einfügen und Theme, dann Präsentieren und Exportieren, rechts Medien; Folie nach oben/unten nur noch im Menü und per Ziehen.
- **Fertig, wenn:** Jede Aktion ist über Menü und Kurzbefehl erreichbar, nicht verfügbare Einträge sind ausgegraut, und kein Kurzbefehl ist doppelt belegt.

### 20 – Themes-Fenster und Einstellungen ✅
Die Theme-Bibliothek wird ein eigenes Fenster „Themes“ (Format ▸ Themes verwalten … ⌥⌘T, Fenster-Menü); umbenannt wird direkt in der Liste (Doppelklick, Kontextmenü, Eingabetaste). Die Einstellungen enthalten App-weite Vorlieben: **Allgemein** (Autorenname für Exporte, Sprache und Theme für neue Decks), **Agent** (Zugriff erlauben – standardmäßig aus, dann läuft keine Verbindung; Markierung des Fensters, wenn der Agent arbeitet; Status und Einrichtung für Claude Code und Claude Desktop), **Editor** (Schriftgröße des HTML-Felds), **Präsentieren** (Bildschirm für das Publikum, Zielzeit für die Uhr).
- **Fertig, wenn:** Ohne erlaubten Agent-Zugriff läuft kein Server; arbeitet der Agent, zeigt das Deck-Fenster das farbig, als Text und per VoiceOver-Ansage.
- **Außerdem:** „Teilen“ (mittlere Gruppe der Werkzeugleiste, Ablage ▸ Teilen …) öffnet ein Fenster mit HTML | PDF, den PDF-Optionen als Checkboxen sowie „Sichern …“ und „Senden …“ (Mail, Nachrichten, AirDrop über macOS).

### 21 – Passwort für Decks ⏸ zurückgestellt
Gebaut und geprüft, aber vorerst herausgenommen; Stand im Commit `0398b4f` (per Revert entfernt). Touch ID bräuchte zusätzlich eine Signierung mit Entwicklerteam.
Ablage ▸ Passwort festlegen … / ändern … / entfernen; Deck verschlüsselt gespeichert, Öffnen mit Passwort oder Touch ID (ADR 0011). Gesperrte Decks sind für den Agent unsichtbar.
- **Fertig, wenn:** Ein geschütztes Deck ist auf der Platte nicht lesbar und öffnet sich nur mit Passwort oder Touch ID.

### 22 – Geschützte Exporte ⏸ zurückgestellt
Gebaut und im Browser geprüft, aber vorerst herausgenommen; Stand im Git-Stash „Scheibe 22 Geschützte Exporte (zurückgestellt)“.
„Mit Passwort schützen“ im HTML- und PDF-Export (ADR 0011): HTML-Export und Textfassung als je eine verschlüsselte HTML-Datei mit barrierefreier Passwortabfrage, PDF mit Passwort zum Öffnen ohne Rechte-Einschränkungen.
- **Fertig, wenn:** Ohne Passwort steht in keiner exportierten Datei lesbarer Inhalt, und mit Passwort ist der Inhalt identisch und mit VoiceOver vollständig bedienbar.

### 23 – iPhone als Fernbedienung
Während des Präsentierens eine kompakte Seite im lokalen WLAN (QR-Code, von der App erzeugte vierstellige PIN): Position, Zeit, Zurück und Weiter. Einstellung standardmäßig aus, Server nur während des Vortrags. ADR 0020.

### 24 – Hintergrund als Eigenschaft der Folie
Reiter „Hintergrund“ neben HTML und Notizen: Wie im Theme, Farbe, Verlauf (zwei Farben; nach unten, nach rechts, diagonal, kreisförmig) oder Bild (Füllen oder Einpassen, nur Titelfolie und Section). Farben frei, Theme-Farben als Vorschläge; die App wählt die Schriftfarben (wie im Theme oder wie auf Akzent) und zeigt den Kontrast live, beim Verlauf an jeder Stelle geprüft. Gespeichert als `slides/<id>.hintergrund.json`, ältere `<img class="background">` werden beim Öffnen übernommen. Agent: `hintergrund_setzen`, `slide_lesen` nennt den Hintergrund. ADR 0012.

### 25 – Englisch
Oberfläche auf Deutsch und Englisch, die Sprache folgt macOS (auch pro App in den Systemeinstellungen). Oberfläche im String Catalog `App/Localizable.xcstrings`, Meldungen und Namen der Fachlogik in `Core/Sources/Resources/en.lproj`. Texte im Deck selbst (`aria-roledescription`, „Slide 3 of 12“, Steuerung des HTML-Exports, Textfassung, PDF-Notizenseiten, neue Decks) folgen der Sprache des Decks (`Decktexte`). Agent-Texte bleiben deutsch. ADR 0013.

### 26 – Token-Schema erweitert
Neue Tokens: Schriftstärke, Laufweite und Zeilenhöhe der Überschriften bzw. des Texts, Code-Größe, Farbe und Stärke von Rahmen und Linien (dazu ein eigener Kastenrand `color-box-border`, reine Gestaltung ohne Kontrastpflicht, weil die Fläche den Kasten abgrenzt), eigener Hintergrund und Text für Code-Blöcke, getönte Callout-Farben (Info, Erfolg, Warnung, Fehler: Streifen und Fläche). Standardwerte entsprechen dem bisherigen Aussehen; Rahmen, Code und Callout-Flächen erben ohne eigenen Wert von bestehenden Tokens. Kontrastpaare: Rahmen 3 : 1 auf dem Hintergrund, Syntax und Code-Text auf dem Code-Hintergrund, Text, Links und Überschriften auf den Callout-Flächen. Die Callout-Varianten selbst folgen als eigene Scheibe (mit sichtbarer Bezeichnung, WCAG 1.4.1).

### 27 – Hintergrundbild auf allen Folienarten
Statement bekommt im Theme die Füllung „Bild“ samt „Text auf Hintergrundbild“. Titel + Inhalt, Zwei Spalten und Agenda bekommen „Hintergrundbild: Ohne | Bild“ mit Schleier über die ganze Folie. Auf der Folie ist „Bild“ überall wählbar. ADR 0015.

### 28 – Hinweise in vier Varianten
Info, Erfolg, Warnung und Fehler als getönte Hinweise (Fläche, Streifen links, Text in Textfarbe) im Einfügen-Fenster unter Bausteine; die Bezeichnung setzt das Element in der Sprache des Decks. Regel 14 prüft sie. Der neutrale Callout in Akzentfarbe wird nicht mehr angeboten (bestehende Folien bleiben dargestellt). Im Theme-Editor ersetzt ein Warnzeichen am betroffenen Token die lange Kontrastliste.

### 29 – Folienart und schlankes Klassensystem
Folienart (Standard, Titelfolie, Section, Statement) als Eigenschaft, wechselbar ohne HTML-Umbau, Agent-Werkzeug `folienart_setzen`. Klassen verschlankt: `columns` (+ `wide-left`/`wide-right`) statt `split-*` und `tiles`, `box` statt `surface`; Migration beim Öffnen. Tabellen und alle Text- und Strukturelemente in voller Breite, keine Breitenklasse. Regel 15. ADR 0016.

## Nicht in Version 1

Kontrastprüfung pro Element, PDF/UA, Code aus Dateien einbinden, Live-Untertitel, Änderungen über mehrere Decks in einem Agent-Auftrag, Video und Audio als Medien.
