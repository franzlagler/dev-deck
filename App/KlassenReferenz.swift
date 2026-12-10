import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Theme of the most recently active deck window – so that the class reference shows examples as they look in the deck.
@MainActor
@Observable
final class LastActiveDeck {
    static let shared = LastActiveDeck()
    var theme: Theme = ThemeLibrary.light
}

/// Class reference (Help ▸ Klassen-Referenz): all classes to look up, by group, with search,
/// description, HTML example and preview in the Theme of the current deck. The source is the same catalog
/// as for the suggestions in the HTML field.
struct ClassesReference: View {
    static let windowID = "classes"
    /// Opens the reference from places without a SwiftUI environment (e.g. the suggestion list).
    @MainActor static var open: (() -> Void)?

    @State private var search = ""
    @State private var group = ""
    @State private var active = LastActiveDeck.shared

    private var catalog: [ClassesEntry] { Classes.catalog }

    /// Groups in catalog order, each with the symbol of its Token group.
    private var groups: [(name: String, symbol: String)] {
        var seen = Set<String>()
        return catalog.compactMap { e in
            seen.insert(e.group).inserted ? (e.group, ThemeEditor.symbol(e.tokenGroup)) : nil
        }
    }

    private var filtered: [ClassesEntry] {
        let term = search.trimmingCharacters(in: .whitespaces).lowercased()
        return catalog.filter { e in
            (group.isEmpty || e.group == group)
                && (term.isEmpty || e.name.lowercased().contains(term) || e.description.lowercased().contains(term))
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $group) {
                Label("Alle Klassen", systemImage: "list.bullet").tag("")
                ForEach(groups, id: \.name) { g in
                    Label(g.name, systemImage: g.symbol).tag(g.name)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if filtered.isEmpty {
                        ContentUnavailableView.search(text: search)
                    }
                    ForEach(filtered, id: \.name) { entry in
                        ClassesCard(entry: entry, theme: active.theme)
                    }
                }
                .padding(20)
            }
            .navigationTitle(group.isEmpty ? String(localized: "Klassen-Referenz") : group)
            .searchable(text: $search, prompt: Text("Klasse oder Beschreibung suchen"))
        }
    }
}

/// A class: name, group, description, example to copy and preview in the Theme.
private struct ClassesCard: View {
    let entry: ClassesEntry
    let theme: Theme
    @State private var copied = false

    var body: some View {
        // Text and preview are vertically centered relative to each other.
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: ThemeEditor.symbol(entry.tokenGroup))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(entry.name)
                        .font(.title3.monospaced().weight(.semibold))
                        .textSelection(.enabled)
                    Text(entry.group)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(entry.description)
                    .fixedSize(horizontal: false, vertical: true)
                Text(entry.example)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 6))
                    .accessibilityLabel("Beispiel: \(entry.example)")
                Button(copied ? "Kopiert" : "Beispiel kopieren", systemImage: copied ? "checkmark" : "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(entry.example, forType: .string)
                    copied = true
                    AccessibilityNotification.Announcement(String(localized: "Beispiel kopiert")).post()
                }
                .buttonStyle(.borderless)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let schema = Classes.schema(for: entry.name) {
                // A scheme instead of a slide in the Theme. It follows the app's light or dark appearance.
                ClassesSchemaPreview(schema: schema)
                    .frame(width: 220)
                    .slidesFrame()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Schema von \(entry.name)")
            } else {
                ThemePreview(theme: theme, slide: Classes.exampleSlide(entry), media: [:], margin: 0, lowercase: true)
                    .frame(width: 220)
                    .slidesFrame()
                    .accessibilityLabel("Vorschau von \(entry.name) im Theme \(theme.displayName)")
            }
        }
        .padding(14)
        .background(.background, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
        .accessibilityElement(children: .contain)
    }
}

/// Abstract preview of a class (ADR 0051): gray areas for title and text, what the class does in the accent color
/// or as a box, notice or part of a diagram. The colors are the system's and change with the light and dark
/// appearance of the app.
struct ClassesSchemaPreview: View {
    let schema: ClassesSchema

