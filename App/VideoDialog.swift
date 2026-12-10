import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// Insert video (ADR 0014): exactly the information that WCAG 2.1 AA requires.
/// With sound: subtitle file and a statement on audio description. Without sound: description.
struct VideoDialog: View {
    @Binding var deck: Deck
    let oeffneMedien: () -> Void
    let einfuegen: (String) -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var medium: String?
    @State private var mitTon = true
    @State private var untertitel: String?
    @State private var audiodeskription: Audiodeskription?
    @State private var beschreibung = ""
    @State private var untertitelImportieren = false

    private var videos: [String] { deck.medien.keys.filter { Deck.art(vonMedium: $0) == .video }.sorted() }
    /// Only the subtitles of the chosen video.
    private var untertitelDateien: [String] { medium.map { deck.zubehoer(vonVideo: $0).untertitel } ?? [] }
    private var standbild: String? { medium.flatMap { deck.zubehoer(vonVideo: $0).standbild } }

    private var bereit: Bool {
        guard medium != nil else { return false }
        return mitTon ? (untertitel != nil && audiodeskription != nil)
                      : !beschreibung.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Video einfügen").font(.title3.bold())
            if videos.isEmpty {
                ContentUnavailableView {
                    Label("Noch keine Videos", systemImage: "play.rectangle")
                } description: {
                    Text("Füge zuerst im Medien-Bereich ein Video hinzu (MP4, MOV oder M4V).")
                } actions: {
                    Button("Medien öffnen") { schliessen(); oeffneMedien() }
                }
            } else {
                Form {
                    Picker("Video", selection: $medium) {
                        Text("Bitte wählen").tag(String?.none)
                        ForEach(videos, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    Picker("Ton", selection: $mitTon) {
                        Text("Mit Ton").tag(true)
                        Text("Ohne Ton").tag(false)
                    }
                    .pickerStyle(.radioGroup)
                    .horizontalRadioGroupLayout()
                    if mitTon {
                        Picker("Untertitel", selection: $untertitel) {
                            Text("Bitte wählen").tag(String?.none)
                            ForEach(untertitelDateien, id: \.self) { Text($0).tag(Optional($0)) }
                        }
                        if medium != nil {
                            LabeledContent("") {
                                Button("Untertitel hinzufügen …") { untertitelImportieren = true }
                            }
                        }
                        if medium != nil && untertitelDateien.isEmpty {
                            Text("Ein Video mit Ton braucht Untertitel als WebVTT-Datei (.vtt).")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Picker("Audiodeskription", selection: $audiodeskription) {
                            Text("Bitte wählen").tag(Audiodeskription?.none)
                            Text("Nicht nötig – das Bild zeigt nichts, was man nicht hört").tag(Audiodeskription?.some(.nichtNoetig))
                            Text("Im Ton enthalten").tag(Audiodeskription?.some(.imTon))
                        }
                        TextField("Beschreibung (optional)", text: $beschreibung, axis: .vertical)
                            .lineLimit(1...3)
                    } else {
                        TextField("Beschreibung: Was ist zu sehen?", text: $beschreibung, axis: .vertical)
                            .lineLimit(2...4)
                        Text("Ein Video ohne Ton braucht eine Beschreibung; sie steht als Bildunterschrift darunter.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .formStyle(.grouped)
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { schliessen() }.keyboardShortcut(.cancelAction)
                Button("Einfügen") { fuegeEin() }.keyboardShortcut(.defaultAction).disabled(!bereit)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear {
            if videos.count == 1 { medium = videos[0] }
            if untertitelDateien.count == 1 { untertitel = untertitelDateien[0] }
        }
        .onChange(of: medium) { _, _ in untertitel = untertitelDateien.count == 1 ? untertitelDateien[0] : nil }
        .fileImporter(isPresented: $untertitelImportieren, allowedContentTypes: [UTType(filenameExtension: "vtt") ?? .plainText]) { ergebnis in
            guard case .success(let url) = ergebnis, let medium else { return }
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            if let daten = try? Data(contentsOf: url) {
                untertitel = deck.fuegeUntertitelHinzu(dateiname: url.lastPathComponent, daten: daten, zuVideo: medium)
            }
        }
    }

    private func fuegeEin() {
        guard let medium else { return }
        let html = deck.videoHTML(.init(medium: medium, mitTon: mitTon, untertitel: mitTon ? untertitel : nil,
                                        audiodeskription: mitTon ? audiodeskription : nil,
                                        beschreibung: beschreibung, standbild: standbild))
        schliessen()
        einfuegen(html)
    }
}
