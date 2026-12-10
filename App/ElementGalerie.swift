import DevDeckCore
import AppKit
import SwiftUI

/// "Einfügen" like the library in Xcode: search field at the top, below it a slim list by groups.
/// The search field has focus immediately; ↑/↓ change the highlight, Enter inserts the highlighted element.
struct ElementGallery: View {
    let deck: Deck
    let select: (SlidesElement) -> Void

    @Environment(\.openWindow) private var openWindow
    @State private var search = ""
    @State private var marks: SlidesElement?
    /// Only keyboard and search scroll to the highlight – hovering with the mouse does not.
    @State private var scrollTarget: SlidesElement?
    @FocusState private var searchFieldActive: Bool
    @State private var classesHover = false

    private var hits: [SlidesElement] { SlidesElement.search(search) }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
                TextField("Element suchen", text: $search)
                    .textFieldStyle(.plain)
                    .font(.title3)
                    .focused($searchFieldActive)
                    .onSubmit { if let element = marks ?? hits.first { select(element) } }
                    .onKeyPress(.downArrow) { move(1); return .handled }
                    .onKeyPress(.upArrow) { move(-1); return .handled }
                    .accessibilityLabel("Element suchen")
                    .accessibilityHint("Pfeiltasten wählen, Enter fügt ein")
                // Look up classes: to the right of the search field, where you search anyway.
                Button("Klassen nachschlagen", systemImage: "book") { openWindow(id: ClassesReference.windowID) }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    // Hover: a backdrop behind the symbol and a stronger color – so you can tell it is a button.
                    .foregroundStyle(classesHover ? Color.primary : Color.secondary)
                    .padding(5)
                    .background(classesHover ? AnyShapeStyle(.quaternary) : AnyShapeStyle(Color.clear), in: .rect(cornerRadius: 6))
                    .contentShape(.rect(cornerRadius: 6))
                    .onHover { classesHover = $0 }
                    .help("Klassen nachschlagen (⌥⌘R)")
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)

            Divider()

            if hits.isEmpty {
                Text("Kein Element gefunden")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { reader in
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(SlidesElement.groups, id: \.self) { group in
                                let elements = hits.filter { $0.group == group }
                                if !elements.isEmpty {
                                    Text(SlidesElement.groupsName(group))
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.secondary)
                                        .padding(.horizontal, 10)
                                        .padding(.top, 10)
                                        .padding(.bottom, 2)
                                        .accessibilityAddTraits(.isHeader)
                                    ForEach(elements, id: \.self) { element in
                                        ElementLine(element: element, marks: element == current) { select(element) }
                                            .id(element)
                                            .onHover { if $0 { marks = element } }
                                    }
                                }
                            }
                        }
                        .padding(6)
                    }
                    .onChange(of: scrollTarget) { _, new in
                        // Without an anchor: only as far as needed for the row to be visible.
                        if let new { withAnimation(.easeOut(duration: 0.12)) { reader.scrollTo(new) } }
                    }
                }
            }
        }
        .frame(width: 380, height: 460)
        .onAppear { searchFieldActive = true }
        .onChange(of: search) { _, _ in
            marks = hits.first
            scrollTarget = hits.first
            let count = hits.count
            AccessibilityNotification.Announcement(count == 1 ? String(localized: "1 Element") : String(localized: "\(count) Elemente")).post()
        }
    }

    /// Highlighted element: the chosen one, provided it is still among the matches, otherwise the first match.
    private var current: SlidesElement? {
        if let marks, hits.contains(marks) { return marks }
        return hits.first
    }

    private func move(_ step: Int) {
        guard !hits.isEmpty else { return }
        let index = current.flatMap { hits.firstIndex(of: $0) } ?? 0
        marks = hits[min(max(index + step, 0), hits.count - 1)]
        scrollTarget = marks
        if let marks { AccessibilityNotification.Announcement(marks.name).post() }
    }
}

