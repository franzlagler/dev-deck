import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// What is selected in the sidebar.
enum SeitenleistenAuswahl: Hashable {
    case slide(Slide.ID)
}

/// Main window of a deck: on the left the slides as thumbnails, in the middle the editing,
/// on the right the collapsible media.
struct DeckView: View {
    @Binding var deck: Deck
    /// Saved deck file for "Teilen"; `nil` as long as the deck was never saved.
    var dateiURL: URL? = nil
    @State private var auswahl: SeitenleistenAuswahl?
    /// "Befunde" tab: overall overview instead of the slide's Befunde. A new slide selection switches back.
    @State private var befundeGesamt = false
    /// Most recently selected slide – reference for new slides and the start of the talk.
    @State private var letzteSlide: Slide.ID?
    /// Is the media area on the right expanded?
    /// Inspector on the right: notes, background and media of the slide.
    @SceneStorage("inspektorOffen") private var inspektorOffen = false
    @SceneStorage("inspektorTeil") private var inspektorTeil = InspektorTeil.befunde
    @State private var codeBlockDialog = false
    /// Inserting elements at the cursor position (Scheibe 18).
    @State private var editor = EditorZustand()
    @State private var elementGalerie = false
    @State private var bildDialog: Bool?   // true = with caption
    @State private var videoDialog = false
    @State private var tabellenDialog = false
    @State private var calloutDialog = false
    /// Theme library as a modal over this window.
    @State private var themesOffen = false
    /// Einfügen ▸ Medium hinzufügen: opens the media area and there the file picker.
    @State private var medienImport = false
    /// Teilen ▸ Kopie senden … (choose format, then Mail, Messages, AirDrop …)
    @State private var kopieSenden = false
    @State private var praesentierenWarnung = false
    /// Number of open problems when the talk starts – only for the warning message; it is not computed on every rebuild.
    @State private var offeneProblemeBeimStart = 0
    /// Open Vorlagen gallery and the slide after which the new one is inserted.
    @State private var vorlagenGalerie = false
    /// Vorlage "Vollbild" chosen: first choose the image, then the slide is created (ADR 0027).
    @State private var vollbildDialog = false
    @State private var vorlagenBezug: Slide.ID?
    @State private var agentFenster: DeckFenster?
    /// What the agent is doing right now – for frame, note and announcement (setting "Fenster markieren").
    @State private var agentHinweis: AgentHinweis?
    @AppStorage(Einstellung.agentMarkierung) private var agentMarkierung = true
    @Environment(\.controlActiveState) private var fensterZustand
    @Environment(\.openWindow) private var oeffneFenster

    /// Remembers the Befunde of each slide: While typing, only the changed slide is re-checked, not the whole deck.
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

