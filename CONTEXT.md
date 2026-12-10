# Dev Deck

Dev Deck („HTML slides. Accessibility first.“, ADR 0017) ist eine native macOS-App, mit der Developer barrierefreie Präsentationen erstellen – manuell oder gemeinsam mit einem KI-Agent.

## Language

### Präsentation

**Deck**:
Eine Präsentation: eine geordnete Folge von Slides mit einer Sprache, ihren Medien und der Kopie genau eines Themes. In sich vollständig, also ohne Theme-Bibliothek auf jedem Rechner nutzbar.
_Avoid_: Präsentationsdatei, Projekt

**Slide**:
Eine einzelne Folie eines Decks mit genau einem Folientitel und optionalen Speaker Notes.
_Avoid_: Seite, Folie (im Code und in Prompts)

**Folientitel**:
Die eine Überschrift der Ebene 2 (`<h2>`) einer Slide, unter der sie in der Folienübersicht und für Screenreader erscheint. Die `<h1>` gehört der Seite, die der HTML-Export um die Folien legt (**Seitentitel**, ADR 0035).
_Avoid_: Slide-Name, Überschrift

**Unsichtbarer Folientitel**:
Ein Folientitel mit der Klasse `visually-hidden`: auf der Folie nicht zu sehen, für Screenreader, Folienliste, HTML-Export und Textfassung aber vorhanden. Für Folien ohne sichtbare Überschrift, etwa ein Zitat oder ein großes Bild; er erfüllt Regel „Folientitel“ wie jeder andere Folientitel.
_Avoid_: versteckter Titel, sr-only

**Speaker Notes**:
Notizen zu einer Slide, die nur der Vortragende sieht.
_Avoid_: Kommentare, Notizen

**Regieanweisung**:
Kurzer Hinweis in eckigen Klammern in den Speaker Notes, etwa `[Pause]`, `[Demo]` oder `[Klick]`. Erscheint im Editor und in der Presenter-Ansicht als farbige Marke, im Export als gewöhnlicher Text. Ein Markdown-Link `[Text](Adresse)` ist keine Regieanweisung.
_Avoid_: Cue, Marker, Tag

**Medium**:
Eine Datei, etwa ein Bild, die im Deck liegt und auf die Slides verweisen. Medien werden im Medien-Bereich rechts hinzugefügt, umbenannt und gelöscht; Umbenennen passt Verweise in Slides nicht an.
_Avoid_: Asset, Anhang, Ressource

**Bild-HTML**:
Das fertige `<img>` eines Mediums mit `src` und der Textalternative des Mediums als `alt` (dekorativ: `alt=""`; ohne Textalternative fehlt `alt`, damit Regel „Textalternativen“ sie einfordert), zum Kopieren ins HTML einer Slide.
_Avoid_: Snippet, Embed-Code

**Aktives Deck**:
Das Deck im vordersten Fenster von Dev Deck, wenn der Agent ein Werkzeug aufruft.
_Avoid_: aktuelles Dokument

### Erscheinungsbild

**Theme**:
Das gemeinsame Erscheinungsbild eines Decks: ein vollständiger Satz von Werten für das Token-Schema. Wird nur in der Theme-Bibliothek angelegt und bearbeitet; ein Deck wählt eines aus.
_Avoid_: Template, Vorlage, Design

**Token**:
Ein benannter Designwert eines Themes, etwa eine Text-, Hintergrund-, Syntax- oder Diagrammfarbe. Intern: Slides gestalten über Klassen, nicht über Tokens (ADR 0019); der Theme-Editor zeigt Titel und Beschreibung.
_Avoid_: Variable, Stilwert

**Typo-Skala**:
Die Schriftgrößen eines Themes aus Grundgröße (`--size-base`, Folienpixel) und Verhältnis (`--size-scale`): Daraus ergeben sich die Größenstufen (ADR 0018). Ändert sich die Grundgröße, wächst alles mit.
_Avoid_: Schriftgrößen-Tokens (einzeln), Type Scale

