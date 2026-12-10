import DevDeckCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// Collapsible area on the right: add, rename, delete the deck's media,
/// for images set the text alternative and copy as a ready-made `<img>`.
/// Videos and subtitle files are media as well; videos are inserted via the element "Video".
struct MediaRange: View {
    @Binding var deck: Deck
    /// Einfügen ▸ Medium hinzufügen: opens the file picker on appearing or immediately.
    @Binding var importRequest: Bool

    @State private var selection: String?
    @State private var imported = false
    @State private var message: String?
    @State private var rename: String?
    @State private var newName = ""
    @State private var deleteConfirm: String?

    /// The still image and subtitles of a video are not in the list but in the video's details.
    private var names: [String] { deck.mainMedia }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Medien").font(.headline)
                Spacer()
                Button("Medium hinzufügen", systemImage: "plus") { imported = true }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Bilder, Videos und Untertitel ins Deck übernehmen")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if names.isEmpty {
                ContentUnavailableView {
                    Label("Keine Medien", systemImage: "photo.on.rectangle")
                } description: {
                    Text("Bilder, Videos oder Untertitel hierher ziehen oder mit + hinzufügen.")
                }
                .frame(maxHeight: .infinity)
            } else {
                List(selection: $selection) {
                    ForEach(names, id: \.self) { name in
                        let kind = Deck.kind(ofMedium: name)
                        MediaLine(name: name, kind: kind,
                                    preview: kind == .video ? deck.accessories(ofVideo: name).stillImage.flatMap { deck.media[$0] } : deck.media[name],
                                    usages: deck.usages(ofMedium: name).count,
                                    withoutTextAlternative: kind == .image && deck.textAlternative(ofMedium: name) == TextAlternative())
                            .tag(name)
                            .contextMenu { actions(for: name) }
                            // Dragging: into the HTML field inserts the image, onto the preview of a title slide
                            // or section sets it as the background. Videos are inserted by the element "Video".
                            .draggable(kind == .image ? deck.imageHTML(forMedium: name) : "")
                    }
                }
                .listStyle(.inset)
                .onDeleteCommand { if let selection { delete(selection) } }
                // The list takes up the remaining space and scrolls; the window does not grow with it.
                .frame(minHeight: 60, maxHeight: .infinity)

                if let selection, deck.media[selection] != nil {
                    Divider()
                    // Own scroll area without a minimum height: The window is never dragged larger.
                    ScrollView {
                        MediaDetails(deck: $deck, name: selection,
                                      copy: { copyImage(selection) },
                                      renameFor: { beginRename(selection) },
                                      replace: { replace(selection) })
                    }
                    .frame(minHeight: 0, maxHeight: 360)
                    .layoutPriority(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .dropDestination(for: URL.self) { urls, _ in ingest(urls) }
        .onAppear { if importRequest { importRequest = false; imported = true } }
        .onChange(of: importRequest) { _, new in if new { importRequest = false; imported = true } }
        .fileImporter(isPresented: $imported,
                      allowedContentTypes: [.png, .jpeg, .gif, .webP, .svg, .mpeg4Movie, .quickTimeMovie, .movie]
                          + [UTType(filenameExtension: "vtt")].compactMap { $0 },
                      allowsMultipleSelection: true) { result in
            if case .success(let urls) = result { _ = ingest(urls) }
        }
        .alert("Medium umbenennen", isPresented: Binding(get: { rename != nil }, set: { if !$0 { rename = nil } })) {
            TextField("Name", text: $newName)
            Button("Umbenennen") { renameFor() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Endung bleibt. Folien, die das Medium unter dem alten Namen verwenden, zeigen danach einen Verweisfehler.")
        }
        .confirmationDialog("Medium löschen?", isPresented: Binding(get: { deleteConfirm != nil }, set: { if !$0 { deleteConfirm = nil } })) {
            Button("Löschen", role: .destructive) { if let name = deleteConfirm { remove(name) } }
        } message: {
            let count = deleteConfirm.map { deck.usages(ofMedium: $0).count } ?? 0
            Text(count == 1 ? "Eine Folie verwendet das Medium noch und zeigt danach einen Verweisfehler."
                             : "\(count) Folien verwenden das Medium noch und zeigen danach einen Verweisfehler.")
        }
        .alert("Medien", isPresented: Binding(get: { message != nil }, set: { if !$0 { message = nil } })) {
            Button("OK") {}
        } message: {
            Text(message ?? "")
        }
    }

    @ViewBuilder
    private func actions(`for` name: String) -> some View {
        if Deck.kind(ofMedium: name) == .image {
            Button("Bild-HTML kopieren") { copyImage(name) }
        }
        Button("Umbenennen …") { beginRename(name) }
        if Deck.kind(ofMedium: name) == .image {
            Button("Ersetzen …") { replace(name) }
        }
        Divider()
        Button("Löschen …", role: .destructive) { delete(name) }
    }

    // MARK: Actions

    private func copyImage(_ name: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(deck.imageHTML(forMedium: name), forType: .string)
        AccessibilityNotification.Announcement(String(localized: "Bild-HTML kopiert")).post()
    }

    /// Replaces the image with another file; name, text alternative and references (including backgrounds) are kept.
    private func replace(_ name: String) {
        let ending = (name as NSString).pathExtension
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = (ending.lowercased() == "jpg" ? ["jpg", "jpeg"] : [ending]).compactMap { UTType(filenameExtension: $0) }
        panel.message = String(localized: "Neue Datei für „\(name)“ wählen. Name, Textalternative und Verweise bleiben.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let data = try? Data(contentsOf: url) else {
            message = String(localized: "Die Datei „\(url.lastPathComponent)“ konnte nicht gelesen werden.")
            return
        }
        do {
            var new = deck
            try new.replaceMedium(name, through: data, fileName: url.lastPathComponent)
            deck = new
            AccessibilityNotification.Announcement(String(localized: "Medium ersetzt")).post()
        } catch {
            message = error.localizedDescription
        }
    }

    private func beginRename(_ name: String) {
        newName = (name as NSString).deletingPathExtension
        rename = name
    }

    private func renameFor() {
        guard let alt = rename else { return }
        do {
            let new = try deck.renameMediumFor(alt, in: newName)
            if selection == alt { selection = new }
        } catch {
            message = error.localizedDescription
        }
        rename = nil
    }

    /// Unused media are deleted immediately, used ones only after confirmation.
    private func delete(_ name: String) {
        if deck.usages(ofMedium: name).isEmpty { remove(name) } else { deleteConfirm = name }
    }

    private func remove(_ name: String) {
        deck.deleteMedium(name)
        if selection == name { selection = nil }
        deleteConfirm = nil
    }

    /// Takes over image files as media into the deck – in one undo step. They are inserted via "Bild-HTML kopieren".
    private func ingest(_ urls: [URL]) -> Bool {
        var rejected: [String] = []
        var new = deck
        var last: String?
        var videos: [(name: String, data: Data)] = []
        var withoutVideo: [String] = []
        for url in urls {
            let access = url.startAccessingSecurityScopedResource()
            defer { if access { url.stopAccessingSecurityScopedResource() } }
            guard Deck.isSupportedMedium(url.lastPathComponent), let data = try? Data(contentsOf: url) else {
                rejected.append(url.lastPathComponent)
                continue
            }
            // Subtitles belong to a video: to the one with the same name, otherwise via the video's details.
            if Deck.kind(ofMedium: url.lastPathComponent) == .subtitle {
                if let video = new.videoForSubtitle(url.lastPathComponent) {
                    new.addSubtitleAdd(fileName: url.lastPathComponent, data: data, toVideo: video)
                    last = video
                } else {
                    withoutVideo.append(url.lastPathComponent)
                }
                continue
            }
            let name = new.addMediumAdd(fileName: url.lastPathComponent, data: data)
            if Deck.kind(ofMedium: name) == .video { videos.append((name, data)) }
            last = name
        }
        if new != deck { deck = new }
        generateStillImages(videos)
        if let last { selection = last }
        if !rejected.isEmpty {
            let extensions = Deck.mediaExtensions.sorted().joined(separator: ", ")
            message = String(localized: "Nur Bilder, Videos und Untertitel (\(extensions)) können Medien sein: \(rejected.joined(separator: ", "))")
        }
        if !withoutVideo.isEmpty {
            message = String(localized: "Untertitel gehören zu einem Video. Wähle das Video aus und füge sie dort mit „Untertitel hinzufügen …“ hinzu: \(withoutVideo.joined(separator: ", "))")
        }
        return rejected.count + withoutVideo.count < urls.count
    }

    /// Still image of every new video as its own medium (ADR 0014); it later goes into the `poster` attribute.
    private func generateStillImages(_ videos: [(name: String, data: Data)]) {
        for (name, data) in videos {
            Task {
                guard let image = await StillImage.generate(from: data, ending: (name as NSString).pathExtension) else { return }
                if deck.media[name] != nil, deck.accessories(ofVideo: name).stillImage == nil {
                    deck.addStillImageAdd(image, toVideo: name)
                }
            }
        }
    }
}

/// A row of the media list: small preview image, name and notices.
private struct MediaLine: View {
    let name: String
    let kind: Deck.MediaKind
    let preview: Data?
    let usages: Int
    let withoutTextAlternative: Bool

    private var symbol: String {
        switch kind {
        case .image: "photo"
        case .video: "play.rectangle"
        case .subtitle: "captions.bubble"
        }
    }

    private var hint: String {
        [usages == 0 ? String(localized: "unbenutzt") : nil,
         withoutTextAlternative ? String(localized: "ohne Textalternative") : nil].compactMap { $0 }.joined(separator: " · ")
    }

    private var description: String {
        var parts = [String(localized: "Medium \(name)")]
        parts.append(usages == 0 ? String(localized: "unbenutzt")
                     : usages == 1 ? String(localized: "in einer Folie") : String(localized: "in \(usages) Folien"))
        if withoutTextAlternative { parts.append(String(localized: "ohne Textalternative")) }
        return parts.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let preview, let image = NSImage(data: preview) {
                    Image(nsImage: image).resizable().scaledToFit()
                        .overlay { if kind == .video { Image(systemName: "play.fill").foregroundStyle(.white).shadow(radius: 2).accessibilityHidden(true) } }
                } else {
                    Image(systemName: symbol).foregroundStyle(.secondary)
                }
            }
            .frame(width: 44, height: 30)
            .background(.background.secondary, in: .rect(cornerRadius: 3))

            VStack(alignment: .leading, spacing: 2) {
                Text(name).lineLimit(1).truncationMode(.middle)
                if !hint.isEmpty {
                    Text(hint).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
    }
}

/// Details of the selected medium: preview and text alternative.
private struct MediaDetails: View {
    @Binding var deck: Deck
    let name: String
    let copy: () -> Void
    let renameFor: () -> Void
    let replace: () -> Void

    private var alternative: Binding<TextAlternative> {
        Binding(get: { deck.textAlternative(ofMedium: name) },
                set: { deck.setTextAlternative($0, forMedium: name) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            MediaPreview(name: name, media: deck.media)
                .frame(height: 110)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 6))
                .accessibilityHidden(true)

            Text(name).font(.headline).lineLimit(1).truncationMode(.middle).textSelection(.enabled)

            if Deck.kind(ofMedium: name) == .video {
                VideoAccessoriesDetails(deck: $deck, video: name)
                HStack { Button("Umbenennen …", action: renameFor) }
                Text("Einfügen über Einfügen ▸ Video.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                imageDetails
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private var imageDetails: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text("Textalternative").font(.subheadline.weight(.semibold))
                TextField("Was zeigt das Bild?", text: alternative.text, axis: .vertical)
                    .lineLimit(2...5)
                    .disabled(alternative.wrappedValue.decorative)
                    .accessibilityLabel("Textalternative für \(name)")
                Toggle("Rein dekorativ", isOn: alternative.decorative)
                    .help("Das Bild trägt keine Information: alt=\"\"")
                Text("Vorgabe für das alt beim Einfügen. Bereits eingefügte Bilder ändern sich nicht.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button("Bild-HTML kopieren", systemImage: "doc.on.doc", action: copy)
                    .help("Kopiert <img src=… alt=…> zum Einfügen ins HTML einer Slide")
                Button("Umbenennen …", action: renameFor)
                Button("Ersetzen …", action: replace)
                    .help("Tauscht das Bild gegen eine andere Datei aus; Name, Textalternative und Verweise bleiben.")
            }
    }
}

/// Shows a medium via the same URL scheme as the slide preview (also works for SVG).
private struct MediaPreview: NSViewRepresentable {
    let name: String
    let media: [String: Data]

    @MainActor final class Coordinator {
        let schema = MediaSchema()
        var loaded: String?
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.defaultWebpagePreferences.allowsContentJavaScript = false
        configuration.setURLSchemeHandler(context.coordinator.schema, forURLScheme: MediaSchema.name)
        return WKWebView(frame: .zero, configuration: configuration)
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.schema.media = media
        let key = name + "\u{0}" + (media[name]?.metric ?? "")
        guard context.coordinator.loaded != key else { return }
        context.coordinator.loaded = key
        let reference = Deck.reference(onMedium: name)
        let content = switch Deck.kind(ofMedium: name) {
        case .image: #"<img src="\#(reference)" alt="">"#
        // Native controls work without JavaScript; sound is off in the preview.
        case .video: #"<video src="\#(reference)" controls muted></video>"#
        case .subtitle:
            "<pre>" + String(String(decoding: media[name] ?? Data(), as: UTF8.self).prefix(600))
                .replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;") + "</pre>"
        }
        let html = """
        <!doctype html><html><head><meta charset="utf-8"><style>
        html, body { margin: 0; height: 100%; background: #f2f2f2; }
        body { display: flex; align-items: center; justify-content: center; }
        img, video { max-width: 100%; max-height: 100%; object-fit: contain; }
        pre { font: 11px ui-monospace, monospace; margin: 8px; white-space: pre-wrap; align-self: flex-start; }
        </style></head><body>\(content)</body></html>
        """
        webView.loadHTMLString(html, baseURL: MediaSchema.basis)
    }
}

/// Still image and subtitles of a video – visible only here, not in the media list (ADR 0014).
private struct VideoAccessoriesDetails: View {
    @Binding var deck: Deck
    let video: String
    @State private var ingest = false
    @State private var imageChoose = false
    @State private var generates = false

    private var accessories: VideoAccessories { deck.accessories(ofVideo: video) }

    private func firstImage() {
        guard let data = deck.media[video] else { return }
        generates = true
        Task {
            defer { generates = false }
            guard let image = await StillImage.generate(from: data, ending: (video as NSString).pathExtension) else { return }
            deck.addStillImageAdd(image, toVideo: video)
            AccessibilityNotification.Announcement(String(localized: "Standbild ersetzt")).post()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Standbild").font(.subheadline.weight(.semibold))
            if let stillImage = accessories.stillImage, let data = deck.media[stillImage], let image = NSImage(data: data) {
                Image(nsImage: image).resizable().scaledToFit().frame(maxHeight: 60)
                    .clipShape(.rect(cornerRadius: 4))
                    .accessibilityHidden(true)
                Text("Steht im PDF und solange das Video nicht läuft.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Wird erzeugt …").font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Bild wählen …") { imageChoose = true }
                    .help("Ein eigenes Bild als Standbild verwenden")
                Button("Erstes Bild verwenden") { firstImage() }
                    .disabled(generates)
                    .help("Das Standbild wieder aus dem ersten Bild des Videos erzeugen")
            }
            .controlSize(.small)
            .background {
                // Own file dialog on its own view – two fileImporters on the same view interfere with each other.
                Color.clear.fileImporter(isPresented: $imageChoose, allowedContentTypes: [.png, .jpeg, .gif, .webP, .heic, .tiff]) { result in
                    guard case .success(let url) = result else { return }
                    let access = url.startAccessingSecurityScopedResource()
                    defer { if access { url.stopAccessingSecurityScopedResource() } }
                    if let data = try? Data(contentsOf: url), let jpeg = StillImage.jpeg(from: data) {
                        deck.addStillImageAdd(jpeg, toVideo: video)
                        AccessibilityNotification.Announcement(String(localized: "Standbild ersetzt")).post()
                    }
                }
            }
        }
        VStack(alignment: .leading, spacing: 6) {
            Text("Untertitel").font(.subheadline.weight(.semibold))
            if accessories.subtitle.isEmpty {
                Text("Keine – ein Video mit Ton braucht Untertitel als WebVTT-Datei (.vtt).")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(accessories.subtitle, id: \.self) { file in
                HStack {
                    Label(file, systemImage: "captions.bubble").lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Entfernen", systemImage: "minus.circle") { deck.removeSubtitle(file, ofVideo: video) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("Untertitel entfernen")
                        .accessibilityLabel("Untertitel \(file) entfernen")
                }
            }
            Button("Untertitel hinzufügen …", systemImage: "plus") { ingest = true }
                .buttonStyle(.borderless)
        }
        .fileImporter(isPresented: $ingest, allowedContentTypes: [UTType(filenameExtension: "vtt") ?? .plainText],
                      allowsMultipleSelection: true) { result in
            guard case .success(let urls) = result else { return }
            for url in urls {
                let access = url.startAccessingSecurityScopedResource()
                defer { if access { url.stopAccessingSecurityScopedResource() } }
                if let data = try? Data(contentsOf: url) {
                    deck.addSubtitleAdd(fileName: url.lastPathComponent, data: data, toVideo: video)
                }
            }
        }
    }
}
