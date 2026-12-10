import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// Was in der Seitenleiste ausgewählt ist.
enum SeitenleistenAuswahl: Hashable {
    case slide(Slide.ID)
}

/// Hauptfenster eines Decks: links die Folien als Vorschaubilder, in der Mitte die Bearbeitung,
/// rechts ausklappbar die Medien.
struct DeckView: View {
    @Binding var deck: Deck
    /// Gesicherte Deck-Datei für „Teilen“; `nil`, solange das Deck nie gesichert wurde.
    var dateiURL: URL? = nil
    @State private var auswahl: SeitenleistenAuswahl?
    /// Reiter „Befunde“: Gesamtübersicht statt der Befunde der Folie. Eine neue Folienauswahl schaltet zurück.
    @State private var befundeGesamt = false
    /// Zuletzt ausgewählte Slide – Bezug für neue Slides und den Start des Vortrags.
    @State private var letzteSlide: Slide.ID?
    /// Ist der Medien-Bereich rechts ausgeklappt?
    /// Inspektor rechts: Notizen, Hintergrund und Medien der Folie.
    @SceneStorage("inspektorOffen") private var inspektorOffen = false
    @SceneStorage("inspektorTeil") private var inspektorTeil = InspektorTeil.befunde
    @State private var codeBlockDialog = false
    /// Einfügen von Elementen an der Cursorposition (Scheibe 18).
    @State private var editor = EditorZustand()
    @State private var elementGalerie = false
    @State private var bildDialog: Bool?   // true = mit Bildunterschrift
    @State private var videoDialog = false
    @State private var tabellenDialog = false
    @State private var calloutDialog = false
    /// Theme-Bibliothek als Modal über diesem Fenster.
    @State private var themesOffen = false
    /// Einfügen ▸ Medium hinzufügen: öffnet den Medien-Bereich und dort die Dateiauswahl.
    @State private var medienImport = false
    /// Teilen ▸ Kopie senden … (Format wählen, dann Mail, Nachrichten, AirDrop …)
    @State private var kopieSenden = false
    @State private var praesentierenWarnung = false
    /// Anzahl offener Probleme beim Start des Vortrags – nur für die Meldung der Warnung; sie wird nicht bei jedem Neuaufbau berechnet.
    @State private var offeneProblemeBeimStart = 0
    /// Offene Vorlagen-Galerie und die Slide, nach der die neue eingefügt wird.
    @State private var vorlagenGalerie = false
    /// Vorlage „Vollbild“ gewählt: erst das Bild wählen, dann entsteht die Folie (ADR 0027).
    @State private var vollbildDialog = false
    @State private var vorlagenBezug: Slide.ID?
    @State private var agentFenster: DeckFenster?
    /// Was der Agent gerade tut – für Rahmen, Hinweis und Ansage (Einstellung „Fenster markieren“).
    @State private var agentHinweis: AgentHinweis?
    @AppStorage(Einstellung.agentMarkierung) private var agentMarkierung = true
    @Environment(\.controlActiveState) private var fensterZustand
    @Environment(\.openWindow) private var oeffneFenster

    /// Merkt die Befunde jeder Folie: Beim Tippen wird nur die geänderte Folie neu geprüft, nicht das ganze Deck.
    @State private var befundeSpeicher = BefundeSpeicher()
    private var befunde: [Befund] { befundeSpeicher.pruefe(deck) }
    private var verweisfehler: [Verweisfehler] { Verweispruefung.pruefe(deck) }

    private var ausgewaehlteSlide: Slide.ID? {
        if case .slide(let id) = auswahl { id } else { nil }
    }

    private var ausgewaehlterIndex: Int? {
        deck.slides.firstIndex { $0.id == ausgewaehlteSlide }
    }

    private var zielSlide: Slide.ID? {
        let kandidat = ausgewaehlteSlide ?? letzteSlide
        return deck.slides.contains { $0.id == kandidat } ? kandidat : nil
    }

    var body: some View {
        mitDialogen(fenster)
    }

    /// Fensteraufbau: Folien, Bearbeitung, Medien, Werkzeugleiste und Agent-Markierung.
    private var fenster: some View {
        NavigationSplitView {
            Seitenleiste(deck: $deck, auswahl: $auswahl, zielSlide: zielSlide, neueSlide: neueSlide(nach:),
                         befunde: befunde, verweisfehler: verweisfehler)
                .navigationSplitViewColumnWidth(min: 180, ideal: 240, max: 360)
        } detail: {
            detail
                .safeAreaInset(edge: .top, spacing: 0) {
                    ThemeHinweisBalken(deck: $deck,
                                       kontrastBefunde: befunde.filter { $0.betrifftDeck && $0.regel == .kontrast })
                }
        }
        .inspector(isPresented: $inspektorOffen) {
            inspektor
                .inspectorColumnWidth(min: 280, ideal: 340, max: 460)
        }
        .toolbar { werkzeugleiste }
        // Die Theme-Verwaltung liegt im Fenster, nicht als Sheet: Leiste und Inhalt dahinter sind gesperrt, solange sie offen ist.
        .disabled(themesOffen)
        .overlay { if agentMarkierung, agentHinweis != nil { AgentRahmen() } }
        .overlay(alignment: .bottom) {
            if agentMarkierung, let agentHinweis { AgentPille(hinweis: agentHinweis).padding(.bottom, 14) }
        }
        .animation(.easeInOut(duration: 0.2), value: agentHinweis?.id)
        .overlay { Abdunklung(sichtbar: modalOffen) }
    }

