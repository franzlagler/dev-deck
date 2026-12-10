import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// The visual export for the save dialog: with text version a folder, otherwise just the PDF file.
struct PDFExportDocument: FileDocument {
    static let readableContentTypes: [UTType] = [.pdf, .folder]
    static let writableContentTypes: [UTType] = [.pdf, .folder]

    let pdf: Data
    let textVersion: String?
    let names: VisualExport.FileNames

    var contentType: UTType { textVersion == nil ? .pdf : .folder }
    var suggestedName: String { textVersion == nil ? String(names.pdf.dropLast(4)) : names.folder }

    init(pdf: Data, textVersion: String?, names: VisualExport.FileNames) {
        self.pdf = pdf
        self.textVersion = textVersion
        self.names = names
    }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let textVersion else { return FileWrapper(regularFileWithContents: pdf) }
        return FileWrapper(directoryWithFileWrappers: [
            names.pdf: FileWrapper(regularFileWithContents: pdf),
            names.textVersion: FileWrapper(regularFileWithContents: Data(textVersion.utf8)),
        ])
    }
}

/// Options of the visual export. Explicitly marks the PDF as not accessible (ADR 0008).
struct PDFExportDialog: View {
    let deck: Deck
    let export: (PDFExportDocument) -> Void

    @Environment(\.dismiss) private var close
    @State private var options = VisualExport.Options()
    @State private var works = false
    @State private var error: String?

    private var openProblems: Int { Talk.openProblems(in: deck) }
    private var hasSteps: Bool { deck.slides.contains { !CodeSteps.steps(in: $0).isEmpty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Als PDF exportieren").font(.title2.bold())

            Label {
                Text("Das PDF ist **nicht barrierefrei**: Screenreader finden darin keine Überschriften, Listen oder Textalternativen. Gib die Textfassung mit oder nutze den HTML-Export als barrierefreie Fassung.")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .fixedSize(horizontal: false, vertical: true)

            PDFOptions(options: $options, hasSteps: hasSteps)

            if openProblems > 0 {
                Label(openProblems == 1 ? "Das Deck hat ein offenes Problem (Befunde, Verweisfehler oder Schrittfehler)." : "Das Deck hat \(openProblems) offene Probleme (Befunde, Verweisfehler oder Schrittfehler).",
                      systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }

            HStack {
                if works {
                    ProgressView().controlSize(.small)
                    Text("PDF wird erzeugt …").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Abbrechen", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                Button(openProblems > 0 ? "Trotzdem exportieren …" : "Exportieren …") { Task { await generate() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(works)
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private func generate() async {
        works = true
        error = nil
        defer { works = false }
        do {
            let pdf = try await PDFGeneration.pdf(for: deck, options: options)
            let textVersion = options.withTextVersion ? TextVersion.html(for: deck, withNotes: options.withNotes, author: Setting.authorName) : nil
            let document = PDFExportDocument(pdf: pdf, textVersion: textVersion,
                                             names: .init(title: VisualExport.title(of: deck), language: deck.language))
            close()
            export(document)
        } catch {
            error = error.localizedDescription
        }
    }
}
