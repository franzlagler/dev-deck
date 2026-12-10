import DevDeckCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// "Teilen": one window for exporting and sending. At the top the format (HTML or PDF), below it its options,
/// at the bottom "Sichern …" (to disk) and "Senden …" (Mail, Messages, AirDrop … from macOS).
struct ShareDialog: View {
    @Binding var deck: Deck

    enum Format: String, CaseIterable, Identifiable {
        case html, pdf
        var id: String { rawValue }
        var name: String {
            switch self {
            case .html: "HTML"
            case .pdf: "PDF"
            }
        }
        var description: String {
            switch self {
            case .html: String(localized: "The accessible version: runs offline in any browser, with reading and presentation mode.")
            case .pdf: String(localized: "For printing and sharing. Not accessible – screen readers find no structure in it. Include the text version.")
            }
        }
    }

    @Environment(\.dismiss) private var close
    @AppStorage("shareFormat") private var format = Format.html
    @State private var options = VisualExport.Options()
    @State private var works = false
    @State private var error: String?
    @State private var anchor = AnchorStorage()
    @State private var htmlSave: HTMLExportDocument?
    @State private var pdfSave: PDFExportDocument?

    /// Languages to choose from: German and English, plus the deck's current one if it is a different one.
    private var languages: [(code: String, name: String)] {
        DeckTexts.languagesForChoice(current: deck.language).map { ($0, Locale.current.localizedString(forLanguageCode: $0) ?? $0) }
    }

    private var openProblems: Int { Talk.openProblems(in: deck) }
    private var hasSteps: Bool { deck.slides.contains { !CodeSteps.steps(in: $0).isEmpty } }
    private var names: VisualExport.FileNames { .init(title: VisualExport.title(of: deck), language: deck.language) }
    private var title: String { String(names.pdf.dropLast(4)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Share").font(.title2.bold())

            Picker("Format", selection: $format) {
                ForEach(Format.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Format")

            Label {
                Text(format.description).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: format == .html ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(format == .html ? .green : .orange)
            }
            .font(.callout)

            // The language belongs to the deck and applies in both formats: `<html lang>` and the PDF's document language (WCAG 3.1.1).
            HStack {
                Text("Language of the deck")
                Spacer()
                Picker("Language of the deck", selection: $deck.language) {
                    ForEach(languages, id: \.code) { Text($0.name).tag($0.code) }
                }
                .labelsHidden()
                .fixedSize()
                .help("Screen readers choose the pronunciation from it. Expressions in another language get a <span lang=\"…\">.")
            }

            // Fixed area for the options: The window keeps its height when switching.
            Group {
                if format == .pdf {
                    PDFOptions(options: $options, hasSteps: hasSteps)
                        .padding(.top, 4)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("The HTML export contains all slides, speaker notes, media and the theme values – as a folder that works without internet.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        // The <h1> of the page above the slides (ADR 0035); empty: title of the first slide.
                        TextField("Page title", text: $deck.pageTitle,
                                  prompt: Text(verbatim: deck.slides.first?.slideTitle ?? DeckTexts(language: deck.language).presentation))
                        Text("The title becomes the heading of the page (<h1>) above the slides and the title of the browser tab. If empty, the export uses the title of the first slide.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(height: 150, alignment: .top)

            if openProblems > 0 {
                Label(openProblems == 1 ? "The deck has one open problem (issues, broken references or step errors)." : "The deck has \(openProblems) open problems (issues, broken references or step errors).",
                      systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let error {
                Text(error).foregroundStyle(.red)
            }

            HStack {
                if works {
                    ProgressView().controlSize(.small)
                    Text("Preparing …").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Cancel", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                Button("Save …") { Task { await safe() } }
                    .disabled(works)
                    .help("Save to disk")
                Button("Send …") { Task { await send() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(works)
                    .background(AnchorReader(storage: anchor))
                    .help("Mail, Messages, AirDrop and other macOS services")
            }
        }
        .padding(24)
        .frame(width: 480)
        .fileExporter(isPresented: Binding(get: { htmlSave != nil }, set: { if !$0 { htmlSave = nil } }),
                      document: htmlSave, contentType: .folder, defaultFilename: "\(title) – HTML") { result in
            closing(result)
        }
        .background {
            // Second save dialog on its own view – two fileExporters on the same view interfere with each other.
            Color.clear
                .fileExporter(isPresented: Binding(get: { pdfSave != nil }, set: { if !$0 { pdfSave = nil } }),
                              document: pdfSave, contentTypes: [pdfSave?.contentType ?? .pdf],
                              defaultFilename: pdfSave?.suggestedName) { result in
                    closing(result)
                }
        }
    }

    private func closing(_ result: Result<URL, Error>) {
        switch result {
        case .success: close()
        case .failure(let error): self.error = String(localized: "Saving failed: \(error.localizedDescription)")
        }
    }

    // MARK: Save

    private func safe() async {
        works = true
        error = nil
        defer { works = false }
        switch format {
        case .html:
            htmlSave = HTMLExportDocument(deck: deck)
        case .pdf:
            do {
                let pdf = try await PDFGeneration.pdf(for: deck, options: options)
                let textVersion = options.withTextVersion
                    ? TextVersion.html(for: deck, withNotes: options.withNotes, author: Setting.authorName) : nil
                pdfSave = PDFExportDocument(pdf: pdf, textVersion: textVersion, names: names)
            } catch {
                self.error = error.localizedDescription
            }
        }
    }

    // MARK: Send

    /// Creates the files in the temporary folder and shows the macOS share picker at the Send button.
    private func send() async {
        works = true
        error = nil
        defer { works = false }
        do {
            let folder = FileManager.default.temporaryDirectory
                .appending(path: "DevDeck-Send/\(UUID().uuidString)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            var files: [URL] = []
            switch format {
            case .html:
                let target = folder.appending(path: "\(title) – HTML", directoryHint: .isDirectory)
                try HTMLExportDocument.folder(for: deck).write(to: target, options: .atomic, originalContentsURL: nil)
                files = [target]
            case .pdf:
                let pdf = try await PDFGeneration.pdf(for: deck, options: options)
                let pdfTarget = folder.appending(path: names.pdf)
                try pdf.write(to: pdfTarget)
                files = [pdfTarget]
                if options.withTextVersion {
                    let textTarget = folder.appending(path: names.textVersion)
                    try TextVersion.html(for: deck, withNotes: options.withNotes, author: Setting.authorName)
                        .write(to: textTarget, atomically: true, encoding: .utf8)
                    files.append(textTarget)
                }
            }
            guard let view = anchor.view else { return }
            NSSharingServicePicker(items: files).show(relativeTo: view.bounds, of: view, preferredEdge: .maxY)
        } catch {
            self.error = String(localized: "The copy could not be prepared: \(error.localizedDescription)")
        }
    }
}

/// Holds the AppKit view at which the macOS share picker appears.
@MainActor
final class AnchorStorage {
    weak var view: NSView?
}

struct AnchorReader: NSViewRepresentable {
    let storage: AnchorStorage

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        storage.view = view
        return view
    }

    func updateNSView(_ view: NSView, context: Context) {
        storage.view = view
    }
}