**Größenstufe**:
Eine Stufe der Typo-Skala in T-Shirt-Größe: `sm`, `md`, `lg`, `xl`, `2xl`, `3xl`, `4xl`. In Slides als Klasse `size-xl`, intern als Token `--size-xl`. Gehört zu keinem HTML-Element; welche Stufe Text und Überschriften bekommen, legt das Gerüst fest. Ändert nur das Aussehen, nie die Struktur.
_Avoid_: Überschriftengröße, `size-h1` … `size-text`, `s`/`m`/`l`

**Gestaltungsoption**:
Eine Auswahl aus wenigen Möglichkeiten, mit der ein Theme das Aussehen einer Vorlage oder eines Bausteins festlegt, etwa Hintergrund, Ausrichtung oder Stil der Nummern. Nutzt nur Tokens; kein eigenes CSS (ADR 0009). Fehlt sie im Theme, gilt ihr Standardwert.
_Avoid_: Master, Folienmaster, Layout, Stil (allein)

**Untertitel**:
Kurze Ergänzung zum Folientitel, mit ihm in einer Gruppe: `<hgroup><h2>…</h2><p>…</p></hgroup>`. Jeder Absatz in der Gruppe ist ein Untertitel, vor oder nach dem Titel; er ergibt sich aus der Struktur, ohne Klasse (ADR 0022, 0072). Semantisch ein Absatz, keine Überschrift.
_Avoid_: Subheadline, Unterüberschrift, h2 als Untertitel

**Dachzeile**:
Kurze Zeile über dem Folientitel, etwa „Teil 2“ auf einer Section-Slide. Semantisch ein Absatz, keine Überschrift – sie bricht die Überschriftenreihenfolge nicht.
_Avoid_: Oberzeile, Unterüberschrift, Kicker, Eyebrow

**Geschützter Export**:
Ein HTML-Export, eine Textfassung oder ein PDF mit Passwort (ADR 0011). HTML und Textfassung sind dann je eine verschlüsselte HTML-Datei, die sich im Browser nach Eingabe des Passworts entschlüsselt; das PDF hat nur ein Passwort zum Öffnen, keine Rechte-Einschränkungen.
_Avoid_: Passwort-ZIP, gesperrter Export

**Hintergrund**:
Wie eine Folie hinterlegt ist: im Theme je Vorlage (Farbe, Verlauf oder Bild) und auf der einzelnen Folie als Ausnahme im Reiter „Hintergrund“ (Wie im Theme, Farbe, Verlauf oder Bild). Eine Farbe ist eine Theme-Farbe (Verweis auf den Token) oder eine eigene Farbe; die Schriftfarben wählt die App automatisch und prüft den Kontrast an jeder Stelle (ADR 0012).
_Avoid_: Folienhintergrund (für die Hintergrundfarbe des Themes), Background-CSS

**Hintergrundbild**:
Ein Hintergrund der Art Bild: ein dekoratives Medium, randlos hinter dem Inhalt einer Folie, wahlweise Füllen oder Einpassen – auf jeder Folienart (ADR 0015). Das Theme kann je Vorlage ein Bild mitbringen; eine Folie mit „Wie im Theme“ zeigt es, ein eigenes Bild der Folie hat Vorrang (ADR 0028). Das Gerüst setzt es als `<img class="background" alt="">` ein. Den Kontrast sichert „Bild abschwächen“ (ein Schleier mit für den schlimmsten Fall berechneter Deckkraft, Vorgabe je Bereich im Theme, pro Folie überschreibbar) oder auf Titelfolie, Section und Statement der Titel im Kasten (Klasse `box`); ohne beides prüft die App den Text gegen das Bild (Regel „Text auf Bild“, ADR 0029).
_Avoid_: Wallpaper

**Video**:
Ein Medium (MP4, MOV, M4V), als Element im Inhalt einer Folie eingefügt – nie als Hintergrund. Mit Ton braucht es Untertitel und eine Angabe zur Audiodeskription, ohne Ton (`muted`) eine Beschreibung (Regel „Videos“, ADR 0014).
_Avoid_: Clip, Film

**Untertitel-Datei**:
WebVTT-Datei (`.vtt`), die einem Video mit Ton seine Untertitel gibt (`<track kind="captions">`). Gehört zu ihrem Video und erscheint nur in dessen Details. Nicht zu verwechseln mit dem Untertitel einer Folie.
_Avoid_: Subtitle-Datei, Caption-Datei

