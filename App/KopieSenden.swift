import DevDeckCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// „Teilen“: ein Fenster für Exportieren und Senden. Oben das Format (HTML oder PDF), darunter seine Optionen,
/// unten „Sichern …“ (auf die Festplatte) und „Senden …“ (Mail, Nachrichten, AirDrop … von macOS).
struct TeilenDialog: View {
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
        var beschreibung: String {
            switch self {
            case .html: String(localized: "Die barrierefreie Fassung: läuft offline in jedem Browser, mit Lese- und Vortragsmodus.")
            case .pdf: String(localized: "Für Ausdruck und Weitergabe. Nicht barrierefrei – Screenreader finden darin keine Struktur. Gib die Textfassung mit.")
            }
        }
    }

    @Environment(\.dismiss) private var schliessen
    @AppStorage("teilenFormat") private var format = Format.html
    @State private var optionen = VisuellerExport.Optionen()
    @State private var arbeitet = false
    @State private var fehler: String?
    @State private var anker = AnkerSpeicher()
    @State private var htmlSichern: HTMLExportDokument?
    @State private var pdfSichern: PDFExportDokument?

    /// Sprachen zur Wahl: Deutsch und Englisch, dazu die aktuelle des Decks, falls sie eine andere ist.
    private var sprachen: [(code: String, name: String)] {
        Decktexte.sprachenZurWahl(aktuell: deck.sprache).map { ($0, Locale.current.localizedString(forLanguageCode: $0) ?? $0) }
    }

    private var offeneProbleme: Int { Vortrag.offeneProbleme(in: deck) }
    private var hatSchritte: Bool { deck.slides.contains { !CodeSchritte.schritte(in: $0).isEmpty } }
    private var namen: VisuellerExport.Dateinamen { .init(titel: VisuellerExport.titel(von: deck), sprache: deck.sprache) }
    private var titel: String { String(namen.pdf.dropLast(4)) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Teilen").font(.title2.bold())

            Picker("Format", selection: $format) {
                ForEach(Format.allCases) { Text($0.name).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityLabel("Format")

            Label {
                Text(format.beschreibung).fixedSize(horizontal: false, vertical: true)
            } icon: {
                Image(systemName: format == .html ? "checkmark.seal.fill" : "exclamationmark.triangle.fill")
                    .foregroundStyle(format == .html ? .green : .orange)
            }
            .font(.callout)

            // Die Sprache gehört zum Deck und wirkt in beiden Formaten: `<html lang>` und Dokumentsprache des PDFs (WCAG 3.1.1).
            HStack {
                Text("Sprache des Decks")
                Spacer()
                Picker("Sprache des Decks", selection: $deck.sprache) {
                    ForEach(sprachen, id: \.code) { Text($0.name).tag($0.code) }
                }
                .labelsHidden()
                .fixedSize()
                .help("Screenreader wählen danach die Aussprache. Fremdsprachige Ausdrücke bekommen ein <span lang=\"…\">.")
            }

            // Fester Bereich für die Optionen: Das Fenster behält beim Umschalten seine Höhe.
            Group {
                if format == .pdf {
                    PDFOptionen(optionen: $optionen, hatSchritte: hatSchritte)
                        .padding(.top, 4)
                } else {
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Der HTML-Export enthält alle Folien, Speaker Notes, Medien und die Werte des Themes – als Ordner, der ohne Internet läuft.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        // Die <h1> der Seite über den Folien (ADR 0035); leer: Titel der ersten Folie.
                        TextField("Titel der Seite", text: $deck.seitentitel,
                                  prompt: Text(verbatim: deck.slides.first?.folientitel ?? Decktexte(sprache: deck.sprache).praesentation))
                        Text("Der Titel wird die Überschrift der Seite (<h1>) über den Folien und der Titel des Browser-Tabs. Leer nimmt der Export den Titel der ersten Folie.")
                            .font(.caption).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(.top, 4)
                }
            }
            .frame(height: 150, alignment: .top)

            if offeneProbleme > 0 {
                Label(offeneProbleme == 1 ? "Das Deck hat ein offenes Problem (Befunde, Verweisfehler oder Schrittfehler)." : "Das Deck hat \(offeneProbleme) offene Probleme (Befunde, Verweisfehler oder Schrittfehler).",
                      systemImage: "exclamationmark.circle")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let fehler {
                Text(fehler).foregroundStyle(.red)
            }

            HStack {
                if arbeitet {
                    ProgressView().controlSize(.small)
                    Text("Wird vorbereitet …").foregroundStyle(.secondary)
                }
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }
                    .keyboardShortcut(.cancelAction)
                Button("Sichern …") { Task { await sichere() } }
                    .disabled(arbeitet)
                    .help("Auf der Festplatte speichern")
                Button("Senden …") { Task { await sende() } }
                    .keyboardShortcut(.defaultAction)
                    .disabled(arbeitet)
                    .background(AnkerLeser(speicher: anker))
                    .help("Mail, Nachrichten, AirDrop und weitere Dienste von macOS")
            }
        }
        .padding(24)
        .frame(width: 480)
        .fileExporter(isPresented: Binding(get: { htmlSichern != nil }, set: { if !$0 { htmlSichern = nil } }),
                      document: htmlSichern, contentType: .folder, defaultFilename: "\(titel) – HTML") { ergebnis in
            abschluss(ergebnis)
        }
        .background {
            // Zweiter Sichern-Dialog an eigener Ansicht – zwei fileExporter an derselben Ansicht stören sich.
            Color.clear
                .fileExporter(isPresented: Binding(get: { pdfSichern != nil }, set: { if !$0 { pdfSichern = nil } }),
                              document: pdfSichern, contentTypes: [pdfSichern?.inhaltstyp ?? .pdf],
                              defaultFilename: pdfSichern?.vorgeschlagenerName) { ergebnis in
                    abschluss(ergebnis)
                }
        }
    }

    private func abschluss(_ ergebnis: Result<URL, Error>) {
        switch ergebnis {
        case .success: schliessen()
        case .failure(let fehler): self.fehler = String(localized: "Speichern fehlgeschlagen: \(fehler.localizedDescription)")
        }
    }

    // MARK: Sichern

    private func sichere() async {
        arbeitet = true
        fehler = nil
        defer { arbeitet = false }
        switch format {
        case .html:
            htmlSichern = HTMLExportDokument(deck: deck)
        case .pdf:
            do {
                let pdf = try await PDFErzeugung.pdf(fuer: deck, optionen: optionen)
                let textfassung = optionen.mitTextfassung
                    ? Textfassung.html(fuer: deck, mitNotizen: optionen.mitNotizen, autor: Einstellung.autorName) : nil
                pdfSichern = PDFExportDokument(pdf: pdf, textfassung: textfassung, namen: namen)
            } catch {
                fehler = error.localizedDescription
            }
        }
    }

    // MARK: Senden

    /// Erzeugt die Dateien im temporären Ordner und zeigt die Teilen-Auswahl von macOS am Senden-Knopf.
    private func sende() async {
        arbeitet = true
        fehler = nil
        defer { arbeitet = false }
        do {
            let ordner = FileManager.default.temporaryDirectory
                .appending(path: "DevDeck-Senden/\(UUID().uuidString)", directoryHint: .isDirectory)
            try FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
            var dateien: [URL] = []
            switch format {
            case .html:
                let ziel = ordner.appending(path: "\(titel) – HTML", directoryHint: .isDirectory)
                try HTMLExportDokument.ordner(fuer: deck).write(to: ziel, options: .atomic, originalContentsURL: nil)
                dateien = [ziel]
            case .pdf:
                let pdf = try await PDFErzeugung.pdf(fuer: deck, optionen: optionen)
                let pdfZiel = ordner.appending(path: namen.pdf)
                try pdf.write(to: pdfZiel)
                dateien = [pdfZiel]
                if optionen.mitTextfassung {
                    let textZiel = ordner.appending(path: namen.textfassung)
                    try Textfassung.html(fuer: deck, mitNotizen: optionen.mitNotizen, autor: Einstellung.autorName)
                        .write(to: textZiel, atomically: true, encoding: .utf8)
                    dateien.append(textZiel)
                }
            }
            guard let ansicht = anker.ansicht else { return }
            NSSharingServicePicker(items: dateien).show(relativeTo: ansicht.bounds, of: ansicht, preferredEdge: .maxY)
        } catch {
            fehler = String(localized: "Die Kopie konnte nicht vorbereitet werden: \(error.localizedDescription)")
        }
    }
}

/// Hält die AppKit-Ansicht, an der die Teilen-Auswahl von macOS erscheint.
@MainActor
final class AnkerSpeicher {
    weak var ansicht: NSView?
}

struct AnkerLeser: NSViewRepresentable {
    let speicher: AnkerSpeicher

    func makeNSView(context: Context) -> NSView {
        let ansicht = NSView()
        speicher.ansicht = ansicht
        return ansicht
    }

    func updateNSView(_ ansicht: NSView, context: Context) {
        speicher.ansicht = ansicht
    }
}
