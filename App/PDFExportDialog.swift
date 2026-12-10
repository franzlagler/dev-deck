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
            Text("Export as PDF").font(.title2.bold())

            Label {
                Text("The PDF is **not accessible**: screen readers find no headings, lists or text alternatives in it. Include the text version or use the HTML export as the accessible version.")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .fixedSize(horizontal: false, vertical: true)

            PDFOptions(options: $options, hasSteps: hasSteps)

            if openProblems > 0 {
                Label(openProblems == 1 ? "The deck has one open problem (issues, broken references or step errors)." : "The deck has \(openProblems) open problems (issues, broken references or step errors).",
                      systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }

            HStack {
                if works {
                    ProgressView().controlSize(.small)
                    Text("Creating PDF …").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                Button(openProblems > 0 ? "Export Anyway …" : "Export …") { Task { await generate() } }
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
            self.error = error.localizedDescription
        }
    }
}
