import DevDeckCore
import AppKit
import Observation
import SwiftUI

/// Theme des zuletzt aktiven Deck-Fensters – damit die Klassen-Referenz Beispiele so zeigt, wie sie im Deck aussehen.
@MainActor
@Observable
final class ZuletztAktivesDeck {
    static let shared = ZuletztAktivesDeck()
    var theme: Theme = ThemeBibliothek.hell
}

/// Klassen-Referenz (Hilfe ▸ Klassen-Referenz): alle Klassen zum Nachschlagen, nach Gruppen, mit Suche,
/// Beschreibung, HTML-Beispiel und Vorschau im Theme des aktuellen Decks. Quelle ist derselbe Katalog
/// wie für die Vorschläge im HTML-Feld.
struct KlassenReferenz: View {
    static let fensterID = "klassen"
    /// Öffnet die Referenz von Stellen ohne SwiftUI-Umgebung (z. B. die Vorschlagsliste).
    @MainActor static var oeffnen: (() -> Void)?

    @State private var suche = ""
    @State private var gruppe = ""
    @State private var aktiv = ZuletztAktivesDeck.shared

    private var katalog: [KlassenEintrag] { Klassen.katalog }

    /// Gruppen in Katalog-Reihenfolge, je mit dem Symbol ihrer Token-Gruppe.
    private var gruppen: [(name: String, symbol: String)] {
        var gesehen = Set<String>()
        return katalog.compactMap { e in
            gesehen.insert(e.gruppe).inserted ? (e.gruppe, ThemeEditor.symbol(e.tokenGruppe)) : nil
        }
    }

    private var gefiltert: [KlassenEintrag] {
        let begriff = suche.trimmingCharacters(in: .whitespaces).lowercased()
        return katalog.filter { e in
            (gruppe.isEmpty || e.gruppe == gruppe)
                && (begriff.isEmpty || e.name.lowercased().contains(begriff) || e.beschreibung.lowercased().contains(begriff))
        }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $gruppe) {
                Label("Alle Klassen", systemImage: "list.bullet").tag("")
                ForEach(gruppen, id: \.name) { g in
                    Label(g.name, systemImage: g.symbol).tag(g.name)
                }
            }
            .navigationSplitViewColumnWidth(min: 180, ideal: 200, max: 260)
        } detail: {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 14) {
                    if gefiltert.isEmpty {
                        ContentUnavailableView.search(text: suche)
                    }
                    ForEach(gefiltert, id: \.name) { eintrag in
                        KlassenKarte(eintrag: eintrag, theme: aktiv.theme)
                    }
                }
                .padding(20)
            }
            .navigationTitle(gruppe.isEmpty ? String(localized: "Klassen-Referenz") : gruppe)
            .searchable(text: $suche, prompt: Text("Klasse oder Beschreibung suchen"))
        }
    }
}

/// Eine Klasse: Name, Gruppe, Beschreibung, Beispiel zum Kopieren und Vorschau im Theme.
private struct KlassenKarte: View {
    let eintrag: KlassenEintrag
    let theme: Theme
    @State private var kopiert = false

    var body: some View {
        // Text und Vorschau stehen senkrecht mittig zueinander.
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Image(systemName: ThemeEditor.symbol(eintrag.tokenGruppe))
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    Text(eintrag.name)
                        .font(.title3.monospaced().weight(.semibold))
                        .textSelection(.enabled)
                    Text(eintrag.gruppe)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                Text(eintrag.beschreibung)
                    .fixedSize(horizontal: false, vertical: true)
                Text(eintrag.beispiel)
                    .font(.callout.monospaced())
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(.quaternary.opacity(0.6), in: .rect(cornerRadius: 6))
                    .accessibilityLabel("Beispiel: \(eintrag.beispiel)")
                Button(kopiert ? "Kopiert" : "Beispiel kopieren", systemImage: kopiert ? "checkmark" : "doc.on.doc") {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(eintrag.beispiel, forType: .string)
                    kopiert = true
                    AccessibilityNotification.Announcement(String(localized: "Beispiel kopiert")).post()
                }
                .buttonStyle(.borderless)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let schema = Klassen.schema(fuer: eintrag.name) {
                // Ein Schema statt einer Folie im Theme. Es folgt dem hellen oder dunklen Erscheinungsbild der App.
                KlassenSchemaVorschau(schema: schema)
                    .frame(width: 220)
                    .folienRahmen()
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("Schema von \(eintrag.name)")
            } else {
                ThemeVorschau(theme: theme, slide: Klassen.beispielfolie(eintrag), medien: [:], rand: 0, klein: true)
                    .frame(width: 220)
                    .folienRahmen()
                    .accessibilityLabel("Vorschau von \(eintrag.name) im Theme \(theme.anzeigename)")
            }
        }
        .padding(14)
        .background(.background, in: .rect(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.separator))
        .accessibilityElement(children: .contain)
    }
}