    /// Ein Dialog (Sheet) oder die Theme-Verwaltung ist offen: Das Deck-Fenster dahinter wird abgedunkelt, wie bei Keynote.
    private var modalOffen: Bool {
        codeBlockDialog || bildDialog != nil || vollbildDialog || kopieSenden || tabellenDialog || calloutDialog || videoDialog || themesOffen
    }

    /// Dialoge, Exporte und Lebenszyklus – getrennt, damit der Compiler den Aufbau in vertretbarer Zeit prüft.
    private func mitDialogen(_ inhalt: some View) -> some View {
        inhalt
        .alert("Trotzdem präsentieren?", isPresented: $praesentierenWarnung) {
            Button("Befunde zeigen") { zeigeInspektor(.befunde) }
            Button("Trotzdem präsentieren") { praesentiere() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            let anzahl = offeneProblemeBeimStart
            Text(anzahl == 1 ? "Das Deck hat ein offenes Problem (Befunde, Verweisfehler oder Schrittfehler)."
                             : "Das Deck hat \(anzahl) offene Probleme (Befunde, Verweisfehler oder Schrittfehler).")
        }
        .sheet(isPresented: $codeBlockDialog) {
            CodeBlockDialog { block in fuegeEin(block) }
        }
        .sheet(isPresented: Binding(get: { bildDialog != nil }, set: { if !$0 { bildDialog = nil } })) {
            BildDialog(deck: $deck, mitUnterschrift: bildDialog ?? false,
                       oeffneMedien: { zeigeInspektor(.medien) }) { html in fuegeEin(html) }
        }
        .sheet(isPresented: $vollbildDialog) {
            BildDialog(deck: $deck, mitUnterschrift: true, oeffneMedien: { zeigeInspektor(.medien) },
                       alsVollbild: { titel, medium, unterschrift in
                           auswahl = .slide(deck.neueVollbildSlide(nach: vorlagenBezug, titel: titel, medium: medium,
                                                                   unterschrift: unterschrift))
                       }) { _ in }
        }
        .sheet(isPresented: $kopieSenden) {
            TeilenDialog(deck: $deck)
        }
        .sheet(isPresented: $tabellenDialog) {
            TabellenDialog(deck: deck) { html in fuegeEin(html) }
        }
        .sheet(isPresented: $calloutDialog) {
            CalloutDialog(deck: deck) { html in fuegeEin(html) }
        }
        .sheet(isPresented: $videoDialog) {
            VideoDialog(deck: $deck, oeffneMedien: { zeigeInspektor(.medien) }) { html in fuegeEin(html) }
        }
        .focusedSceneValue(\.deckAktionen, aktionen)
        .environment(\.themesVerwalten, ThemesVerwaltenAktion { themesOffen = true })
        .overlay {
            if themesOffen {
                ThemeVerwaltung(modal: true) { themesOffen = false }
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.15), value: themesOffen)
        .onAppear {
            if auswahl == nil, let erste = deck.slides.first { auswahl = .slide(erste.id) }
            meldeBeimAgent()
            ZuletztAktivesDeck.shared.theme = deck.theme
            let oeffnen = oeffneFenster
            KlassenReferenz.oeffnen = { oeffnen(id: KlassenReferenz.fensterID) }
        }
        .onDisappear {
            if let agentFenster { MCPAnbindung.shared.entferne(agentFenster.id) }
        }
        .onChange(of: fensterZustand) { _, zustand in
            if zustand == .key, let agentFenster { MCPAnbindung.shared.aktiviere(agentFenster.id) }
            // Die Klassen-Referenz zeigt Beispiele im Theme des aktiven Decks.
            if zustand == .key { ZuletztAktivesDeck.shared.theme = deck.theme }
        }
        .onChange(of: deck.theme) { _, neu in
            if fensterZustand == .key { ZuletztAktivesDeck.shared.theme = neu }
        }
        .onChange(of: auswahl) { alt, neu in
            if case .slide(let id) = neu { letzteSlide = id }
            befundeGesamt = false
            // Einstellung „HTML beim Verlassen der Folie einrücken“: die Folie, die man verlässt, nach ihrer Verschachtelung einrücken.
            if Einstellung.einrueckenBeimVerlassen, alt != neu, case .slide(let verlassen)? = alt,
               let index = deck.slides.firstIndex(where: { $0.id == verlassen }) {
                let eingerueckt = HTMLFormat.einruecken(deck.slides[index].html)
                if eingerueckt != deck.slides[index].html { deck.slides[index].html = eingerueckt }
            }
        }
    }

    @ViewBuilder
    private var detail: some View {
        switch auswahl {
        case .slide where ausgewaehlterIndex != nil:
            let index = ausgewaehlterIndex!
            let id = deck.slides[index].id
            SlideBearbeitung(deck: deck, slide: $deck.slides[index],
                             editor: editor,
                             setzeHintergrund: { setzeHintergrund(.bild($0), fuer: id) },
                             mediumHinzufuegen: { zeigeInspektor(.medien); medienImport = true })
        default:
            ContentUnavailableView {
                Label(deck.slides.isEmpty ? "Keine Slides" : "Nichts ausgewählt",
                      systemImage: "rectangle.on.rectangle")
            } actions: {
                Button("Neue Folie …") { neueSlide(nach: nil) }
            }
        }
    }

    /// Alles, was die Werkzeugleiste kann, auch für die Menüleiste (mit denselben Kurzbefehlen dort).
    private var aktionen: DeckAktionen {
        DeckAktionen(
            hatFolien: !deck.slides.isEmpty,
            hatZielFolie: zielSlide != nil,
            kannNachOben: (ausgewaehlterIndex ?? 0) > 0,
            kannNachUnten: ausgewaehlterIndex.map { $0 < deck.slides.count - 1 } ?? false,
            inspektorOffen: inspektorOffen,
            themeKennung: deck.theme.kennung,
            exportieren: { kopieSenden = true },
            neueFolie: { neueSlide(nach: zielSlide) },
            folieNachOben: { if let id = ausgewaehlteSlide { deck.rueckeSlide(id, um: -1) } },
            folieNachUnten: { if let id = ausgewaehlteSlide { deck.rueckeSlide(id, um: 1) } },
            folieLoeschen: loescheZielFolie,
            elementGalerie: { elementGalerie = true },
            fuegeEin: waehle,
            mediumHinzufuegen: { zeigeInspektor(.medien); medienImport = true },
            waehleTheme: { theme in
                if let ausBibliothek = ThemeBibliothekSpeicher.shared.bibliothek.theme(theme.kennung) { deck.theme = ausBibliothek }
            },
            inspektorTeil: inspektorTeil,
            zeigeInspektor: { teil in
                if inspektorOffen && inspektorTeil == teil { inspektorOffen = false } else { zeigeInspektor(teil) }
            },
            praesentieren: starteVortrag,
            themesVerwalten: { themesOffen = true })
    }

    private func starteVortrag() {
        offeneProblemeBeimStart = Vortrag.offeneProbleme(in: deck, befunde: befunde)
        if offeneProblemeBeimStart > 0 { praesentierenWarnung = true } else { praesentiere() }
    }

    /// Löscht die Zielfolie und wählt danach die benachbarte aus.
    private func loescheZielFolie() {
        guard let id = zielSlide, let index = deck.slides.firstIndex(where: { $0.id == id }) else { return }
        deck.loescheSlide(id)
        let nachbar = deck.slides.indices.contains(index) ? deck.slides[index].id : deck.slides.last?.id
        auswahl = nachbar.map { .slide($0) }
    }

    /// Ausgewählte Folie: Jede kann ein Hintergrundbild haben (ADR 0015).
    private func zeigeInspektor(_ teil: InspektorTeil) {
        inspektorTeil = teil
        inspektorOffen = true
    }

    /// Inspektor: Notizen, Hintergrund oder Medien – gewählt über die Knöpfe ganz rechts in der Symbolleiste.
    private var inspektor: some View {
        VStack(spacing: 0) {
            switch inspektorTeil {
            case .befunde:
                if befundeGesamt {
                    BefundeUebersicht(uebersicht: Befundeuebersicht(deck: deck, befunde: befunde.filter { !($0.betrifftDeck && $0.regel == .kontrast) }),
                                      aktuelleSlide: ausgewaehlteSlide) { id in
                        auswahl = .slide(id)
                        befundeGesamt = false
                    }
                } else if let index = ausgewaehlterIndex {
                    let id = deck.slides[index].id
                    BefundePanel(folienTitel: deck.slides[index].folientitel ?? "",
                                 befunde: befunde.filter { $0.slideID == id },
                                 verweisfehler: verweisfehler.filter { $0.slideID == id },
                                 schrittfehler: CodeSchritte.fehler(in: deck.slides[index]),
                                 zeigeUebersicht: { befundeGesamt = true },
                                 zeigeHintergrund: { zeigeInspektor(.hintergrund) })
                } else {
                    ContentUnavailableView("Keine Folie ausgewählt", systemImage: "rectangle.dashed")
                }
            case .medien:
                MedienBereich(deck: $deck, importAnfordern: $medienImport)
            case .notizen, .hintergrund:
                if let index = ausgewaehlterIndex {
                    if inspektorTeil == .notizen {
                        NotizenEditor(notizen: $deck.slides[index].notizen, kennung: deck.slides[index].id)
                    } else {
                        // Format der Folie (ADR 0054); der Hintergrund ist seine letzte Gruppe.
                        FormatBereich(deck: deck, slide: $deck.slides[index],
                                      mediumHinzufuegen: { zeigeInspektor(.medien); medienImport = true })
                    }
                } else {
                    ContentUnavailableView("Keine Folie ausgewählt", systemImage: "rectangle.dashed")
                }
            }
        }
    }

    private func setzeHintergrund(_ hintergrund: Hintergrund, fuer id: Slide.ID) {
        var neu = hintergrund
        // Die gewählte Darstellung (Füllen oder Einpassen) bleibt beim Wechsel des Bildes.
        if let bisher = deck.slides.first(where: { $0.id == id })?.hintergrund, bisher.art == .bild {
            neu.darstellung = bisher.darstellung
        }
        deck.setzeHintergrund(neu, fuer: id)
        AccessibilityNotification.Announcement(String(localized: "Hintergrundbild \(neu.medium ?? "") gesetzt")).post()
    }

    /// Element aus der Galerie: direkt einfügen oder den passenden Dialog öffnen.
    private func waehle(_ element: FolienElement) {
        switch element {
        case .bild: bildDialog = false
        case .bildMitUnterschrift: bildDialog = true
        case .video: videoDialog = true
        case .tabelle: tabellenDialog = true
        case .codeBlock: codeBlockDialog = true
        case .callout: calloutDialog = true
        default: if let html = element.html(in: deck) { fuegeEin(html) }
        }
    }

    /// Fügt HTML an der zuletzt gesetzten Cursorposition der Slide ein (ohne Cursor am Ende),
    /// setzt den Cursor dahinter und zeigt das HTML-Feld.
    private func fuegeEin(_ html: String) {
        guard let id = zielSlide, let slide = deck.slides.first(where: { $0.id == id }) else { return }
        let ergebnis = Einfuegen.fuegeEin(html, in: slide.html, cursor: editor.cursor[id])
        editor.cursor[id] = ergebnis.cursor
        editor.anfrage = .init(slideID: id, cursor: ergebnis.cursor)
        auswahl = .slide(id)
        deck.setzeHTML(ergebnis.html, fuer: id)
    }

    /// Neue Slides entstehen nur aus einer Vorlage: öffnet die Galerie.
    private func neueSlide(nach bezug: Slide.ID?) {
        vorlagenBezug = bezug
        vorlagenGalerie = true
    }

    /// Werkzeugleiste: links die Folie, dann Inhalt & Gestaltung, dann Ausgabe, rechts die Medien.
    /// Kurzbefehle stehen in der Menüleiste (DeckBefehle), damit sie nicht doppelt belegt sind.
    @ToolbarContentBuilder
    private var werkzeugleiste: some ToolbarContent {
        ToolbarItem(placement: .navigation) {
            Button("Neue Folie", systemImage: "plus.rectangle") {
                neueSlide(nach: zielSlide)
            }
            .help("Neue Folie aus einer Vorlage nach der ausgewählten (⌥⌘N)")
            .popover(isPresented: $vorlagenGalerie, arrowEdge: .bottom) {
                VorlagenGalerie(deck: deck) { vorlage in
                    vorlagenGalerie = false
                    if vorlage.brauchtBild {
                        vollbildDialog = true
                        return
                    }
                    auswahl = .slide(deck.neueSlide(nach: vorlagenBezug, vorlage: vorlage))
                }
            }
        }

        // Mitte: alles zum Bauen, Vorführen und Weitergeben.
        ToolbarItemGroup(placement: .principal) {
            Button("Einfügen", systemImage: "plus.square.on.square") {
                elementGalerie = true
            }
            .disabled(zielSlide == nil)
            .help("Element an der Cursorposition einfügen: Liste, Bild, Tabelle, Code-Block … (⌥⌘E, Code-Block direkt ⌥⌘K)")
            .popover(isPresented: $elementGalerie, arrowEdge: .bottom) {
                ElementGalerie(deck: deck) { element in
                    elementGalerie = false
                    // Dialoge erst nach dem Schließen des Popovers öffnen.
                    DispatchQueue.main.async { waehle(element) }
                }
            }
            ThemeMenue(deck: $deck)
            Button("Präsentieren", systemImage: "play.fill") { starteVortrag() }
                .disabled(deck.slides.isEmpty)
                .help("Präsentieren ab der ausgewählten Folie (⌥⌘P)")
            Button("Teilen", systemImage: "square.and.arrow.up") { kopieSenden = true }
                .disabled(deck.slides.isEmpty)
                .help("Als HTML oder PDF sichern oder per Mail, Nachrichten, AirDrop senden")
        }

        // Ganz rechts, wie bei Keynote: Jeder Knopf zeigt seinen Teil im Inspektor; nochmals klicken blendet ihn aus.
        ToolbarItemGroup(placement: .primaryAction) {
            ForEach(InspektorTeil.allCases, id: \.self) { teil in
                Toggle(isOn: Binding(get: { inspektorOffen && inspektorTeil == teil },
                                     set: { an in if an { zeigeInspektor(teil) } else { inspektorOffen = false } })) {
                    if teil == .befunde { befundeKnopf } else { Label(teil.name, systemImage: teil.symbol) }
                }
                .toggleStyle(.button)
                .help(teil.hilfe)
            }
        }
    }

    /// Knopf „Befunde“: Symbol für Barrierefreiheit mit Zähler für das ganze Deck – rot bei Verstößen, orange bei
    /// „Hinweis“ (ADR 0031, 0039). Der Zähler ist nur Schmuck; für VoiceOver und als Tooltip nennt der Titel die Stufe in Worten.
    private var befundeKnopf: some View {
        // Aus den zwischengespeicherten Befunden: Der Knopf wird bei jedem Neuaufbau gezeichnet.
        let alleBefunde = befunde
        let verstoesse = Vortrag.offeneProbleme(in: deck, befunde: alleBefunde)
        let zuPruefen = Vortrag.zuPruefen(befunde: alleBefunde)
        // Ein rotes Badge mit allen Befunden, wie bei Zählern üblich; die Stufen nennt der Titel (und der Reiter) in Worten.
        let anzahl = verstoesse + zuPruefen
        let teile = [
            verstoesse == 0 ? nil : (verstoesse == 1 ? String(localized: "1 Verstoß") : String(localized: "\(verstoesse) Verstöße")),
            zuPruefen == 0 ? nil : (zuPruefen == 1 ? String(localized: "1 Hinweis") : String(localized: "\(zuPruefen) Hinweise")),
        ].compactMap { $0 }
        let titel = teile.isEmpty ? InspektorTeil.befunde.name : teile.joined(separator: ", ")
        return Label {
            Text(titel)
        } icon: {
            Image(systemName: "text.page.badge.magnifyingglass")
                .overlay(alignment: .topTrailing) {
                    if anzahl > 0 {
                        Text("\(anzahl)")
                            .font(.system(size: 9, weight: .bold)).monospacedDigit()
                            .foregroundStyle(.white)
                            .padding(.horizontal, 4)
                            .background(.red, in: .capsule)
                            .offset(x: 8, y: -6)
                            .accessibilityHidden(true)
                    }
                }
        }
        .labelStyle(.iconOnly)
    }

    private func praesentiere() {
        let bindung = $deck
        let start = deck.slides.firstIndex { $0.id == zielSlide }.map { $0 + 1 } ?? 1
        Praesentation.starte(deck: { bindung.wrappedValue }, abFolie: start)
    }

    /// Macht dieses Deck für den Agent erreichbar. Er liest und schreibt immer den aktuellen Stand,
    /// damit der Nutzer gleichzeitig weiterarbeiten kann (ADR 0002, 0005).
    private func meldeBeimAgent() {
        guard agentFenster == nil else { return }
        let bindung = $deck
        let auswahlBindung = $auswahl
        let fenster = DeckFenster(
            lesen: { bindung.wrappedValue },
            schreiben: { bindung.wrappedValue = $0 },
            auswahl: {
                if case .slide(let id) = auswahlBindung.wrappedValue { id } else { nil }
            })
        let hinweisBindung = $agentHinweis
        fenster.aktivitaet = { text, veraendert in
            let hinweis = AgentHinweis(text: text, veraendert: veraendert)
            hinweisBindung.wrappedValue = hinweis
            if veraendert, UserDefaults.standard.object(forKey: Einstellung.agentMarkierung) as? Bool ?? true {
                AccessibilityNotification.Announcement(String(localized: "Claude: \(text)")).post()
            }
            // Hinweis verschwindet kurz nach der letzten Aktivität.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(3))
                if hinweisBindung.wrappedValue?.id == hinweis.id { hinweisBindung.wrappedValue = nil }
            }
        }
        agentFenster = fenster
        MCPAnbindung.shared.melde(fenster)
        MCPAnbindung.shared.aktiviere(fenster.id)
    }
}

