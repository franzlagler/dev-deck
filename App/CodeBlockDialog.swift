import DevDeckCore
import SwiftUI

/// Dialog „Code-Block einfügen“: Sprache wählen, Code unverändert einfügen (wird maskiert) und
/// optional Schritte der Code-Hervorhebung festlegen – Zeilen markieren, „Auswahl als Schritt“.
struct CodeBlockDialog: View {
    let einfuegen: (String) -> Void
    @Environment(\.dismiss) private var schliessen
    @AppStorage("letzteCodeSprache") private var sprache = "swift"
    @State private var code = ""
    @State private var datei = ""
    @State private var zeilennummern = false
    @State private var schritte: [[Int]] = []
    @State private var zeilenAuswahl: Set<Int> = []
    @State private var markierterSchritt: Int?
    @State private var angabe = ""
    @State private var angabeFehler: String?

    /// Gängige Sprachen (highlight.js-Name, Anzeigename); „“ = ohne Hervorhebung.
    static let sprachen: [(String, String)] = [
        ("swift", "Swift"), ("kotlin", "Kotlin"), ("typescript", "TypeScript"), ("javascript", "JavaScript"),
        ("python", "Python"), ("java", "Java"), ("go", "Go"), ("rust", "Rust"), ("csharp", "C#"),
        ("cpp", "C++"), ("sql", "SQL"), ("xml", "HTML / XML"), ("css", "CSS"), ("json", "JSON"),
        ("yaml", "YAML"), ("diff", "Diff"), ("bash", "Shell"), ("markdown", "Markdown"), ("", "Ohne Hervorhebung"),
    ]

    private var zeilen: [String] { code.components(separatedBy: "\n") }

    /// Zeilen, die zu keinem Code mehr passen (z. B. nach Kürzen des Codes).
    private var schritteGueltig: Bool { schritte.allSatisfy { $0.allSatisfy { $0 <= zeilen.count } } }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Code-Block einfügen").font(.headline)
            Picker("Sprache", selection: $sprache) {
                ForEach(Self.sprachen, id: \.0) { kennung, name in Text(LocalizedStringKey(name)).tag(kennung) }
            }

            HStack(alignment: .bottom, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Dateiname").font(.subheadline)
                    TextField("Dateiname", text: $datei, prompt: Text("z. B. Billing.swift"))
                        .labelsHidden()
                        .accessibilityLabel("Dateiname über dem Code")
                        .frame(width: 200)
                }
                Toggle("Zeilennummern anzeigen", isOn: $zeilennummern)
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
                zeilenListe
                schrittListe
            }
            .frame(height: 210)

            HStack {
                Text("Sonderzeichen wie < und & werden automatisch maskiert.")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }
                    .keyboardShortcut(.cancelAction)
                Button("Einfügen") {
                    einfuegen(CodeBlock.html(code: code, sprache: sprache.isEmpty ? nil : sprache, schritte: schritte,
                                                datei: datei.trimmingCharacters(in: .whitespaces).isEmpty ? nil : datei.trimmingCharacters(in: .whitespaces),
                                                zeilennummern: zeilennummern))
                    schliessen()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(code.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || !schritteGueltig || angabeFehler != nil)
            }
        }
        .padding(20)
        .frame(width: 760)
        .onChange(of: schritte) { _, neu in angabe = CodeSchritte.angabe(neu); angabeFehler = nil }
    }

    // MARK: Zeilen

    private var zeilenListe: some View {
        List(selection: $zeilenAuswahl) {
            ForEach(Array(zeilen.enumerated()), id: \.offset) { index, zeile in
                let nummer = index + 1
                HStack(spacing: 8) {
                    Text("\(nummer)")
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 28, alignment: .trailing)
                    Text(zeile.isEmpty ? " " : zeile)
                        .font(.body.monospaced())
                        .lineLimit(1)
                }
                .listRowBackground(gehoertZuMarkiertemSchritt(nummer) ? Color.accentColor.opacity(0.18) : nil)
                .tag(nummer)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Zeile \(nummer): \(zeile.isEmpty ? "leer" : zeile)")
            }
        }
        .listStyle(.bordered)
        .frame(minWidth: 380)
        .accessibilityLabel("Zeilen des Codes")
    }

    private func gehoertZuMarkiertemSchritt(_ zeile: Int) -> Bool {
        guard let index = markierterSchritt, schritte.indices.contains(index) else { return false }
        return schritte[index].contains(zeile)
    }

    // MARK: Schritte

    private var schrittListe: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button("Auswahl als Schritt") {
                schritte.append(zeilenAuswahl.sorted())
                zeilenAuswahl = []
            }
            .disabled(zeilenAuswahl.isEmpty)

            List {
                ForEach(Array(schritte.enumerated()), id: \.offset) { index, zeilen in
                    HStack {
                        Text("Schritt \(index + 1): \(CodeSchritte.beschreibung(zeilen, sprache: AppSprache.code))")
                            .lineLimit(1)
                        Spacer()
                        Button("Nach oben", systemImage: "chevron.up") { schritte.swapAt(index, index - 1) }
                            .disabled(index == 0)
                        Button("Nach unten", systemImage: "chevron.down") { schritte.swapAt(index, index + 1) }
                            .disabled(index == schritte.count - 1)
                        Button("Entfernen", systemImage: "xmark") { schritte.remove(at: index) }
                    }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .contentShape(.rect)
                    .onHover { drin in markierterSchritt = drin ? index : (markierterSchritt == index ? nil : markierterSchritt) }
                    .accessibilityElement(children: .contain)
                    .accessibilityLabel("Schritt \(index + 1): \(CodeSchritte.beschreibung(zeilen, sprache: AppSprache.code))")
                }
            }
            .listStyle(.bordered)
            .overlay {
                if schritte.isEmpty {
                    Text("Noch keine Schritte").foregroundStyle(.secondary)
                }
            }

            TextField("Angabe", text: $angabe, prompt: Text("z. B. 2 | 3-5 | 7, 9"))
                .font(.body.monospaced())
                .onSubmit(uebernimmAngabe)
                .onChange(of: angabe) { _, _ in uebernimmAngabe() }
                .accessibilityLabel("Schrittangabe als Text")
            if let angabeFehler {
                Text(angabeFehler).font(.caption).foregroundStyle(.red)
            } else if !schritteGueltig {
                Text("Ein Schritt nennt eine Zeile, die es im Code nicht gibt.").font(.caption).foregroundStyle(.red)
            }
        }
        .frame(minWidth: 300)
    }

    private func uebernimmAngabe() {
        guard angabe != CodeSchritte.angabe(schritte) else { return }
        do {
            schritte = try CodeSchritte.lies(angabe)
            angabeFehler = nil
        } catch let fehler as CodeSchritte.Fehler {
            angabeFehler = fehler.meldung
        } catch {
            angabeFehler = String(localized: "Ungültige Angabe.")
        }
    }
}