/// Abstrakte Vorschau einer Klasse (ADR 0051): graue Flächen für Titel und Text, was die Klasse bewirkt in der Akzentfarbe
/// bzw. als Kasten, Hinweis oder Diagrammteil. Die Farben sind die des Systems und wechseln mit dem hellen und dunklen
/// Erscheinungsbild der App.
struct KlassenSchemaVorschau: View {
    let schema: KlassenSchema

    private func farbe(_ ton: KlassenSchema.Ton) -> Color {
        switch ton {
        case .info: .blue
        case .erfolg: .green
        case .warnung: .orange
        case .fehler: .red
        }
    }

    var body: some View {
        Canvas { kontext, groesse in
            let linienFarbe = Color.primary.opacity(0.55)
            for f in schema.flaechen {
                let rechteck = CGRect(x: f.x * groesse.width, y: f.y * groesse.height,
                                      width: f.breite * groesse.width, height: f.hoehe * groesse.height)
                switch f.form {
                case .linie, .pfeil:
                    let von = CGPoint(x: f.x * groesse.width, y: f.y * groesse.height)
                    let bis = CGPoint(x: (f.x + f.breite) * groesse.width, y: (f.y + f.hoehe) * groesse.height)
                    var weg = Path()
                    weg.move(to: von)
                    weg.addLine(to: bis)
                    if f.form == .pfeil {
                        // Pfeilspitze: zwei kurze Striche, rückwärts am Ende.
                        let winkel = atan2(bis.y - von.y, bis.x - von.x), laenge: CGFloat = 4.5
                        for abweichung in [CGFloat.pi / 7, -CGFloat.pi / 7] {
                            weg.move(to: bis)
                            weg.addLine(to: CGPoint(x: bis.x - laenge * cos(winkel + abweichung), y: bis.y - laenge * sin(winkel + abweichung)))
                        }
                    }
                    kontext.stroke(weg, with: .color(linienFarbe), style: StrokeStyle(lineWidth: 1.4, lineCap: .round, lineJoin: .round))
                case .ring(let von, let bis):
                    let d = min(rechteck.width, rechteck.height), dicke = d * 0.30, r = d / 2 - dicke / 2
                    var bogen = Path()
                    bogen.addArc(center: CGPoint(x: rechteck.midX, y: rechteck.midY), radius: r,
                                 startAngle: .degrees(von * 360 - 90), endAngle: .degrees(bis * 360 - 90), clockwise: false)
                    kontext.stroke(bogen, with: .color(fuellung(f.art)), style: StrokeStyle(lineWidth: dicke, lineCap: .butt))
                case .rechteck, .kreis:
                    let form: Path
                    if f.form == .kreis {
                        let d = min(rechteck.width, rechteck.height)
                        form = Path(ellipseIn: CGRect(x: rechteck.midX - d / 2, y: rechteck.midY - d / 2, width: d, height: d))
                    } else {
                        form = Path(roundedRect: rechteck, cornerRadius: min(rechteck.height, 8) / 2.5)
                    }
                    zeichne(f.art, form: form, rechteck: rechteck, kontext: &kontext)
                }
            }
        }
        .aspectRatio(CGFloat(FolienGeruest.breite) / CGFloat(FolienGeruest.hoehe), contentMode: .fit)
        .background(Color(nsColor: .textBackgroundColor))
    }

    private func fuellung(_ art: KlassenSchema.Art) -> Color {
        switch art {
        case .inhalt: Color.primary.opacity(0.22)
        case .gedaempft: Color.primary.opacity(0.10)
        case .betont: .accentColor
        case .hinweis(let ton): farbe(ton).opacity(0.18)
        case .streifen(let ton): farbe(ton)
        default: .clear
        }
    }

    private func zeichne(_ art: KlassenSchema.Art, form: Path, rechteck: CGRect, kontext: inout GraphicsContext) {
        switch art {
        case .kasten:
            kontext.fill(form, with: .color(Color(nsColor: .textBackgroundColor)))
            kontext.stroke(form, with: .color(Color.primary.opacity(0.6)), lineWidth: 1.4)
        case .ziel:
            kontext.stroke(form, with: .color(Color.accentColor.opacity(0.9)), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3]))
        case .unsichtbar:
            kontext.stroke(form, with: .color(Color.primary.opacity(0.45)), style: StrokeStyle(lineWidth: 1.2, dash: [3, 3]))
            let symbol = kontext.resolve(Image(systemName: "eye.slash"))
            let seite = min(rechteck.height * 0.7, 14)
            kontext.draw(symbol, in: CGRect(x: rechteck.midX - seite / 2, y: rechteck.midY - seite / 2, width: seite, height: seite))
        default:
            kontext.fill(form, with: .color(fuellung(art)))
        }
    }
}

/// Hilfe ▸ Klassen nachschlagen (⌥⌘R).
struct KlassenReferenzBefehl: View {
    @Environment(\.openWindow) private var oeffneFenster

    var body: some View {
        Button("Klassen nachschlagen") { oeffneFenster(id: KlassenReferenz.fensterID) }
            .keyboardShortcut("r", modifiers: [.command, .option])
    }
}