// MARK: - Seitenleiste

private struct Seitenleiste: View {
    @Binding var deck: Deck
    @Binding var auswahl: SeitenleistenAuswahl?
    let zielSlide: Slide.ID?
    /// Öffnet die Vorlagen-Galerie für eine neue Slide nach der angegebenen.
    let neueSlide: (Slide.ID?) -> Void
    let befunde: [Befund]
    let verweisfehler: [Verweisfehler]
    /// Beim Öffnen hat die Folienliste den Fokus: Die Auswahl erscheint in der Akzentfarbe, und die Pfeiltasten wirken sofort.
    @FocusState private var listeFokussiert: Bool

    /// Deck-Befunde, die nicht das Theme betreffen (z. B. Sprache) – Kontrast zeigt der Theme-Hinweisbalken.
    private var deckBefunde: [Befund] { befunde.filter { $0.betrifftDeck && $0.regel != .kontrast } }

    var body: some View {
        List(selection: $auswahl) {
            if !deckBefunde.isEmpty {
                Section("Deck") {
                    ForEach(Array(deckBefunde.enumerated()), id: \.offset) { _, befund in
                        Label(befund.meldung, systemImage: befund.stufe.symbol)
                            .foregroundStyle(befund.stufe == .verstoss ? Color.red : Color.orange)
                            .font(.callout)
                            .selectionDisabled()
                            .accessibilityLabel("Deck-Befund, \(befund.stufe.name), Regel \(befund.regel.info.titel): \(befund.meldung)")
                    }
                }
            }
            Section("Folien") {
                ForEach(Array(deck.slides.enumerated()), id: \.element.id) { index, slide in
                    FolienZeile(nummer: index + 1, slide: slide, deck: deck,
                                verstoesse: befunde.verstoesse.filter { $0.slideID == slide.id }.count,
                                zuPruefen: befunde.zuPruefen.filter { $0.slideID == slide.id }.count,
                                verweisfehlerAnzahl: verweisfehler.filter { $0.slideID == slide.id }.count)
                        .tag(SeitenleistenAuswahl.slide(slide.id))
                        .contextMenu {
                            Button("Neue Folie danach …") { neueSlide(slide.id) }
                            Divider()
                            Button("Nach oben") { deck.rueckeSlide(slide.id, um: -1) }
                                .disabled(index == 0)
                            Button("Nach unten") { deck.rueckeSlide(slide.id, um: 1) }
                                .disabled(index == deck.slides.count - 1)
                            Divider()
                            Button("Löschen", role: .destructive) { loescheSlide(slide.id) }
                        }
                }
                .onMove { quellen, ziel in deck.verschiebeSlides(von: quellen, nach: ziel) }
            }
        }
        .focused($listeFokussiert)
        .onAppear { DispatchQueue.main.async { listeFokussiert = true } }
        .navigationTitle("Folien")
        .onDeleteCommand {
            if case .slide(let id) = auswahl { loescheSlide(id) }
        }
    }