    private func color(_ tone: ClassesSchema.Tone) -> Color {
        switch tone {
        case .info: .blue
        case .success: .green
        case .warning: .orange
        case .error: .red
        }
    }

    var body: some View {
        Canvas { context, size in
            let linesColor = Color.primary.opacity(0.55)
            for f in schema.areas {
                let rectangle = CGRect(x: f.x * size.width, y: f.y * size.height,
                                      width: f.width * size.width, height: f.height * size.height)
                switch f.form {
                case .line, .arrow:
                    let of = CGPoint(x: f.x * size.width, y: f.y * size.height)
                    let to = CGPoint(x: (f.x + f.width) * size.width, y: (f.y + f.height) * size.height)
                    var out = Path()
                    out.move(to: of)
                    out.addLine(to: to)
                    if f.form == .arrow {
                        // Arrowhead: two short strokes, backwards at the end.
                        let angle = atan2(to.y - of.y, to.x - of.x), length: CGFloat = 4.5
                        for deviation in [CGFloat.pi / 7, -CGFloat.pi / 7] {
                            out.move(to: to)
                            out.addLine(to: CGPoint(x: to.x - length * cos(angle + deviation), y: to.y - length * sin(angle + deviation)))
                        }
                    }
                    context.stroke(out, with: .color(linesColor), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                case .ring(let of, let to):
                    let d = min(rectangle.width, rectangle.height), thick = d * 0.30, r = d / 2 - thick / 2
                    var sheet = Path()
                    sheet.addArc(center: CGPoint(x: rectangle.midX, y: rectangle.midY), radius: r,
                                 startAngle: .degrees(of * 360 - 90), endAngle: .degrees(to * 360 - 90), clockwise: false)
                    context.stroke(sheet, with: .color(fill(f.kind)), style: StrokeStyle(lineWidth: thick, lineCap: .butt))
                case .rectangle, .circle:
                    let form: Path
                    if f.form == .circle {
                        let d = min(rectangle.width, rectangle.height)
                        form = Path(ellipseIn: CGRect(x: rectangle.midX - d / 2, y: rectangle.midY - d / 2, width: d, height: d))
                    } else {
                        form = Path(roundedRect: rectangle, cornerRadius: min(rectangle.height, 8) / 2.5)
                    }
                    draw(f.kind, form: form, rectangle: rectangle, context: &context)
                }
            }
        }
        .aspectRatio(CGFloat(SlidesScaffold.width) / CGFloat(SlidesScaffold.height), contentMode: .fit)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func fill(_ kind: ClassesSchema.Kind) -> Color {
        switch kind {
        case .content: Color.primary.opacity(0.22)
        case .muted: Color.primary.opacity(0.10)
        case .emphasized: .accentColor
        case .hint(let tone): color(tone).opacity(0.18)
        case .stripe(let tone): color(tone)
        default: .clear
        }
    }

    private func draw(_ kind: ClassesSchema.Kind, form: Path, rectangle: CGRect, context: inout GraphicsContext) {
        switch kind {
        case .box:
            context.fill(form, with: .color(Color(nsColor: .textBackgroundColor)))
            context.stroke(form, with: .color(Color.primary.opacity(0.6)), lineWidth: 1.4)
        case .target:
            context.stroke(form, with: .color(Color.accentColor.opacity(0.9)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
        case .invisible:
            context.stroke(form, with: .color(Color.primary.opacity(0.45)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            let symbol = context.resolve(Image(systemName: "eye.slash"))
            let page = min(rectangle.height * 0.7, 14)
            context.draw(symbol, in: CGRect(x: rectangle.midX - page / 2, y: rectangle.midY - page / 2, width: page, height: page))
        default:
            context.fill(form, with: .color(fill(kind)))
        }
    }
}

/// Look up Hilfe ▸ Klassen (⌥⌘R).
struct ClassesReferenceCommand: View {
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        Button("Klassen nachschlagen") { openWindow(id: ClassesReference.windowID) }
            .keyboardShortcut("r", modifiers: [.command, .option])
    }
}
