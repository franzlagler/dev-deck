import DevDeckCore
import SwiftUI

/// Options of the PDF export as checkboxes stacked vertically, without their own background – as in Keynote.
struct PDFOptionen: View {
    @Binding var optionen: VisuellerExport.Optionen
    let hatSchritte: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $optionen.mitTextfassung) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Barrierefreie Textfassung (HTML) beilegen")
                    Text("Eine HTML-Datei mit allen Inhalten und Textalternativen, ohne Gestaltung.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $optionen.mitNotizen) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Speaker Notes einschließen")
                    Text("Im PDF unter jeder Folie (A4 hochkant) und in der Textfassung.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $optionen.seiteProSchritt) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Jeden Code-Schritt als eigene Seite")
                    Text(hatSchritte ? "Wie beim Präsentieren: erst ohne Hervorhebung, dann jeder Schritt."
                                     : "Das Deck hat keine Code-Schritte.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .disabled(!hatSchritte)
        }
        .toggleStyle(.checkbox)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