    /// Löscht eine Slide und wählt danach die benachbarte aus.
    private func loescheSlide(_ id: Slide.ID) {
        guard let index = deck.slides.firstIndex(where: { $0.id == id }) else { return }
        deck.loescheSlide(id)
        if auswahl == .slide(id) {
            let nachbar = deck.slides.indices.contains(index) ? deck.slides[index].id : deck.slides.last?.id
            auswahl = nachbar.map { .slide($0) }
        }
    }
}

/// Eine Folie in der Seitenleiste: Nummer und Vorschaubild wie bei Keynote, Hinweise als Abzeichen.
private struct FolienZeile: View {
    let nummer: Int
    let slide: Slide
    let deck: Deck
    /// Nachgewiesene Verstöße (rot) und Befunde „Hinweis“ (orange) – getrennt, mit eigenem Symbol (ADR 0031).
    let verstoesse: Int
    let zuPruefen: Int
    let verweisfehlerAnzahl: Int

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            Text("\(nummer)")
                .font(.callout.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(minWidth: 18, alignment: .trailing)
            FolienBild(html: FolienDokumentCache.geteilt.html(fuer: slide, nummer: nummer, in: deck), medien: deck.medienFuerAnzeige)
                .clipShape(.rect(cornerRadius: 4))
                .overlay {
                    RoundedRectangle(cornerRadius: 4).strokeBorder(Color.secondary.opacity(0.35), lineWidth: 1)
                }
                .overlay(alignment: .bottomTrailing) { abzeichen.padding(4) }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(zeilenLabel)
    }

