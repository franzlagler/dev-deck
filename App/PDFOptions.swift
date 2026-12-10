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
                    Text("Include accessible text version (HTML)")
                    Text("An HTML file with all content and text alternatives, without styling.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $options.withNotes) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Include speaker notes")
                    Text("In the PDF below each slide (A4 portrait) and in the text version.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            Toggle(isOn: $options.pagePerStep) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("Each code step as its own page")
                    Text(hasSteps ? "As when presenting: first without highlighting, then each step."
                                     : "The deck has no code steps.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .disabled(!hasSteps)
        }
        .toggleStyle(.checkbox)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
