import DevDeckCore
import SwiftUI
import UniformTypeIdentifiers

/// Insert video (ADR 0014): exactly the information that WCAG 2.1 AA requires.
/// With sound: subtitle file and a statement on audio description. Without sound: description.
struct VideoDialog: View {
    @Binding var deck: Deck
    let openMedia: () -> Void
    let insert: (String) -> Void

    @Environment(\.dismiss) private var close
    @State private var medium: String?
    @State private var withTone = true
    @State private var subtitle: String?
    @State private var audioDescription: AudioDescription?
    @State private var description = ""
    @State private var subtitleIngest = false

    private var videos: [String] { deck.media.keys.filter { Deck.kind(ofMedium: $0) == .video }.sorted() }
    /// Only the subtitles of the chosen video.
    private var subtitleFiles: [String] { medium.map { deck.accessories(ofVideo: $0).subtitle } ?? [] }
    private var stillImage: String? { medium.flatMap { deck.accessories(ofVideo: $0).stillImage } }

    private var ready: Bool {
        guard medium != nil else { return false }
        return withTone ? (subtitle != nil && audioDescription != nil)
                      : !description.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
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
                    Button("Medien öffnen") { close(); openMedia() }
                }
            } else {
                Form {
                    Picker("Video", selection: $medium) {
                        Text("Bitte wählen").tag(String?.none)
                        ForEach(videos, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    Picker("Ton", selection: $withTone) {
                        Text("Mit Ton").tag(true)
                        Text("Ohne Ton").tag(false)
                    }
                    .pickerStyle(.radioGroup)
                    .horizontalRadioGroupLayout()
                    if withTone {
                        Picker("Untertitel", selection: $subtitle) {
                            Text("Bitte wählen").tag(String?.none)
                            ForEach(subtitleFiles, id: \.self) { Text($0).tag(Optional($0)) }
                        }
                        if medium != nil {
                            LabeledContent("") {
                                Button("Untertitel hinzufügen …") { subtitleIngest = true }
                            }
                        }
                        if medium != nil && subtitleFiles.isEmpty {
                            Text("Ein Video mit Ton braucht Untertitel als WebVTT-Datei (.vtt).")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Picker("Audiodeskription", selection: $audioDescription) {
                            Text("Bitte wählen").tag(AudioDescription?.none)
                            Text("Nicht nötig – das Bild zeigt nichts, was man nicht hört").tag(AudioDescription?.some(.notNecessary))
                            Text("Im Ton enthalten").tag(AudioDescription?.some(.inTone))
                        }
                        TextField("Beschreibung (optional)", text: $description, axis: .vertical)
                            .lineLimit(1...3)
                    } else {
                        TextField("Beschreibung: Was ist zu sehen?", text: $description, axis: .vertical)
                            .lineLimit(2...4)
                        Text("Ein Video ohne Ton braucht eine Beschreibung; sie steht als Bildunterschrift darunter.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .formStyle(.grouped)
            }
            HStack {
                Spacer()
                Button("Abbrechen", role: .cancel) { close() }.keyboardShortcut(.cancelAction)
                Button("Einfügen") { addA() }.keyboardShortcut(.defaultAction).disabled(!ready)
            }
        }
        .padding(20)
        .frame(width: 520)
        .onAppear {
            if videos.count == 1 { medium = videos[0] }
            if subtitleFiles.count == 1 { subtitle = subtitleFiles[0] }
        }
        .onChange(of: medium) { _, _ in subtitle = subtitleFiles.count == 1 ? subtitleFiles[0] : nil }
        .fileImporter(isPresented: $subtitleIngest, allowedContentTypes: [UTType(filenameExtension: "vtt") ?? .plainText]) { result in
            guard case .success(let url) = result, let medium else { return }
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            if let data = try? Data(contentsOf: url) {
                subtitle = deck.addSubtitleAdd(fileName: url.lastPathComponent, data: data, toVideo: medium)
            }
        }
    }

    private func addA() {
        guard let medium else { return }
        let html = deck.videoHTML(.init(medium: medium, withTone: withTone, subtitle: withTone ? subtitle : nil,
                                        audioDescription: withTone ? audioDescription : nil,
                                        description: description, stillImage: stillImage))
        close()
        insert(html)
    }
}