    @ViewBuilder
    private var abzeichen: some View {
        HStack(spacing: 4) {
            if verweisfehlerAnzahl > 0 {
                Label("\(verweisfehlerAnzahl)", systemImage: "photo.badge.exclamationmark")
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(.red, in: .capsule)
            }
            if verstoesse > 0 {
                Label("\(verstoesse)", systemImage: Befund.Stufe.verstoss.symbol)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(.red, in: .capsule)
            }
            if zuPruefen > 0 {
                Label("\(zuPruefen)", systemImage: Befund.Stufe.zuPruefen.symbol)
                    .foregroundStyle(.black)
                    .padding(.horizontal, 5).padding(.vertical, 1)
                    .background(.orange, in: .capsule)
            }
        }
        .font(.caption2.weight(.semibold))
        .labelStyle(.titleAndIcon)
    }

    private var zeilenLabel: String {
        var label = String(localized: "Folie \(nummer): \(slide.folientitel ?? String(localized: "ohne Folientitel"))")
        if verstoesse > 0 {
            label += ", " + (verstoesse == 1 ? String(localized: "1 Verstoß") : String(localized: "\(verstoesse) Verstöße"))
        }
        if zuPruefen > 0 {
            label += ", " + (zuPruefen == 1 ? String(localized: "1 Hinweis") : String(localized: "\(zuPruefen) Hinweise"))
        }
        if verweisfehlerAnzahl > 0 {
            label += ", " + String(localized: "\(verweisfehlerAnzahl) Verweisfehler")
        }
        return label
    }
}