**Audiodeskription**:
Gesprochene Beschreibung dessen, was im Video zu sehen, aber nicht zu hören ist (WCAG 1.2.5). Die Folie gibt an, ob sie nicht nötig oder im Ton enthalten ist (`data-audio-description`).

**Standbild**:
Das erste Bild eines Videos, das die App beim Hinzufügen erzeugt (`poster`); gehört zu seinem Video, steht im PDF und solange das Video nicht läuft.

**Platzhalterbild**:
Graues Bild mit Bildsymbol, das die App beim Bearbeiten zeigt, wenn das Theme für eine Vorlage ein Bild vorsieht, die Folie aber noch keines gewählt hat. Erscheint nie in Präsentation oder Export.
_Avoid_: Dummy-Bild

**Token-Schema**:
Die von der App fest vorgegebene, vom Nutzer nicht erweiterbare Menge an Token-Namen samt Standardwerten, einschließlich der Zuordnung, welche Vordergrund-Tokens auf welchen Hintergrund-Tokens liegen. Wächst mit neuen App-Versionen; fehlt einem Theme ein Token, gilt sein Standardwert.
Ein Token kann von einem anderen **erben**: Ohne eigenen Wert gilt dessen Wert (z. B. `color-border` von `color-text-muted`), so bleibt das Aussehen bestehender Themes gleich, wenn neue Tokens dazukommen.
_Avoid_: Theme-Struktur

**Standardwert**:
Der Wert, den das Token-Schema für einen Token vorgibt und der gilt, solange ein Theme ihn nicht selbst setzt.
_Avoid_: Fallback, Default (im UI)

**Theme-Bibliothek**:
Die App-weite Sammlung aller Themes eines Nutzers, bearbeitet in den Einstellungen. Enthält immer die festen Themes „Hell“ und „Dunkel“ (ADR 0025) sowie „Papier“, „Terminal“, „Studio“ und „Weich“; sie lassen sich duplizieren, aber nicht ändern.
_Avoid_: Theme-Galerie

**Theme-Kopie**:
Die unveränderte Fassung eines Bibliotheks-Themes, die ein Deck in sich trägt, samt Herkunft (welches Theme, welche Version). Macht das Deck ohne Bibliothek nutzbar.
_Avoid_: lokales Theme, Deck-Theme

**Theme-Update**:
Das ausdrückliche Ersetzen der Theme-Kopie eines Decks durch die neuere Version aus der Bibliothek.
_Avoid_: Sync

### Developer-Inhalte

**Code-Block**:
Quelltext auf einer Slide, als Text mit Syntaxhervorhebung in Theme-Farben.
_Avoid_: Snippet, Codebild

**Code-Hervorhebung**:
Das schrittweise Hervorheben bestimmter Zeilen eines Code-Blocks während des Vortrags. Nicht hervorgehobene Zeilen behalten ihren vollen Kontrast.
_Avoid_: Line-Highlighting, Code-Animation

**Schritt**:
Ein Zustand der Code-Hervorhebung: die Zeilen eines Code-Blocks, die gemeinsam hervorgehoben sind. Die Schritte einer Slide folgen über alle ihre Code-Blöcke hinweg aufeinander.
_Avoid_: Fragment, Build

**Schrittfehler**:
Eine Schrittangabe, die sich nicht lesen lässt oder auf eine Zeile zeigt, die der Code-Block nicht hat. Kein Befund, sperrt aber Agent-Änderungen.
_Avoid_: Fehler (allein)

**Element**:
Ein Stück HTML, das man über „Einfügen“ an der Cursorposition einer Slide einsetzt – etwa Liste, Bild, Tabelle, Code-Block, Kasten oder Spalten –, mit barrierefreiem Markup und Platzhaltern. Nach dem Einfügen gewöhnliches HTML. Anders als eine Vorlage füllt es keine ganze Slide.
_Avoid_: Snippet, Komponente, Insert

**Hervorhebung**:
Eine Stelle oder ein Eintrag, den `<mark>` hervorhebt: im Text als Markierung, direkt in einem Eintrag eines Bausteins als hervorgehobener Kasten. Screenreader sagen sie an (ADR 0024).
_Avoid_: Akzent (als Klasse), Highlight-Klasse

