import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// Der visuelle Export für den Sichern-Dialog: mit Textfassung ein Ordner, sonst nur die PDF-Datei.
struct PDFExportDokument: FileDocument {
    static let readableContentTypes: [UTType] = [.pdf, .folder]
    static let writableContentTypes: [UTType] = [.pdf, .folder]

    let pdf: Data
    let textfassung: String?
    let namen: VisuellerExport.Dateinamen

    var inhaltstyp: UTType { textfassung == nil ? .pdf : .folder }
    var vorgeschlagenerName: String { textfassung == nil ? String(namen.pdf.dropLast(4)) : namen.ordner }

    init(pdf: Data, textfassung: String?, namen: VisuellerExport.Dateinamen) {
        self.pdf = pdf
        self.textfassung = textfassung
        self.namen = namen
    }

    init(configuration: ReadConfiguration) throws {
        throw CocoaError(.fileReadUnsupportedScheme)
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        guard let textfassung else { return FileWrapper(regularFileWithContents: pdf) }
        return FileWrapper(directoryWithFileWrappers: [
            namen.pdf: FileWrapper(regularFileWithContents: pdf),
            namen.textfassung: FileWrapper(regularFileWithContents: Data(textfassung.utf8)),
        ])
    }
}

/// Optionen des visuellen Exports. Kennzeichnet das PDF ausdrücklich als nicht barrierefrei (ADR 0008).
struct PDFExportDialog: View {
    let deck: Deck
    let exportiere: (PDFExportDokument) -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var optionen = VisuellerExport.Optionen()
    @State private var arbeitet = false
    @State private var fehler: String?

    private var offeneProbleme: Int { Vortrag.offeneProbleme(in: deck) }
    private var hatSchritte: Bool { deck.slides.contains { !CodeSchritte.schritte(in: $0).isEmpty } }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Als PDF exportieren").font(.title2.bold())

            Label {
                Text("Das PDF ist **nicht barrierefrei**: Screenreader finden darin keine Überschriften, Listen oder Textalternativen. Gib die Textfassung mit oder nutze den HTML-Export als barrierefreie Fassung.")
            } icon: {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange)
            }
            .fixedSize(horizontal: false, vertical: true)

            PDFOptionen(optionen: $optionen, hatSchritte: hatSchritte)

            if offeneProbleme > 0 {
                Label(offeneProbleme == 1 ? "Das Deck hat ein offenes Problem (Befunde, Verweisfehler oder Schrittfehler)." : "Das Deck hat \(offeneProbleme) offene Probleme (Befunde, Verweisfehler oder Schrittfehler).",
                      systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
            }
            if let fehler {
                Text(fehler).foregroundStyle(.red)
            }

            HStack {
                if arbeitet {
                    ProgressView().controlSize(.small)
                    Text("PDF wird erzeugt …").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }
                    .keyboardShortcut(.cancelAction)
                Button(offeneProbleme > 0 ? "Trotzdem exportieren …" : "Exportieren …") { Task { await erzeuge() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(arbeitet)
            }
        }
        .padding(24)
        .frame(width: 520)
    }

    private func erzeuge() async {
        arbeitet = true
        fehler = nil
        defer { arbeitet = false }
        do {
            let pdf = try await PDFErzeugung.pdf(fuer: deck, optionen: optionen)
            let textfassung = optionen.mitTextfassung ? Textfassung.html(fuer: deck, mitNotizen: optionen.mitNotizen, autor: Einstellung.autorName) : nil
            let dokument = PDFExportDokument(pdf: pdf, textfassung: textfassung,
                                             namen: .init(titel: VisuellerExport.titel(von: deck), sprache: deck.sprache))
            schliessen()
            exportiere(dokument)
        } catch {
            fehler = error.localizedDescription
        }
    }
}