// MARK: - Bearbeitung einer Slide

/// Teile des Inspektors rechts.
enum InspektorTeil: String, CaseIterable {
    case befunde, notizen, hintergrund, medien

    var name: String {
        switch self {
        case .befunde: String(localized: "Befunde")
        case .notizen: String(localized: "Notizen")
        case .hintergrund: String(localized: "Format")
        case .medien: String(localized: "Medien")
        }
    }

    var symbol: String {
        switch self {
        case .befunde: "text.page.badge.magnifyingglass"
        case .notizen: "note.text"
        case .hintergrund: "paintbrush"
        case .medien: "photo.on.rectangle.angled"
        }
    }

    var hilfe: String {
        switch self {
        case .befunde: String(localized: "Befunde der Folie rechts zeigen oder ausblenden (⌥⌘1)")
        case .notizen: String(localized: "Speaker Notes der Folie rechts zeigen oder ausblenden (⌥⌘2)")
        case .hintergrund: String(localized: "Format der Folie rechts zeigen oder ausblenden (⌥⌘3)")
        case .medien: String(localized: "Medien des Decks rechts zeigen oder ausblenden (⌥⌘4)")
        }
    }

    var kurzbefehl: KeyEquivalent {
        switch self {
        case .befunde: "1"
        case .notizen: "2"
        case .hintergrund: "3"
        case .medien: "4"
        }
    }
}