**Baustein**:
Eine vorgegebene grafische Darstellung einer Liste oder eines Abschnitts, ausgewählt per Klasse: Ablauf (`flow-horizontal`, `flow-vertical`, Kästen mit Pfeilen), Gruppe (`group-horizontal`, `group-vertical`, Kästen ohne Pfeile), Hierarchie (`hierarchy`, Baum), Zyklus (`cycle`, Kreislauf), Pyramide (`pyramid`, Ebenen), Matrix (`matrix`, 2×2-Tabelle), Vergleich (`comparison`, Tabelle) oder Kasten (`box`); `<mark>` direkt im Eintrag hebt ihn hervor (ADR 0024, 0041). Klassennamen sind englisch, die Fachbegriffe bleiben deutsch. Der Inhalt bleibt Text und ist dadurch ohne Textalternative barrierefrei. Ob `ol` oder `ul` sagt, ob die Reihenfolge zählt; das Aussehen bestimmt allein die Klasse.
_Avoid_: SmartArt, Form, Shape

**Diagramm**:
Balken- oder Donutdiagramm, geschrieben als Tabelle mit `<caption>` und Kopfzellen und einer Klasse (`chart-bar`, `chart-bar-horizontal`, `chart-bar-stacked`, `chart-donut`). Das Gerüst zeichnet daraus das SVG in Theme-Farben und lässt die Tabelle für Screenreader stehen (ADR 0042). Ein Donut zeigt in der Mitte einen Gesamtwert, wenn die Tabelle eine `<tfoot>`-Zeile hat (ADR 0056).
_Avoid_: Chart, Grafik, Bild

**Vorlage**:
Das Gerüst einer ganzen neuen Slide – Folienart und Inhalt mit Platzhaltertext –, aus dem jede neue Slide entsteht, in der Reihenfolge der Galerie: Titelfolie, Agenda, Section, Statement, Vollbild (ADR 0027) und Leer, nur Titel und Untertitel (ADR 0037, 0049). Jede neue Slide hat Titel und Untertitel, wo die Vorlage einen vorsieht. Nach dem Einfügen ist der Inhalt gewöhnliches HTML; eine Vorlage wird nie auf eine bestehende Slide angewendet – die Folienart lässt sich aber wechseln.
_Avoid_: Template, Master, Folienmaster

**Vollbild**:
Gerahmte Folie (Folienart) mit einem Bild, das die ganze Folie füllt (`<figure>` ohne Klasse; das Gerüst markiert sie, ADR 0050). Das Bild ist Inhalt mit Textalternative, der Titel nur für Screenreader; eine Bildunterschrift steht im Kasten (ADR 0027).
_Avoid_: Hintergrundbild (das ist immer Dekor), Full-Bleed

**Folienart**:
Eigenschaft einer Folie: Frei (intern `standard`), Titelfolie, Agenda, Section oder Statement (ADR 0016, 0047). Bestimmt, wie das Gerüst den Inhalt einhüllt und welche Gestaltung des Themes gilt; steht nicht im HTML. Wechseln, ohne das HTML zu ändern.
_Avoid_: Folientyp, Layout, Master

**Gerahmte Folie**:
Eine Folie der Folienart Titelfolie, Agenda, Section oder Statement. Ihr Layout – Ausrichtung, Senkrecht, Größe, Nummern – legt allein das Theme fest; Layoutklassen im HTML haben dort keine Wirkung (ADR 0047).
_Avoid_: Fester Folientyp

**Freie Folie**:
Eine Folie der Folienart Frei. Dort entscheidet das HTML mit Klassen (`columns`, `push-…`) über die Anordnung; das Theme liefert nur Tokens (ADR 0047).
_Avoid_: Standardfolie, Leerfolie

