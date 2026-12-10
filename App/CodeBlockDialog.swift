import DevDeckCore
import SwiftUI

/// Dialog "Code-Block einfügen": choose language, insert code unchanged (it is escaped) and
/// optionally define steps of the code highlighting – mark lines, "Auswahl als Schritt".
struct CodeBlockDialog: View {
    let insert: (String) -> Void
    @Environment(\.dismiss) private var close
    @AppStorage("lastCodeLanguage") private var language = "swift"
    @State private var code = ""
    @State private var file = ""
    @State private var lineNumbers = false
    @State private var steps: [[Int]] = []
    @State private var linesSelection: Set<Int> = []
    @State private var markedStep: Int?
    @State private var specification = ""
    @State private var specificationError: String?

    /// Common languages (highlight.js name, display name); "" = without highlighting.
    static let languages: [(String, String)] = [
        ("swift", "Swift"), ("kotlin", "Kotlin"), ("typescript", "TypeScript"), ("javascript", "JavaScript"),
        ("python", "Python"), ("java", "Java"), ("go", "Go"), ("rust", "Rust"), ("csharp", "C#"),
        ("cpp", "C++"), ("sql", "SQL"), ("xml", "HTML / XML"), ("css", "CSS"), ("json", "JSON"),
        ("yaml", "YAML"), ("diff", "Diff"), ("bash", "Shell"), ("markdown", "Markdown"), ("", "Ohne Hervorhebung"),
    ]

    private var lines: [String] { code.components(separatedBy: "\n") }

    /// Lines that no longer match any code (e.g. after shortening the code).
    private var stepsValid: Bool { steps.allSatisfy { $0.allSatisfy { $0 <= lines.count } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Code-Block einfügen").font(.headline)
            Picker("Sprache", selection: $language) {
                ForEach(Self.languages, id: \.0) { identifier, name in Text(LocalizedStringKey(name)).tag(identifier) }
            }

            HStack(alignment: .bottom, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dateiname").font(.subheadline)
                    TextField("Dateiname", text: $file, prompt: Text("z. B. Billing.swift"))
                        .labelsHidden()
                        .accessibilityLabel("Dateiname über dem Code")
                        .frame(width: 200)
                }
                Toggle("Zeilennummern anzeigen", isOn: $lineNumbers)
                Spacer()
            }

            Text("Code").font(.subheadline)
            TextEditor(text: $code)
                .font(.body.monospaced())
                .autocorrectionDisabled()
                .frame(height: 170)
                .border(.separator)
                .accessibilityLabel("Code, wird unverändert übernommen")

            Divider()
            Text("Schritte (optional)").font(.subheadline)
            Text("Zeilen markieren (⇧ oder ⌘ für mehrere) und „Auswahl als Schritt“ wählen. Beim Präsentieren werden die Schritte nacheinander hervorgehoben.")
                .font(.caption).foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 12) {
                linesList
                stepList
            }
            .frame(height: 210)

            HStack {
                Text("Sonderzeichen wie < und & werden automatisch maskiert.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Abbrechen", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                Button("Einfügen") {
                    insert(CodeBlock.html(code: code, language: language.isEmpty ? nil : language, steps: steps,
                                                file: file.trimmingCharacters(in: .whitespaces).isEmpty ? nil : file.trimmingCharacters(in: .whitespaces),
                                                lineNumbers: lineNumbers))
                    close()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !stepsValid || specificationError != nil)
            }
        }
        .padding(20)
        .frame(width: 760)
        .onChange(of: steps) { _, new in specification = CodeSteps.specification(new); specificationError = nil }
    }

    // MARK: Lines

    private var linesList: some View {
        List(selection: $linesSelection) {
            ForEach(Array(lines.enumerated()), id: \.offset) { index, line in
                let number = index + 1
                HStack(spacing: 8) {
                    Text("\(number)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                    Text(line.isEmpty ? " " : line)
                        .font(.body.monospaced())
                        .lineLimit(1)
                }
                .listRowBackground(belongsToMarkedStep(number) ? Color.accentColor.opacity(0.18) : nil)
                .tag(number)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Zeile \(number): \(line.isEmpty ? "empty" : line)")
            }
        }
        .listStyle(.bordered)
        .frame(minWidth: 380)
        .accessibilityLabel("Zeilen des Codes")
    }

    private func belongsToMarkedStep(_ line: Int) -> Bool {
        guard let index = markedStep, steps.indices.contains(index) else { return false }
        return steps[index].contains(line)
    }

    // MARK: Steps

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Auswahl als Schritt") {
                steps.append(linesSelection.sorted())
                linesSelection = []
            }
            .disabled(linesSelection.isEmpty)

            List {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, lines in
                    HStack {
                        Text("Schritt \(index + 1): \(CodeSteps.description(lines, language: AppLanguage.code))")
                            .lineLimit(1)
                        Spacer()
                        Button("Nach oben", systemImage: "chevron.up") { steps.swapAt(index, index - 1) }
                            .disabled(index == 0)
                        Button("Nach unten", systemImage: "chevron.down") { steps.swapAt(index, index + 1) }
                            .disabled(index == steps.count - 1)
                        Button("Entfernen", systemImage: "xmark") { steps.remove(at: index) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .contentShape(.rect)
                    .onHover { inside in markedStep = inside ? index : (markedStep == index ? nil : markedStep) }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Schritt \(index + 1): \(CodeSteps.description(lines, language: AppLanguage.code))")
                }
            }
            .listStyle(.bordered)
            .overlay {
                if steps.isEmpty {
                    Text("Noch keine Schritte").foregroundStyle(.secondary)
                }
            }

            TextField("Angabe", text: $specification, prompt: Text("z. B. 2 | 3-5 | 7, 9"))
                .font(.body.monospaced())
                .onSubmit(adoptSpecification)
                .onChange(of: specification) { _, _ in adoptSpecification() }
                .accessibilityLabel("Schrittangabe als Text")
            if let specificationError {
                Text(specificationError).font(.caption).foregroundStyle(.red)
            } else if !stepsValid {
                Text("Ein Schritt nennt eine Zeile, die es im Code nicht gibt.").font(.caption).foregroundStyle(.red)
            }
        }
        .frame(minWidth: 300)
    }

    private func adoptSpecification() {
        guard specification != CodeSteps.specification(steps) else { return }
        do {
            steps = try CodeSteps.read(specification)
            specificationError = nil
        } catch let error as CodeSteps.Failure {
            specificationError = error.message
        } catch {
            specificationError = String(localized: "Ungültige Angabe.")
        }
    }
}
