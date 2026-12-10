import DevDeckCore
import AppKit
import SwiftUI

/// "Einfügen" like the library in Xcode: search field at the top, below it a slim list by groups.
/// The search field has focus immediately; ↑/↓ change the highlight, Enter inserts the highlighted element.
struct ElementGalerie: View {
    let deck: Deck
    let waehle: (FolienElement) -> Void

    @Environment(\.openWindow) private var oeffneFenster
    @State private var suche = ""
    @State private var markiert: FolienElement?
    /// Only keyboard and search scroll to the highlight – hovering with the mouse does not.
    @State private var scrollZiel: FolienElement?
    @FocusState private var suchfeldAktiv: Bool
    @State private var klassenHover = false

    private var treffer: [FolienElement] { FolienElement.suche(suche) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Element suchen", text: $suche)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($suchfeldAktiv)
                    .onSubmit { if let element = markiert ?? treffer.first { waehle(element) } }
                    .onKeyPress(.downArrow) { bewege(1); return .handled }
                    .onKeyPress(.upArrow) { bewege(-1); return .handled }
                    .accessibilityLabel("Element suchen")
                    .accessibilityHint("Pfeiltasten wählen, Enter fügt ein")
                // Look up classes: to the right of the search field, where you search anyway.
                Button("Klassen nachschlagen", systemImage: "book") { oeffneFenster(id: KlassenReferenz.fensterID) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    // Hover: a backdrop behind the symbol and a stronger color – so you can tell it is a button.
                    .foregroundStyle(klassenHover ? Color.primary : Color.secondary)
                    .padding(5)
                    .background(klassenHover ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Color.clear), in: .rect(cornerRadius: 6))
                    .contentShape(.rect(cornerRadius: 6))
                    .onHover { klassenHover = $0 }
                    .help("Klassen nachschlagen (⌥⌘R)")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider()

            if treffer.isEmpty {
                Text("Kein Element gefunden")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { leser in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(FolienElement.gruppen, id: \.self) { gruppe in
                                let elemente = treffer.filter { $0.gruppe == gruppe }
                                if !elemente.isEmpty {
                                    Text(FolienElement.gruppenName(gruppe))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 10)
                                        .padding(.top, 10)
                                        .padding(.bottom, 2)
                                        .accessibilityAddTraits(.isHeader)
                                    ForEach(elemente, id: \.self) { element in
                                        ElementZeile(element: element, markiert: element == aktuell) { waehle(element) }
                                            .id(element)
                                            .onHover { if $0 { markiert = element } }
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: scrollZiel) { _, neu in
                        // Without an anchor: only as far as needed for the row to be visible.
                        if let neu { withAnimation(.easeOut(duration: 0.12)) { leser.scrollTo(neu) } }
                    }
                }
            }
        }
        .frame(width: 380, height: 460)
        .onAppear { suchfeldAktiv = true }
        .onChange(of: suche) { _, _ in
            markiert = treffer.first
            scrollZiel = treffer.first
            let anzahl = treffer.count
            AccessibilityNotification.Announcement(anzahl == 1 ? String(localized: "1 Element") : String(localized: "\(anzahl) Elemente")).post()
        }
    }

    /// Highlighted element: the chosen one, provided it is still among the matches, otherwise the first match.
    private var aktuell: FolienElement? {
        if let markiert, treffer.contains(markiert) { return markiert }
        return treffer.first
    }

    private func bewege(_ schritt: Int) {
        guard !treffer.isEmpty else { return }
        let index = aktuell.flatMap { treffer.firstIndex(of: $0) } ?? 0
        markiert = treffer[min(max(index + schritt, 0), treffer.count - 1)]
        scrollZiel = markiert
        if let markiert { AccessibilityNotification.Announcement(markiert.name).post() }
    }
}

/// A row: symbol, name and description; highlighted in the accent color as in Spotlight.
private struct ElementZeile: View {
    let element: FolienElement
    let markiert: Bool
    let waehle: () -> Void

