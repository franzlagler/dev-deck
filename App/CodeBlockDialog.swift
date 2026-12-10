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
        ("yaml", "YAML"), ("diff", "Diff"), ("bash", "Shell"), ("markdown", "Markdown"), ("", "No highlighting"),
    ]

    private var lines: [String] { code.components(separatedBy: "\n") }

    /// Lines that no longer match any code (e.g. after shortening the code).
    private var stepsValid: Bool { steps.allSatisfy { $0.allSatisfy { $0 <= lines.count } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Insert Code Block").font(.headline)
            Picker("Language", selection: $language) {
                ForEach(Self.languages, id: \.0) { identifier, name in Text(LocalizedStringKey(name)).tag(identifier) }
            }

            HStack(alignment: .bottom, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("File name").font(.subheadline)
                    TextField("File name", text: $file, prompt: Text("e.g. Billing.swift"))
                        .labelsHidden()
                        .accessibilityLabel("File name above the code")
                        .frame(width: 200)
                }
                Toggle("Show line numbers", isOn: $lineNumbers)
                Spacer()
            }

            Text("Code").font(.subheadline)
            TextEditor(text: $code)
                .font(.body.monospaced())
                .autocorrectionDisabled()
                .frame(height: 170)
                .border(.separator)
                .accessibilityLabel("Code, inserted as is")

            Divider()
            Text("Steps (optional)").font(.subheadline)
            Text("Select lines (⇧ or ⌘ for several) and choose “Selection as Step”. When presenting, the steps are highlighted one after another.")
                .font(.caption).foregroundStyle(.secondary)

            HStack(alignment: .top, spacing: 12) {
                linesList
                stepList
            }
            .frame(height: 210)

            HStack {
                Text("Special characters like < and & are escaped automatically.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Cancel", role: .cancel) { close() }
                    .keyboardShortcut(.cancelAction)
                Button("Insert") {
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
                .accessibilityLabel("Line \(number): \(line.isEmpty ? "empty" : line)")
            }
        }
        .listStyle(.bordered)
        .frame(minWidth: 380)
        .accessibilityLabel("Lines of code")
    }

    private func belongsToMarkedStep(_ line: Int) -> Bool {
        guard let index = markedStep, steps.indices.contains(index) else { return false }
        return steps[index].contains(line)
    }

    // MARK: Steps

    private var stepList: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Selection as Step") {
                steps.append(linesSelection.sorted())
                linesSelection = []
            }
            .disabled(linesSelection.isEmpty)

            List {
                ForEach(Array(steps.enumerated()), id: \.offset) { index, lines in
                    HStack {
                        Text("Step \(index + 1): \(CodeSteps.description(lines, language: AppLanguage.code))")
                            .lineLimit(1)
                        Spacer()
                        Button("Move Up", systemImage: "chevron.up") { steps.swapAt(index, index - 1) }
                            .disabled(index == 0)
                        Button("Move Down", systemImage: "chevron.down") { steps.swapAt(index, index + 1) }
                            .disabled(index == steps.count - 1)
                        Button("Remove", systemImage: "xmark") { steps.remove(at: index) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .contentShape(.rect)
                    .onHover { inside in markedStep = inside ? index : (markedStep == index ? nil : markedStep) }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Step \(index + 1): \(CodeSteps.description(lines, language: AppLanguage.code))")
                }
            }
            .listStyle(.bordered)
            .overlay {
                if steps.isEmpty {
                    Text("No steps yet").foregroundStyle(.secondary)
                }
            }

            TextField("Specification", text: $specification, prompt: Text("e.g. 2 | 3-5 | 7, 9"))
                .font(.body.monospaced())
                .onSubmit(adoptSpecification)
                .onChange(of: specification) { _, _ in adoptSpecification() }
                .accessibilityLabel("Steps as text")
            if let specificationError {
                Text(specificationError).font(.caption).foregroundStyle(.red)
            } else if !stepsValid {
                Text("A step names a line that does not exist in the code.").font(.caption).foregroundStyle(.red)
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
            specificationError = String(localized: "Invalid specification.")
        }
    }
}