/// A row: symbol, name and description; highlighted in the accent color as in Spotlight.
private struct ElementLine: View {
    let element: SlidesElement
    let marks: Bool
    let select: () -> Void

    var body: some View {
        Button(action: select) {
            HStack(spacing: 10) {
                // Neutral as in Xcode and Finder; accent color only for the highlighted row.
                Image(systemName: ElementSymbol.name(element))
                    .font(.system(size: 15, weight: .medium))
                    .frame(width: 30, height: 30)
                    .foregroundStyle(marks ? AnyShapeStyle(Color.white) : AnyShapeStyle(.primary))
                    .background(marks ? AnyShapeStyle(Color.white.opacity(0.22)) : AnyShapeStyle(.quaternary),
                                in: .rect(cornerRadius: 7))
                VStack(alignment: .leading, spacing: 1) {
                    Text(element.name)
                        .font(.body.weight(.medium))
                    Text(element.description)
                        .font(.caption)
                        .foregroundStyle(marks ? Color.white.opacity(0.85) : Color.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 0)
                if element.needsDialog {
                    Text("…").font(.callout).foregroundStyle(marks ? Color.white.opacity(0.85) : Color.secondary)
                        .accessibilityHidden(true)
                }
            }
            .foregroundStyle(marks ? Color.white : Color.primary)
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(marks ? Color.accentColor : Color.clear, in: .rect(cornerRadius: 8))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .help(element.hint ?? element.description)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(element.name), \(element.description)")
        .accessibilityHint(element.needsDialog ? "Öffnet einen Dialog" : "Fügt an der Cursorposition ein")
        .accessibilityAddTraits(marks ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { select() }
    }
}

/// SF Symbol per element.
enum ElementSymbol {
    static func name(_ element: SlidesElement) -> String {
        switch element {
        case .list: "list.bullet"
        case .numberedList: "list.number"
        case .descriptionList: "character.book.closed"
        case .quote: "quote.opening"
        case .image: "photo"
        case .imageWithCaption: "text.below.photo"
        case .video: "play.rectangle"
        case .table: "tablecells"
        case .codeBlock: "curlybraces"
        case .box: "square"
        case .callout: "exclamationmark.bubble"
        case .flow: "arrow.right"
        case .group: "square.grid.2x2"
        case .hierarchy: "arrow.triangle.branch"
        case .barChart: "chart.bar"
        case .donutChart: "chart.pie"
        case .cycle: "arrow.triangle.2.circlepath"
        case .matrix: "square.grid.2x2"
        case .pyramid: "triangle"
        case .comparison: "equal"
        case .columns: "rectangle.split.2x1"
        }
    }
}

/// Insert image: choose a medium; if the text alternative is missing, it is saved right here with the medium.
struct ImageDialog: View {
    @Binding var deck: Deck
    let withCaption: Bool
    let openMedia: () -> Void
    /// Set for the Vorlage "Vollbild": Instead of inserting HTML, a new slide is created (title, medium, caption).
    var asFullscreen: ((String, String, String) -> Void)? = nil
    let insert: (String) -> Void

    @Environment(\.dismiss) private var close
    @State private var medium: String?
    @State private var alternative = ""
    @State private var decorative = false
    @State private var caption = ""
    @State private var title = ""

    private var names: [String] { deck.media.keys.filter { Deck.kind(ofMedium: $0) == .image }.sorted() }
    private var hasAlternative: Bool { medium.map { deck.textAlternative(ofMedium: $0) != TextAlternative() } ?? false }
    private var ready: Bool {
        guard medium != nil else { return false }
        return hasAlternative || decorative || !alternative.trimmingCharacters(in: .whitespaces).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(asFullscreen != nil ? "Vollbild anlegen" : withCaption ? "Bild mit Bildunterschrift einfügen" : "Bild einfügen")
                .font(.title3.bold())
            if names.isEmpty {
                ContentUnavailableView {
                    Label("Noch keine Medien", systemImage: "photo")
                } description: {
                    Text("Füge zuerst im Medien-Bereich ein Bild hinzu.")
                } actions: {
                    Button("Medien öffnen") { close(); openMedia() }
                }
            } else {
                Picker("Medium", selection: $medium) {
                    Text("Bitte wählen").tag(String?.none)
                    ForEach(names, id: \.self) { Text($0).tag(Optional($0)) }
                }
                if let medium, let data = deck.media[medium], let image = NSImage(data: data) {
                    Image(nsImage: image).resizable().scaledToFit().frame(maxHeight: 140)
                        .accessibilityHidden(true)
                }
                if medium != nil && !hasAlternative {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Textalternative: Was zeigt das Bild?", text: $alternative, axis: .vertical)
                            .lineLimit(2...4)
                            .disabled(decorative)
                        // With Vollbild the image is content, never decoration (ADR 0027).
                        if asFullscreen == nil { Toggle("Rein dekorativ", isOn: $decorative) }
                        Text("Wird beim Medium gespeichert und gilt künftig als Vorgabe.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } else if let medium {
                    Text("Textalternative: \(deck.textAlternative(ofMedium: medium).decorative ? "pure decorative" : deck.textAlternative(ofMedium: medium).text)")
                        .font(.callout).foregroundStyle(.secondary)
                }
                if asFullscreen != nil {
                    VStack(alignment: .leading, spacing: 6) {
                        TextField("Titel der Folie", text: $title)
                        Text("Nur für Screenreader und Folienliste – auf der Folie steht das Bild.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                if withCaption {
                    TextField(asFullscreen != nil ? "Bildunterschrift (optional)" : "Bildunterschrift", text: $caption)
                }
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { close() }.keyboardShortcut(.cancelAction)
                Button(asFullscreen != nil ? "Anlegen" : "Einfügen") { addA() }.keyboardShortcut(.defaultAction).disabled(!ready)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear { if names.count == 1 { medium = names[0] } }
    }

    private func addA() {
        guard let medium else { return }
        if !hasAlternative {
            deck.setTextAlternative(TextAlternative(text: alternative, decorative: decorative), forMedium: medium)
        }
        if let asFullscreen {
            close()
            asFullscreen(title, medium, caption)
            return
        }
        let html = withCaption
            ? SlidesElement.imageWithCaption(medium: medium, caption: caption, in: deck)
            : deck.imageHTML(forMedium: medium)
        close()
        insert(html)
    }
}

/// Insert table: size, caption and header cells. Without header cells there would be a Befund (rule "Tabellenköpfe").
struct TablesDialog: View {
    let deck: Deck
    let insert: (String) -> Void

    @Environment(\.dismiss) private var close
    @State private var lines = 3
    @State private var columns = 3
    @State private var label = ""
    @State private var headerRow = true
    @State private var headerColumn = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Tabelle einfügen").font(.title3.bold())
            Form {
                Stepper("Zeilen: \(lines)", value: $lines, in: 1...20)
                Stepper("Spalten: \(columns)", value: $columns, in: 1...10)
                TextField("Beschriftung (optional)", text: $label)
                Toggle("Kopfzeile", isOn: $headerRow)
                Toggle("Kopfspalte", isOn: $headerColumn)
            }
            .formStyle(.grouped)
            if !headerRow && !headerColumn {
                Label("Eine Tabelle braucht Kopfzellen, damit Screenreader die Werte zuordnen können (Regel „Tabellenköpfe“).",
                      systemImage: "exclamationmark.triangle.fill")
                    .foregroundStyle(.orange)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { close() }.keyboardShortcut(.cancelAction)
                Button("Einfügen") {
                    let html = SlidesElement.table(lines: lines, columns: columns, label: label,
                                                     headerRow: headerRow, headerColumn: headerColumn, in: deck)
                    close()
                    insert(html)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!headerRow && !headerColumn)
            }
        }
        .padding(20)
        .frame(width: 400)
    }
}