private struct SlideBearbeitung: View {
    let deck: Deck
    @Binding var slide: Slide
    let editor: EditorZustand
    let setzeHintergrund: (String) -> Void
    let mediumHinzufuegen: () -> Void
    @State private var vorschauZiel = false
    /// Schritt der Code-Hervorhebung in der Vorschau; 0 = keine Hervorhebung.
    @State private var schritt = 0

    private var schritte: [CodeSchritte.Schritt] { CodeSchritte.schritte(in: slide) }

    var body: some View {
        VSplitView {
            VStack(spacing: 0) {
                // Die Leiste behält ihren Platz auch ohne Schritte: Sonst schrumpft die Vorschau beim Wechsel auf eine Code-Folie
                // erst und wird danach neu gezeichnet.
                schrittLeiste
                    .opacity(schritte.isEmpty ? 0 : 1)
                    .accessibilityHidden(schritte.isEmpty)
                    .allowsHitTesting(!schritte.isEmpty)
                    .disabled(schritte.isEmpty)
                SlideVorschau(html: FolienGeruest.dokument(fuer: slide, in: deck, platzhalter: true),
                              medien: deck.medienFuerAnzeige,
                              hervorhebung: schritt >= 1 && schritt <= schritte.count ? schritte[schritt - 1] : nil)
                    .aspectRatio(CGFloat(FolienGeruest.breite) / CGFloat(FolienGeruest.hoehe),
                                 contentMode: .fit)
                    // Abgerundete Ecken, gleichmäßige Kante und weicher Schatten, damit sich eine helle Folie vom Fenster abhebt
                    // (nur im Editor, nicht beim Präsentieren).
                    .clipShape(.rect(cornerRadius: 6))
                    .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 1).allowsHitTesting(false) }
                    .shadow(color: .black.opacity(0.14), radius: 10, y: 3)
                    .overlay {
                        if vorschauZiel {
                            RoundedRectangle(cornerRadius: 4)
                                .strokeBorder(Color.accentColor, lineWidth: 4)
                                .overlay {
                                    Label("Als Hintergrundbild setzen", systemImage: "photo.artframe")
                                        .padding(8)
                                        .background(.regularMaterial, in: .capsule)
                                }
                                .allowsHitTesting(false)
                        }
                    }
                    // Medium aus dem Medien-Bereich auf die Vorschau ziehen: Hintergrundbild der Folie.
                    .dropDestination(for: String.self) { inhalte, _ in
                        guard                               let name = inhalte.first.flatMap(Self.medium(aus:)), deck.medien[name] != nil else { return false }
                        setzeHintergrund(name)
                        return true
                    } isTargeted: { vorschauZiel = $0 }
                    .padding()
            }
            .frame(maxWidth: .infinity, minHeight: 180)

