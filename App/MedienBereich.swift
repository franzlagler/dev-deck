import DevDeckCore
import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WebKit

/// Ausklappbarer Bereich rechts: Medien des Decks hinzufügen, umbenennen, löschen,
/// bei Bildern die Textalternative festlegen und als fertiges `<img>` kopieren.
/// Videos und Untertitel-Dateien sind ebenfalls Medien; eingefügt werden Videos über das Element „Video“.
struct MedienBereich: View {
    @Binding var deck: Deck
    /// Einfügen ▸ Medium hinzufügen: öffnet beim Erscheinen bzw. sofort die Dateiauswahl.
    @Binding var importAnfordern: Bool

    @State private var auswahl: String?
    @State private var importiert = false
    @State private var meldung: String?
    @State private var umbenennen: String?
    @State private var neuerName = ""
    @State private var loeschenBestaetigen: String?

    /// Standbild und Untertitel eines Videos stehen nicht in der Liste, sondern in den Details des Videos.
    private var namen: [String] { deck.hauptmedien }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Medien").font(.headline)
                Spacer()
                Button("Medium hinzufügen", systemImage: "plus") { importiert = true }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.borderless)
                    .help("Bilder, Videos und Untertitel ins Deck übernehmen")
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)

            if namen.isEmpty {
                ContentUnavailableView {
                    Label("Keine Medien", systemImage: "photo.on.rectangle")
                } description: {
                    Text("Bilder, Videos oder Untertitel hierher ziehen oder mit + hinzufügen.")
                }
                .frame(maxHeight: .infinity)
            } else {
                List(selection: $auswahl) {
                    ForEach(namen, id: \.self) { name in
                        let art = Deck.art(vonMedium: name)
                        MedienZeile(name: name, art: art,
                                    vorschau: art == .video ? deck.zubehoer(vonVideo: name).standbild.flatMap { deck.medien[$0] } : deck.medien[name],
                                    verwendungen: deck.verwendungen(vonMedium: name).count,
                                    ohneTextalternative: art == .bild && deck.textalternative(vonMedium: name) == Textalternative())
                            .tag(name)
                            .contextMenu { aktionen(fuer: name) }
                            // Ziehen: ins HTML-Feld fügt das Bild ein, auf die Vorschau einer Titelfolie
                            // oder Section setzt es den Hintergrund. Videos fügt das Element „Video“ ein.
                            .draggable(art == .bild ? deck.bildHTML(fuerMedium: name) : "")
                    }
                }
                .listStyle(.inset)
                .onDeleteCommand { if let auswahl { loesche(auswahl) } }
                // Die Liste nimmt den übrigen Platz ein und scrollt; das Fenster wächst nicht mit.
                .frame(minHeight: 60, maxHeight: .infinity)

                if let auswahl, deck.medien[auswahl] != nil {
                    Divider()
                    // Eigener Scrollbereich ohne Mindesthöhe: Das Fenster wird nie größer gezogen.
                    ScrollView {
                        MedienDetails(deck: $deck, name: auswahl,
                                      kopiere: { kopiereBild(auswahl) },
                                      benenneUm: { beginneUmbenennen(auswahl) },
                                      ersetze: { ersetze(auswahl) })
                    }
                    .frame(minHeight: 0, maxHeight: 360)
                    .layoutPriority(1)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .dropDestination(for: URL.self) { urls, _ in importiere(urls) }
        .onAppear { if importAnfordern { importAnfordern = false; importiert = true } }
        .onChange(of: importAnfordern) { _, neu in if neu { importAnfordern = false; importiert = true } }
        .fileImporter(isPresented: $importiert,
                      allowedContentTypes: [.png, .jpeg, .gif, .webP, .svg, .mpeg4Movie, .quickTimeMovie, .movie]
                          + [UTType(filenameExtension: "vtt")].compactMap { $0 },
                      allowsMultipleSelection: true) { ergebnis in
            if case .success(let urls) = ergebnis { _ = importiere(urls) }
        }
        .alert("Medium umbenennen", isPresented: Binding(get: { umbenennen != nil }, set: { if !$0 { umbenennen = nil } })) {
            TextField("Name", text: $neuerName)
            Button("Umbenennen") { benenneUm() }
            Button("Abbrechen", role: .cancel) {}
        } message: {
            Text("Die Endung bleibt. Folien, die das Medium unter dem alten Namen verwenden, zeigen danach einen Verweisfehler.")
        }
        .confirmationDialog("Medium löschen?", isPresented: Binding(get: { loeschenBestaetigen != nil }, set: { if !$0 { loeschenBestaetigen = nil } })) {
            Button("Löschen", role: .destructive) { if let name = loeschenBestaetigen { entferne(name) } }
        } message: {
            let anzahl = loeschenBestaetigen.map { deck.verwendungen(vonMedium: $0).count } ?? 0
            Text(anzahl == 1 ? "Eine Folie verwendet das Medium noch und zeigt danach einen Verweisfehler."
                             : "\(anzahl) Folien verwenden das Medium noch und zeigen danach einen Verweisfehler.")
        }
        .alert("Medien", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } })) {
            Button("OK") {}
        } message: {
            Text(meldung ?? "")
        }
    }

    @ViewBuilder
    private func aktionen(fuer name: String) -> some View {
        if Deck.art(vonMedium: name) == .bild {
            Button("Bild-HTML kopieren") { kopiereBild(name) }
        }
        Button("Umbenennen …") { beginneUmbenennen(name) }
        if Deck.art(vonMedium: name) == .bild {
            Button("Ersetzen …") { ersetze(name) }
        }
        Divider()
        Button("Löschen …", role: .destructive) { loesche(name) }
    }

    // MARK: Aktionen

    private func kopiereBild(_ name: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(deck.bildHTML(fuerMedium: name), forType: .string)
        AccessibilityNotification.Announcement(String(localized: "Bild-HTML kopiert")).post()
    }

    /// Tauscht das Bild gegen eine andere Datei aus; Name, Textalternative und Verweise (auch Hintergründe) bleiben.
    private func ersetze(_ name: String) {
        let endung = (name as NSString).pathExtension
        let panel = NSOpenPanel()
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.allowedContentTypes = (endung.lowercased() == "jpg" ? ["jpg", "jpeg"] : [endung]).compactMap { UTType(filenameExtension: $0) }
        panel.message = String(localized: "Neue Datei für „\(name)“ wählen. Name, Textalternative und Verweise bleiben.")
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard let daten = try? Data(contentsOf: url) else {
            meldung = String(localized: "Die Datei „\(url.lastPathComponent)“ konnte nicht gelesen werden.")
            return
        }
        do {
            var neu = deck
            try neu.ersetzeMedium(name, durch: daten, dateiname: url.lastPathComponent)
            deck = neu
            AccessibilityNotification.Announcement(String(localized: "Medium ersetzt")).post()
        } catch {
            meldung = error.localizedDescription
        }
    }

    private func beginneUmbenennen(_ name: String) {
        neuerName = (name as NSString).deletingPathExtension
        umbenennen = name
    }

    private func benenneUm() {
        guard let alt = umbenennen else { return }
        do {
            let neu = try deck.benenneMediumUm(alt, in: neuerName)
            if auswahl == alt { auswahl = neu }
        } catch {
            meldung = error.localizedDescription
        }
        umbenennen = nil
    }

    /// Unbenutzte Medien werden sofort gelöscht, verwendete erst nach Rückfrage.
    private func loesche(_ name: String) {
        if deck.verwendungen(vonMedium: name).isEmpty { entferne(name) } else { loeschenBestaetigen = name }
    }

    private func entferne(_ name: String) {
        deck.loescheMedium(name)
        if auswahl == name { auswahl = nil }
        loeschenBestaetigen = nil
    }

    /// Übernimmt Bilddateien als Medien ins Deck – in einem Undo-Schritt. Eingefügt werden sie über „Bild-HTML kopieren“.
    private func importiere(_ urls: [URL]) -> Bool {
        var abgelehnt: [String] = []
        var neu = deck
        var letztes: String?
        var videos: [(name: String, daten: Data)] = []
        var ohneVideo: [String] = []
        for url in urls {
            let zugriff = url.startAccessingSecurityScopedResource()
            defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
            guard Deck.istUnterstuetztesMedium(url.lastPathComponent), let daten = try? Data(contentsOf: url) else {
                abgelehnt.append(url.lastPathComponent)
                continue
            }
            // Untertitel gehören zu einem Video: zu dem mit gleichem Namen, sonst über die Details des Videos.
            if Deck.art(vonMedium: url.lastPathComponent) == .untertitel {
                if let video = neu.videoFuerUntertitel(url.lastPathComponent) {
                    neu.fuegeUntertitelHinzu(dateiname: url.lastPathComponent, daten: daten, zuVideo: video)
                    letztes = video
                } else {
                    ohneVideo.append(url.lastPathComponent)
                }
                continue
            }
            let name = neu.fuegeMediumHinzu(dateiname: url.lastPathComponent, daten: daten)
            if Deck.art(vonMedium: name) == .video { videos.append((name, daten)) }
            letztes = name
        }
        if neu != deck { deck = neu }
        erzeugeStandbilder(videos)
        if let letztes { auswahl = letztes }
        if !abgelehnt.isEmpty {
            let endungen = Deck.medienEndungen.sorted().joined(separator: ", ")
            meldung = String(localized: "Nur Bilder, Videos und Untertitel (\(endungen)) können Medien sein: \(abgelehnt.joined(separator: ", "))")
        }
        if !ohneVideo.isEmpty {
            meldung = String(localized: "Untertitel gehören zu einem Video. Wähle das Video aus und füge sie dort mit „Untertitel hinzufügen …“ hinzu: \(ohneVideo.joined(separator: ", "))")
        }
        return abgelehnt.count + ohneVideo.count < urls.count
    }

    /// Standbild jedes neuen Videos als eigenes Medium (ADR 0014); es steht später im `poster`-Attribut.
    private func erzeugeStandbilder(_ videos: [(name: String, daten: Data)]) {
        for (name, daten) in videos {
            Task {
                guard let bild = await Standbild.erzeuge(aus: daten, endung: (name as NSString).pathExtension) else { return }
                if deck.medien[name] != nil, deck.zubehoer(vonVideo: name).standbild == nil {
                    deck.fuegeStandbildHinzu(bild, zuVideo: name)
                }
            }
        }
    }
}