**Agenda**:
Gerahmte Folie: `<h2>Agenda</h2>` und eine gewöhnliche Liste, in der jeder Punkt einen Haupttext und optional eine Unterzeile (`<li>Haupttext<p>Unterzeile</p></li>`) hat. Die Vorlage legt jeden Punkt mit einer Unterzeile an, damit man sie findet; man löscht sie, wo man sie nicht braucht. Hat kein Punkt eine Unterzeile, wird der Haupttext größer. Das Theme wählt Richtung (senkrecht oder waagerecht), bei waagerecht Aufbau (Zahl links oder oben) und Breite (nach Inhalt oder gleich breit), Zählweise, ein freies Zahlenformat mit `{n}`, Größe, Farbe und Schrift der Zahl und einen Hintergrund aus Farbe oder Verlauf (ADR 0047, 0053).
_Avoid_: Inhaltsverzeichnis

**Spalten**:
Inhalte nebeneinander: `columns` in gleich breiten Spalten (bricht bei vielen Elementen um), `columns-2-1` und `columns-1-2` mit festen Anteilen – jede Ziffer eine Spalte (ADR 0024). Direkt unter dem Titel füllen sie die Höhe.
_Avoid_: Raster, Grid, Split, Kacheln

**Hinweis**:
Getönter Kasten für Info, Erfolg, Warnung oder Fehler (`<div class="callout-warning">`): Fläche und Streifen oder Rahmen in der Farbe der Variante, Text in der Textfarbe. Davor setzt die App ein Symbol, das die Variante auch für Screenreader nennt (ADR 0026); der Text selbst trägt keine Bezeichnung.
_Avoid_: Alert, Admonition, Akzentbox

**Textalternative**:
Die sprachliche Entsprechung eines Bildes: eine Kurzbeschreibung im alt-Attribut. Ein Medium kann eine Textalternative als Vorgabe mitbringen; sie geht über das Bild-HTML ins alt ein und ist danach unabhängig – spätere Änderungen am Medium ändern keine Slide.
_Avoid_: Alt-Text (nur für die Kurzbeschreibung eines Bildes), Bildunterschrift

### Barrierefreiheit

**Regelwerk**:
Die Regeln, gegen die jede Slide geprüft wird: der automatisch prüfbare Teil von WCAG 2.1 AA (EN 301 549), gleichermaßen für manuelle und Agent-Änderungen. Die Regeln haben Titel und eine stabile Kennung, keine Nummern, und stehen in Themengruppen (ADR 0034). Jede hat eine **Prüfart**: automatisch, teilweise oder selbst zu prüfen. Davon getrennt sind **Schreibhilfen**: Anleitungen nur für den Agent, ohne Befund.
_Avoid_: Linter, Checkliste

**Befund**:
Ein konkreter Verstoß einer Slide oder des Decks als Ganzes gegen eine Regel des Regelwerks. Er hat eine Stufe: **Verstoß** (nachgewiesen; sperrt den Agent und warnt vor Präsentieren und Export) oder **Hinweis** (die App kann es nicht sicher beurteilen, der Nutzer entscheidet; weder Sperre noch Warnung), ADR 0031, 0039. Nicht zu verwechseln mit dem Hinweisbalken im Theme.
_Avoid_: Fehler, Warnung, Issue

**Verweisfehler**:
Ein Verweis in einer Slide auf ein Medium, das es im Deck nicht gibt. Kein Befund, weil er keine Regel des Regelwerks verletzt, sperrt aber ebenso Agent-Änderungen.
_Avoid_: kaputter Link, Broken Link

### KI-Unterstützung

**Agent**:
Claude in Claude Desktop oder Claude Code, das über die Werkzeuge von Dev Deck das aktive Deck liest und verändert und keine Änderung mit Befund übernehmen kann.
_Avoid_: Bot, Copilot, KI

**Chat**:
Ein Gespräch mit dem Agent in Claude Desktop oder Claude Code. Gehört zu keinem Deck und liegt nicht in Dev Deck.
_Avoid_: Session, Konversation

**Agent-Auftrag**:
Eine Chat-Nachricht samt aller Änderungen, die der Agent daraufhin an genau einem Deck vornimmt; jede Änderung wird sofort angewendet, während das Deck weiter bearbeitbar bleibt.
_Avoid_: Prompt, Anfrage