            // Das HTML steht immer unter der Vorschau; Notizen und Hintergrund sind im Inspektor.
            HTMLEditorFeld(text: $slide.html, kennung: slide.id, editor: editor)
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                .overlay(alignment: .topTrailing) {
                    // Rückt das HTML nach seiner Verschachtelung ein – ändert sonst nichts (ADR 0036).
                    Button("HTML einrücken", systemImage: "increase.indent") { editor.einrueckenAnfrage = slide.id }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .keyboardShortcut("i", modifiers: [.control, .command])
                        .help("HTML einrücken (⌃⌘I)")
                        .padding(.top, 6)
                        .padding(.trailing, 18)
                }
                .padding()
            .frame(minHeight: 160)
        }
        .onChange(of: slide.id) { _, _ in schritt = 0 }
        .onChange(of: schritte.count) { _, anzahl in schritt = min(schritt, anzahl) }
    }

    /// Schritte der Code-Hervorhebung durchklicken; jeder Schritt wird für VoiceOver angesagt.
    private var schrittLeiste: some View {
        HStack {
            Button("Vorheriger Schritt", systemImage: "chevron.left") { gehe(zu: schritt - 1) }
                .disabled(schritt == 0)
                .keyboardShortcut(.leftArrow, modifiers: [.command, .option])
            Text(schritt == 0 ? "Code-Schritte: \(schritte.count)" : "Schritt \(schritt) von \(schritte.count)")
                .monospacedDigit()
                .frame(minWidth: 150)
            Button("Nächster Schritt", systemImage: "chevron.right") { gehe(zu: schritt + 1) }
                .disabled(schritt >= schritte.count)
                .keyboardShortcut(.rightArrow, modifiers: [.command, .option])
        }
        .labelStyle(.iconOnly)
        .padding(.top, 8)
        .help("Schritte der Code-Hervorhebung durchklicken (⌥⌘← / ⌥⌘→)")
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Code-Schritte")
    }

    private func gehe(zu neu: Int) {
        schritt = max(0, min(neu, schritte.count))
        let ansage = schritt == 0
            ? String(localized: "Keine Hervorhebung")
            : String(localized: "Schritt \(schritt) von \(schritte.count): \(CodeSchritte.beschreibung(schritte[schritt - 1].zeilen, sprache: AppSprache.code))")
        AccessibilityNotification.Announcement(ansage).post()
    }
}

// MARK: - Agent-Aktivität

/// Was der Agent zuletzt getan hat; nie nur Farbe: Rahmen, Text und Ansage zusammen.
struct AgentHinweis: Equatable {
    let id = UUID()
    let text: String
    let veraendert: Bool
}

/// Blau der Fenstermarkierung. Dunkel genug, dass weißer Text in der Pille mindestens 4,5 : 1 erreicht (WCAG 1.4.3).
private let agentBlau = Color(red: 0.0, green: 0.31, blue: 0.80)

/// Farbiger Rahmen um das Fenster, solange der Agent arbeitet.
private struct AgentRahmen: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .strokeBorder(agentBlau, lineWidth: 4)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Text zur Aktivität, z. B. „Claude: Folie 3 geändert“.
private struct AgentPille: View {
    let hinweis: AgentHinweis

    var body: some View {
        Label("Claude: \(hinweis.text)", systemImage: "sparkles")
            .font(.callout.weight(.medium))
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(agentBlau, in: .capsule)
            .shadow(radius: 4, y: 2)
            .allowsHitTesting(false)
    }
}

extension SlideBearbeitung {
    /// Medium aus gezogenem Bild-HTML (`<img src="medien/…">`).
    static func medium(aus html: String) -> String? {
        guard let treffer = html.firstMatch(of: /src="(medien\/[^"]+)"/) else { return nil }
        return Verweispruefung.mediumName(aus: htmlDekodiertOeffentlich(String(treffer.1)))
    }

    private static func htmlDekodiertOeffentlich(_ text: String) -> String {
        text.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&quot;", with: "\"")
    }
}

/// Schleier über dem Fenster hinter einem Dialog. Er fängt keine Klicks ab (das Sheet sperrt sie ohnehin) und ist für VoiceOver unsichtbar.
private struct Abdunklung: View {
    let sichtbar: Bool
    @Environment(\.colorScheme) private var farbschema
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    var body: some View {
        Color.black
            .opacity(sichtbar ? (farbschema == .dark ? 0.40 : 0.28) : 0)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .animation(wenigBewegung ? nil : .easeInOut(duration: 0.2), value: sichtbar)
    }
}