/// Eine Zeile der Medienliste: kleines Vorschaubild, Name und Hinweise.
private struct MedienZeile: View {
    let name: String
    let art: Deck.MedienArt
    let vorschau: Data?
    let verwendungen: Int
    let ohneTextalternative: Bool

    private var symbol: String {
        switch art {
        case .bild: "photo"
        case .video: "play.rectangle"
        case .untertitel: "captions.bubble"
        }
    }

    private var hinweis: String {
        [verwendungen == 0 ? String(localized: "unbenutzt") : nil,
         ohneTextalternative ? String(localized: "ohne Textalternative") : nil].compactMap { $0 }.joined(separator: " · ")
    }

    private var beschreibung: String {
        var teile = [String(localized: "Medium \(name)")]
        teile.append(verwendungen == 0 ? String(localized: "unbenutzt")
                     : verwendungen == 1 ? String(localized: "in einer Folie") : String(localized: "in \(verwendungen) Folien"))
        if ohneTextalternative { teile.append(String(localized: "ohne Textalternative")) }
        return teile.joined(separator: ", ")
    }

    var body: some View {
        HStack(spacing: 8) {
            Group {
                if let vorschau, let bild = NSImage(data: vorschau) {
                    Image(nsImage: bild).resizable().scaledToFit()
                        .overlay { if art == .video { Image(systemName: "play.fill").foregroundStyle(.white).shadow(radius: 2).accessibilityHidden(true) } }
                } else {
                    Image(systemName: symbol).foregroundStyle(.secondary)
                }
            }
            .frame(width: 44, height: 30)
            .background(.background.secondary, in: .rect(cornerRadius: 3))

            VStack(alignment: .leading, spacing: 2) {
                Text(name).lineLimit(1).truncationMode(.middle)
                if !hinweis.isEmpty {
                    Text(hinweis).font(.caption).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(beschreibung)
    }
}

/// Details zum ausgewählten Medium: Vorschau und Textalternative.
private struct MedienDetails: View {
    @Binding var deck: Deck
    let name: String
    let kopiere: () -> Void
    let benenneUm: () -> Void
    let ersetze: () -> Void

    private var alternative: Binding<Textalternative> {
        Binding(get: { deck.textalternative(vonMedium: name) },
                set: { deck.setzeTextalternative($0, fuerMedium: name) })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            MedienVorschau(name: name, medien: deck.medien)
                .frame(height: 110)
                .frame(maxWidth: .infinity)
                .clipShape(.rect(cornerRadius: 6))
                .accessibilityHidden(true)

            Text(name).font(.headline).lineLimit(1).truncationMode(.middle).textSelection(.enabled)

            if Deck.art(vonMedium: name) == .video {
                VideoZubehoerAngaben(deck: $deck, video: name)
                HStack { Button("Umbenennen …", action: benenneUm) }
                Text("Einfügen über Einfügen ▸ Video.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                bildAngaben
            }
        }
        .padding(12)
    }

    @ViewBuilder
    private var bildAngaben: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text("Textalternative").font(.subheadline.weight(.semibold))
                TextField("Was zeigt das Bild?", text: alternative.text, axis: .vertical)
                    .lineLimit(2...5)
                    .disabled(alternative.wrappedValue.dekorativ)
                    .accessibilityLabel("Textalternative für \(name)")
                Toggle("Rein dekorativ", isOn: alternative.dekorativ)
                    .help("Das Bild trägt keine Information: alt=\"\"")
                Text("Vorgabe für das alt beim Einfügen. Bereits eingefügte Bilder ändern sich nicht.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Button("Bild-HTML kopieren", systemImage: "doc.on.doc", action: kopiere)
                    .help("Kopiert <img src=… alt=…> zum Einfügen ins HTML einer Slide")
                Button("Umbenennen …", action: benenneUm)
                Button("Ersetzen …", action: ersetze)
                    .help("Tauscht das Bild gegen eine andere Datei aus; Name, Textalternative und Verweise bleiben.")
            }
    }
}

/// Zeigt ein Medium über dasselbe URL-Schema wie die Slide-Vorschau an (funktioniert auch für SVG).
private struct MedienVorschau: NSViewRepresentable {
    let name: String
    let medien: [String: Data]

    @MainActor final class Koordinator {
        let schema = MedienSchema()
        var geladen: String?
    }

    func makeCoordinator() -> Koordinator { Koordinator() }

    func makeNSView(context: Context) -> WKWebView {
        let konfiguration = WKWebViewConfiguration()
        konfiguration.defaultWebpagePreferences.allowsContentJavaScript = false
        konfiguration.setURLSchemeHandler(context.coordinator.schema, forURLScheme: MedienSchema.name)
        return WKWebView(frame: .zero, configuration: konfiguration)
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.schema.medien = medien
        let schluessel = name + "\u{0}" + (medien[name]?.kennwert ?? "")
        guard context.coordinator.geladen != schluessel else { return }
        context.coordinator.geladen = schluessel
        let verweis = Deck.verweis(aufMedium: name)
        let inhalt = switch Deck.art(vonMedium: name) {
        case .bild: #"<img src="\#(verweis)" alt="">"#
        // Native Bedienelemente funktionieren ohne JavaScript; Ton ist in der Vorschau aus.
        case .video: #"<video src="\#(verweis)" controls muted></video>"#
        case .untertitel:
            "<pre>" + String(String(decoding: medien[name] ?? Data(), as: UTF8.self).prefix(600))
                .replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;") + "</pre>"
        }
        let html = """
        <!doctype html><html><head><meta charset="utf-8"><style>
        html, body { margin: 0; height: 100%; background: #f2f2f2; }
        body { display: flex; align-items: center; justify-content: center; }
        img, video { max-width: 100%; max-height: 100%; object-fit: contain; }
        pre { font: 11px ui-monospace, monospace; margin: 8px; white-space: pre-wrap; align-self: flex-start; }
        </style></head><body>\(inhalt)</body></html>
        """
        webView.loadHTMLString(html, baseURL: MedienSchema.basis)
    }
}

/// Standbild und Untertitel eines Videos – nur hier zu sehen, nicht in der Medienliste (ADR 0014).
private struct VideoZubehoerAngaben: View {
    @Binding var deck: Deck
    let video: String
    @State private var importieren = false
    @State private var bildWaehlen = false
    @State private var erzeugt = false

    private var zubehoer: VideoZubehoer { deck.zubehoer(vonVideo: video) }

    private func erstesBild() {
        guard let daten = deck.medien[video] else { return }
        erzeugt = true
        Task {
            defer { erzeugt = false }
            guard let bild = await Standbild.erzeuge(aus: daten, endung: (video as NSString).pathExtension) else { return }
            deck.fuegeStandbildHinzu(bild, zuVideo: video)
            AccessibilityNotification.Announcement(String(localized: "Standbild ersetzt")).post()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Standbild").font(.subheadline.weight(.semibold))
            if let standbild = zubehoer.standbild, let daten = deck.medien[standbild], let bild = NSImage(data: daten) {
                Image(nsImage: bild).resizable().scaledToFit().frame(maxHeight: 60)
                    .clipShape(.rect(cornerRadius: 4))
                    .accessibilityHidden(true)
                Text("Steht im PDF und solange das Video nicht läuft.")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            } else {
                Text("Wird erzeugt …").font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Button("Bild wählen …") { bildWaehlen = true }
                    .help("Ein eigenes Bild als Standbild verwenden")
                Button("Erstes Bild verwenden") { erstesBild() }
                    .disabled(erzeugt)
                    .help("Das Standbild wieder aus dem ersten Bild des Videos erzeugen")
            }
            .controlSize(.small)
            .background {
                // Eigener Dateidialog an eigener Ansicht – zwei fileImporter an derselben Ansicht stören sich.
                Color.clear.fileImporter(isPresented: $bildWaehlen, allowedContentTypes: [.png, .jpeg, .gif, .webP, .heic, .tiff]) { ergebnis in
                    guard case .success(let url) = ergebnis else { return }
                    let zugriff = url.startAccessingSecurityScopedResource()
                    defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
                    if let daten = try? Data(contentsOf: url), let jpeg = Standbild.jpeg(aus: daten) {
                        deck.fuegeStandbildHinzu(jpeg, zuVideo: video)
                        AccessibilityNotification.Announcement(String(localized: "Standbild ersetzt")).post()
                    }
                }
            }
        }
        VStack(alignment: .leading, spacing: 6) {
            Text("Untertitel").font(.subheadline.weight(.semibold))
            if zubehoer.untertitel.isEmpty {
                Text("Keine – ein Video mit Ton braucht Untertitel als WebVTT-Datei (.vtt).")
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ForEach(zubehoer.untertitel, id: \.self) { datei in
                HStack {
                    Label(datei, systemImage: "captions.bubble").lineLimit(1).truncationMode(.middle)
                    Spacer()
                    Button("Entfernen", systemImage: "minus.circle") { deck.entferneUntertitel(datei, vonVideo: video) }
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                        .help("Untertitel entfernen")
                        .accessibilityLabel("Untertitel \(datei) entfernen")
                }
            }
            Button("Untertitel hinzufügen …", systemImage: "plus") { importieren = true }
                .buttonStyle(.borderless)
        }
        .fileImporter(isPresented: $importieren, allowedContentTypes: [UTType(filenameExtension: "vtt") ?? .plainText],
                      allowsMultipleSelection: true) { ergebnis in
            guard case .success(let urls) = ergebnis else { return }
            for url in urls {
                let zugriff = url.startAccessingSecurityScopedResource()
                defer { if zugriff { url.stopAccessingSecurityScopedResource() } }
                if let daten = try? Data(contentsOf: url) {
                    deck.fuegeUntertitelHinzu(dateiname: url.lastPathComponent, daten: daten, zuVideo: video)
                }
            }
        }
    }
}