**Schreibkonflikt**:
Ein Schreibversuch des Agents auf eine Slide, die sich seit seinem letzten Lesen verändert hat, oder auf eine Textstelle, die es so nicht mehr gibt. Wird abgelehnt; der Agent liest neu und versucht es erneut.
_Avoid_: Merge-Konflikt, Kollision

### Vorführen und Weitergeben

**Präsentieren**:
Das Vorführen eines Decks im Vollbild innerhalb der App.
_Avoid_: Abspielen, Slideshow

**Presenter-Ansicht**:
Die Ansicht des Vortragenden mit aktueller und nächster Slide, Speaker Notes, Zeit und Position; bei zwei Bildschirmen auf dem eigenen, sonst umschaltbar.
_Avoid_: Referentenansicht

**Fernbedienung**:
Eine kompakte Seite im lokalen Netz, mit der ein iPhone oder ein anderes Gerät während des Präsentierens weiter- und zurückschaltet, den Vortrag nach einem kurzen Countdown beendet und Position und Zeit sieht (ADR 0020, 0064). Der QR-Code öffnet nur die Seite; steuern darf erst, wer die PIN der Fernbedienung eingibt. Die PIN erzeugt die App.
_Avoid_: Remote, Clicker

**Publikumsansicht**:
Die aktuelle Slide im Vollbild für das Publikum, im aktuellen Schritt der Code-Hervorhebung.
_Avoid_: Beamer-Ansicht, Slideshow

**HTML-Export**:
Die barrierefreie, im Browser abspielbare Fassung eines Decks mit allen Theme-Werten.
_Avoid_: Web-Export, Quellcode-Export

**Visueller Export**:
Ein Export als PDF, ausdrücklich nicht barrierefrei und standardmäßig zusammen mit einer Textfassung.
_Avoid_: Druckversion, PNG-Export

**Textfassung**:
Der barrierefreie Begleittext zu einem visuellen Export: eine einzelne HTML-Datei ohne Gestaltung mit allen Folientiteln, Inhalten und Textalternativen in Lesereihenfolge; Bilder stehen als ihre Textalternative darin. Speaker Notes enthält sie genau dann, wenn sie auch im PDF stehen.
_Avoid_: Transkript, Handout

## Englische Oberfläche

Begriffe der englischen Oberfläche (ADR 0013). Code und Glossar bleiben deutsch; nur die Oberfläche nutzt diese Wörter.

| Deutsch | Englisch |
|---|---|
| Deck | Deck |
| Slide / Folie | Slide |
| Folientitel | Slide title |
| Unsichtbarer Folientitel | Hidden slide title |
| Speaker Notes | Speaker notes |
| Regieanweisung | Stage direction |
| Medium / Medien | Media item / Media |
| Textalternative | Text alternative |
| Theme, Token | Theme, Token |
| Theme-Bibliothek | Theme library |
| Typo-Skala | Type scale |
| Größenstufe | Size step |
| Gestaltungsoption | Design option |
| Vorlage | Layout |
| Folienart | Slide type |
| Gerahmte Folie | Framed slide |
| Freie Folie | Free slide |
| Spalten | Columns |
| Untertitel | Subtitle |
| Dachzeile | Kicker |
| Hintergrund, Hintergrundbild | Background, Background image |
| Platzhalterbild | Placeholder image |
| Element | Element |
| Hinweis (Info, Erfolg, Warnung, Fehler) | Callout (Info, Success, Warning, Error) |
| Baustein | Building block |
| Diagramm | Chart |
| Hervorhebung | Highlight (`<mark>`) |
| Code-Block, Code-Hervorhebung, Schritt | Code block, Code highlighting, Step |
| Video, Untertitel-Datei, Audiodeskription, Standbild | Video, Captions file, Audio description, Poster frame |
| Regelwerk | Rules |
| Befund | Issue |
| Verweisfehler | Broken reference |
| Schrittfehler | Step error |
| Agent, Agent-Auftrag | Agent, Agent task |
| Schreibkonflikt | Write conflict |
| Präsentieren | Present |
| Presenter-Ansicht, Publikumsansicht | Presenter view, Audience view |
| Fernbedienung, PIN der Fernbedienung | Remote control, Remote PIN |
| HTML-Export, Visueller Export | HTML export, Visual export |
| Textfassung | Text version |