    /// Window structure: slides, editing, media, toolbar and agent marker.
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
        // The Theme management lives in the window, not as a sheet: Toolbar and content behind it are locked while it is open.
        .disabled(themesOffen)
        .overlay { if agentMarkierung, agentHinweis != nil { AgentRahmen() } }
        .overlay(alignment: .bottom) {
            if agentMarkierung, let agentHinweis { AgentPille(hinweis: agentHinweis).padding(.bottom, 14) }
        }
        .animation(.easeInOut(duration: 0.2), value: agentHinweis?.id)
        .overlay { Abdunklung(sichtbar: modalOffen) }
    }

    /// A dialog (sheet) or the Theme management is open: The deck window behind it is dimmed, as in Keynote.
    private var modalOffen: Bool {
        codeBlockDialog || bildDialog != nil || vollbildDialog || kopieSenden || tabellenDialog || calloutDialog || videoDialog || themesOffen
    }

    /// Dialogs, exports and lifecycle – separated so that the compiler checks the structure in a reasonable time.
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
            // The class reference shows examples in the Theme of the active deck.
            if zustand == .key { ZuletztAktivesDeck.shared.theme = deck.theme }
        }
        .onChange(of: deck.theme) { _, neu in
            if fensterZustand == .key { ZuletztAktivesDeck.shared.theme = neu }
        }
        .onChange(of: auswahl) { alt, neu in
            if case .slide(let id) = neu { letzteSlide = id }
            befundeGesamt = false
            // Setting "HTML beim Verlassen der Folie einrücken": indent the slide being left according to its nesting.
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

    /// Everything the toolbar can do, also for the menu bar (with the same shortcuts there).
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

    /// Deletes the target slide and then selects the neighboring one.
    private func loescheZielFolie() {
        guard let id = zielSlide, let index = deck.slides.firstIndex(where: { $0.id == id }) else { return }
        deck.loescheSlide(id)
        let nachbar = deck.slides.indices.contains(index) ? deck.slides[index].id : deck.slides.last?.id
        auswahl = nachbar.map { .slide($0) }
    }

    /// Selected slide: Each one can have a background image (ADR 0015).
    private func zeigeInspektor(_ teil: InspektorTeil) {
        inspektorTeil = teil
        inspektorOffen = true
    }

    /// Inspector: notes, background or media – chosen via the buttons at the far right of the toolbar.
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
                        // Format of the slide (ADR 0054); the background is its last group.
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
        // The chosen presentation (fill or fit) is kept when the image changes.
        if let bisher = deck.slides.first(where: { $0.id == id })?.hintergrund, bisher.art == .bild {
            neu.darstellung = bisher.darstellung
        }
        deck.setzeHintergrund(neu, fuer: id)
        AccessibilityNotification.Announcement(String(localized: "Hintergrundbild \(neu.medium ?? "") gesetzt")).post()
    }

    /// Element from the gallery: insert directly or open the matching dialog.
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

    /// Inserts HTML at the slide's most recently set cursor position (at the end if there is no cursor),
    /// puts the cursor after it and shows the HTML field.
    private func fuegeEin(_ html: String) {
        guard let id = zielSlide, let slide = deck.slides.first(where: { $0.id == id }) else { return }
        let ergebnis = Einfuegen.fuegeEin(html, in: slide.html, cursor: editor.cursor[id])
        editor.cursor[id] = ergebnis.cursor
        editor.anfrage = .init(slideID: id, cursor: ergebnis.cursor)
        auswahl = .slide(id)
        deck.setzeHTML(ergebnis.html, fuer: id)
    }

    /// New slides are only created from a Vorlage: opens the gallery.
    private func neueSlide(nach bezug: Slide.ID?) {
        vorlagenBezug = bezug
        vorlagenGalerie = true
    }

    /// Toolbar: on the left the slide, then content & design, then output, on the right the media.
    /// Shortcuts are in the menu bar (DeckBefehle) so that they are not bound twice.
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

        // Middle: everything for building, presenting and sharing.
        ToolbarItemGroup(placement: .principal) {
            Button("Einfügen", systemImage: "plus.square.on.square") {
                elementGalerie = true
            }
            .disabled(zielSlide == nil)
            .help("Element an der Cursorposition einfügen: Liste, Bild, Tabelle, Code-Block … (⌥⌘E, Code-Block direkt ⌥⌘K)")
            .popover(isPresented: $elementGalerie, arrowEdge: .bottom) {
                ElementGalerie(deck: deck) { element in
                    elementGalerie = false
                    // Open dialogs only after the popover has closed.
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

        // At the far right, as in Keynote: Each button shows its part in the inspector; clicking again hides it.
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

    /// "Befunde" button: accessibility symbol with a counter for the whole deck – red for violations, orange for
    /// "Hinweis" (ADR 0031, 0039). The counter is decoration only; for VoiceOver and as a tooltip the title names the level in words.
    private var befundeKnopf: some View {
        // From the cached Befunde: The button is drawn on every rebuild.
        let alleBefunde = befunde
        let verstoesse = Vortrag.offeneProbleme(in: deck, befunde: alleBefunde)
        let zuPruefen = Vortrag.zuPruefen(befunde: alleBefunde)
        // A red badge with all Befunde, as is usual for counters; the title (and the tab) name the levels in words.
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

    /// Makes this deck reachable for the agent. It always reads and writes the current state,
    /// so that the user can keep working at the same time (ADR 0002, 0005).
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
            // The note disappears shortly after the last activity.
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

// MARK: - Sidebar

private struct Seitenleiste: View {
    @Binding var deck: Deck
    @Binding var auswahl: SeitenleistenAuswahl?
    let zielSlide: Slide.ID?
    /// Opens the Vorlagen gallery for a new slide after the given one.
    let neueSlide: (Slide.ID?) -> Void
    let befunde: [Befund]
    let verweisfehler: [Verweisfehler]
    /// On opening, the slide list has focus: The selection appears in the accent color, and the arrow keys work immediately.
    @FocusState private var listeFokussiert: Bool

    /// Deck Befunde that do not concern the Theme (e.g. language) – contrast is shown by the Theme notice bar.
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

    /// Deletes a slide and then selects the neighboring one.
    private func loescheSlide(_ id: Slide.ID) {
        guard let index = deck.slides.firstIndex(where: { $0.id == id }) else { return }
        deck.loescheSlide(id)
        if auswahl == .slide(id) {
            let nachbar = deck.slides.indices.contains(index) ? deck.slides[index].id : deck.slides.last?.id
            auswahl = nachbar.map { .slide($0) }
        }
    }
}

/// A slide in the sidebar: number and thumbnail as in Keynote, notices as badges.
private struct FolienZeile: View {
    let nummer: Int
    let slide: Slide
    let deck: Deck
    /// Proven violations (red) and Befunde "Hinweis" (orange) – separate, with their own symbol (ADR 0031).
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

// MARK: - Editing a slide

/// Parts of the inspector on the right.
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
    /// Step of the code highlighting in the preview; 0 = no highlighting.
    @State private var schritt = 0

    private var schritte: [CodeSchritte.Schritt] { CodeSchritte.schritte(in: slide) }

    var body: some View {
        VSplitView {
            VStack(spacing: 0) {
                // The bar keeps its place even without steps: Otherwise the preview shrinks when switching to a code slide
                // first and is only redrawn afterwards.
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
                    // Rounded corners, even edge and soft shadow so that a light slide stands out from the window
                    // (only in the editor, not while presenting).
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
                    // Drag a medium from the media area onto the preview: background image of the slide.
                    .dropDestination(for: String.self) { inhalte, _ in
                        guard                               let name = inhalte.first.flatMap(Self.medium(aus:)), deck.medien[name] != nil else { return false }
                        setzeHintergrund(name)
                        return true
                    } isTargeted: { vorschauZiel = $0 }
                    .padding()
            }
            .frame(maxWidth: .infinity, minHeight: 180)

            // The HTML is always below the preview; notes and background are in the inspector.
            HTMLEditorFeld(text: $slide.html, kennung: slide.id, editor: editor)
                .clipShape(.rect(cornerRadius: 6))
                .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.separator) }
                .overlay(alignment: .topTrailing) {
                    // Indents the HTML according to its nesting – changes nothing else (ADR 0036).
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

    /// Click through the steps of the code highlighting; each step is announced for VoiceOver.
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

// MARK: - Agent activity

/// What the agent did last; never color alone: frame, text and announcement together.
struct AgentHinweis: Equatable {
    let id = UUID()
    let text: String
    let veraendert: Bool
}

/// Blue of the window marker. Dark enough that white text in the pill reaches at least 4.5 : 1 (WCAG 1.4.3).
private let agentBlau = Color(red: 0.0, green: 0.31, blue: 0.80)

/// Colored frame around the window while the agent is working.
private struct AgentRahmen: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 12)
            .strokeBorder(agentBlau, lineWidth: 4)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Text for the activity, e.g. "Claude: Folie 3 geändert".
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
    /// Medium from dragged image HTML (`<img src="medien/…">`).
    static func medium(aus html: String) -> String? {
        guard let treffer = html.firstMatch(of: /src="(medien\/[^"]+)"/) else { return nil }
        return Verweispruefung.mediumName(aus: htmlDekodiertOeffentlich(String(treffer.1)))
    }

    private static func htmlDekodiertOeffentlich(_ text: String) -> String {
        text.replacingOccurrences(of: "&amp;", with: "&").replacingOccurrences(of: "&quot;", with: "\"")
    }
}

/// Veil over the window behind a dialog. It does not intercept clicks (the sheet blocks them anyway) and is invisible to VoiceOver.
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
