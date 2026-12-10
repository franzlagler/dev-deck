import DevDeckCore
import SwiftUI

/// Options of the PDF export as checkboxes stacked vertically, without their own background – as in Keynote.
struct PDFOptions: View {
    @Binding var options: VisualExport.Options
    let hasSteps: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $options.withTextVersion) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Barrierefreie Textfassung (HTML) beilegen")
                    Text("Eine HTML-Datei mit allen Inhalten und Textalternativen, ohne Gestaltung.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $options.withNotes) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Speaker Notes einschließen")
                    Text("Im PDF unter jeder Folie (A4 hochkant) und in der Textfassung.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $options.pagePerStep) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Jeden Code-Schritt als eigene Seite")
                    Text(hasSteps ? "Wie beim Präsentieren: erst ohne Hervorhebung, dann jeder Schritt."
                                     : "Das Deck hat keine Code-Schritte.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .disabled(!hasSteps)
        }
        .toggleStyle(.checkbox)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