    var body: some View {
        Button(action: waehle) {
            HStack(spacing: 10) {
                // Neutral as in Xcode and Finder; accent color only for the highlighted row.
                Image(systemName: ElementSymbol.name(element))
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 30, height: 30)
                    .foregroundStyle(markiert ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary))
                    .background(markiert ? AnyShapeStyle(Color.white.opacity(0.22)) : AnyShapeStyle(.quaternary),
                                in: .rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    Text(element.name)
                        .font(.body.weight(.medium))
                    Text(element.beschreibung)
                        .font(.caption)
                        .foregroundStyle(markiert ? Color.white.opacity(0.85) : Color.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if element.brauchtDialog {
                    Text("…").font(.callout).foregroundStyle(markiert ? Color.white.opacity(0.85) : Color.secondary)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(markiert ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(markiert ? Color.accentColor : Color.clear, in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(element.hinweis ?? element.beschreibung)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(element.name), \(element.beschreibung)")
        .accessibilityHint(element.brauchtDialog ? "Öffnet einen Dialog" : "Fügt an der Cursorposition ein")
        .accessibilityAddTraits(markiert ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { waehle() }
    }
}

/// SF Symbol per element.
enum ElementSymbol {
    static func name(_ element: FolienElement) -> String {
        switch element {
        case .liste: "list.bullet"
        case .nummerierteListe: "list.number"
        case .beschreibungsliste: "character.book.closed"
        case .zitat: "quote.opening"
        case .bild: "photo"
        case .bildMitUnterschrift: "text.below.photo"
        case .video: "play.rectangle"
        case .tabelle: "tablecells"
        case .codeBlock: "curlybraces"
        case .kasten: "square"
        case .callout: "exclamationmark.bubble"
        case .ablauf: "arrow.right"
        case .gruppe: "square.grid.2x2"
        case .hierarchie: "arrow.triangle.branch"
        case .balkendiagramm: "chart.bar"
        case .donutdiagramm: "chart.pie"
        case .zyklus: "arrow.triangle.2.circlepath"
        case .matrix: "square.grid.2x2"
        case .pyramide: "triangle"
        case .vergleich: "equal"
        case .spalten: "rectangle.split.2x1"
        }
    }
}

/// Insert image: choose a medium; if the text alternative is missing, it is saved right here with the medium.
struct BildDialog: View {
    @Binding var deck: Deck
    let mitUnterschrift: Bool
    let oeffneMedien: () -> Void
    /// Set for the Vorlage "Vollbild": Instead of inserting HTML, a new slide is created (title, medium, caption).
    var alsVollbild: ((String, String, String) -> Void)? = nil
    let einfuegen: (String) -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var medium: String?
    @State private var alternative = ""
    @State private var dekorativ = false
    @State private var unterschrift = ""
    @State private var titel = ""

    private var namen: [String] { deck.medien.keys.filter { Deck.art(vonMedium: $0) == .bild }.sorted() }
    private var hatAlternative: Bool { medium.map { deck.textalternative(vonMedium: $0) != Textalternative() } ?? false }
    private var bereit: Bool {
        guard medium != nil else { return false }
        return hatAlternative || dekorativ || !alternative.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(alsVollbild != nil ? "Vollbild anlegen" : mitUnterschrift ? "Bild mit Bildunterschrift einfügen" : "Bild einfügen")
                .font(.title3.bold())
            if namen.isEmpty {
                ContentUnavailableView {
                    Label("Noch keine Medien", systemImage: "photo")
                } description: {
                    Text("Füge zuerst im Medien-Bereich ein Bild hinzu.")
                } actions: {
                    Button("Medien öffnen") { schliessen(); oeffneMedien() }
                }
            } else {
                Picker("Medium", selection: $medium) {
                    Text("Bitte wählen").tag(String?.none)
                    ForEach(namen, id: \.self) { Text($0).tag(Optional($0)) }
                }
                if let medium, let daten = deck.medien[medium], let bild = NSImage(data: daten) {
                    Image(nsImage: bild).resizable().scaledToFit().frame(maxHeight: 140)
                        .accessibilityHidden(true)
                }
                if medium != nil && !hatAlternative {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Textalternative: Was zeigt das Bild?", text: $alternative, axis: .vertical)
                            .lineLimit(2...4)
                            .disabled(dekorativ)
                        // With Vollbild the image is content, never decoration (ADR 0027).
                        if alsVollbild == nil { Toggle("Rein dekorativ", isOn: $dekorativ) }
                        Text("Wird beim Medium gespeichert und gilt künftig als Vorgabe.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else if let medium {
                    Text("Textalternative: \(deck.textalternative(vonMedium: medium).dekorativ ? "rein dekorativ" : deck.textalternative(vonMedium: medium).text)")
                        .font(.callout).foregroundStyle(.secondary)
                }
                if alsVollbild != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Titel der Folie", text: $titel)
                        Text("Nur für Screenreader und Folienliste – auf der Folie steht das Bild.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if mitUnterschrift {
                    TextField(alsVollbild != nil ? "Bildunterschrift (optional)" : "Bildunterschrift", text: $unterschrift)
                }
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }.keyboardShortcut(.cancelAction)
                Button(alsVollbild != nil ? "Anlegen" : "Einfügen") { fuegeEin() }.keyboardShortcut(.defaultAction).disabled(!bereit)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear { if namen.count == 1 { medium = namen[0] } }
    }

    private func fuegeEin() {
        guard let medium else { return }
        if !hatAlternative {
            deck.setzeTextalternative(Textalternative(text: alternative, dekorativ: dekorativ), fuerMedium: medium)
        }
        if let alsVollbild {
            schliessen()
            alsVollbild(titel, medium, unterschrift)
            return
        }
        let html = mitUnterschrift
            ? FolienElement.bildMitUnterschrift(medium: medium, unterschrift: unterschrift, in: deck)
            : deck.bildHTML(fuerMedium: medium)
        schliessen()
        einfuegen(html)
    }
}

/// Insert table: size, caption and header cells. Without header cells there would be a Befund (rule "Tabellenköpfe").
struct TabellenDialog: View {
    let deck: Deck
    let einfuegen: (String) -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var zeilen = 3
    @State private var spalten = 3
    @State private var beschriftung = ""
    @State private var kopfzeile = true
    @State private var kopfspalte = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Tabelle einfügen").font(.title3.bold())
            Form {
                Stepper("Zeilen: \(zeilen)", value: $zeilen, in: 1...20)
                Stepper("Spalten: \(spalten)", value: $spalten, in: 1...10)
                TextField("Beschriftung (optional)", text: $beschriftung)
                Toggle("Kopfzeile", isOn: $kopfzeile)
                Toggle("Kopfspalte", isOn: $kopfspalte)
            }
            .formStyle(.grouped)
            if !kopfzeile && !kopfspalte {
                Label("Eine Tabelle braucht Kopfzellen, damit Screenreader die Werte zuordnen können (Regel „Tabellenköpfe“).",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }.keyboardShortcut(.cancelAction)
                Button("Einfügen") {
                    let html = FolienElement.tabelle(zeilen: zeilen, spalten: spalten, beschriftung: beschriftung,
                                                     kopfzeile: kopfzeile, kopfspalte: kopfspalte, in: deck)
                    schliessen()
                    einfuegen(html)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!kopfzeile && !kopfspalte)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}
