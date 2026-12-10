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
            Text("Insert Video").font(.title3.bold())
            if videos.isEmpty {
                ContentUnavailableView {
                    Label("No videos yet", systemImage: "play.rectangle")
                } description: {
                    Text("First add a video in the media sidebar (MP4, MOV or M4V).")
                } actions: {
                    Button("Open Media") { close(); openMedia() }
                }
            } else {
                Form {
                    Picker("Video", selection: $medium) {
                        Text("Please choose").tag(String?.none)
                        ForEach(videos, id: \.self) { Text($0).tag(Optional($0)) }
                    }
                    Picker("Sound", selection: $withTone) {
                        Text("With sound").tag(true)
                        Text("Without sound").tag(false)
                    }
                    .pickerStyle(.radioGroup)
                    .horizontalRadioGroupLayout()
                    if withTone {
                        Picker("Captions", selection: $subtitle) {
                            Text("Please choose").tag(String?.none)
                            ForEach(subtitleFiles, id: \.self) { Text($0).tag(Optional($0)) }
                        }
                        if medium != nil {
                            LabeledContent("") {
                                Button("Add Captions …") { subtitleIngest = true }
                            }
                        }
                        if medium != nil && subtitleFiles.isEmpty {
                            Text("A video with sound needs captions as a WebVTT file (.vtt).")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        Picker("Audio description", selection: $audioDescription) {
                            Text("Please choose").tag(AudioDescription?.none)
                            Text("Not needed – the picture shows nothing you cannot hear").tag(AudioDescription?.some(.notNecessary))
                            Text("Included in the sound").tag(AudioDescription?.some(.inTone))
                        }
                        TextField("Description (optional)", text: $description, axis: .vertical)
                            .lineLimit(1...3)
                    } else {
                        TextField("Description: what is shown?", text: $description, axis: .vertical)
                            .lineLimit(2...4)
                        Text("A video without sound needs a description; it appears as a caption below.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .formStyle(.grouped)
            }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { close() }.keyboardShortcut(.cancelAction)
                Button("Insert") { addA() }.keyboardShortcut(.defaultAction).disabled(!ready)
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
