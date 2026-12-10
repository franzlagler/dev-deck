import DevDeckCore
import SwiftUI

/// "Befunde" tab in the inspector (ADR 0031): violations on top, then "Hinweis", then reference and step errors of the slide,
/// last the Befunde that concern the whole deck. Level in color, symbol and word – never color alone.
struct BefundePanel: View {
    let folienTitel: String
    let befunde: [Befund]
    let verweisfehler: [Verweisfehler]
    let schrittfehler: [Schrittfehler]
    /// Switches to the overall overview.
    let zeigeUebersicht: () -> Void
    /// Opens the "Hintergrund" tab, where legibility is set.
    let zeigeHintergrund: () -> Void
    @Environment(\.openWindow) private var oeffneFenster

    /// Opens the rules page, on request at a specific rule.
    private func zeigeRegel(_ kennung: String?) {
        RegelnZiel.shared.regel = kennung
        oeffneFenster(id: RegelnReferenz.fensterID)
    }

    private var hatVerstoss: Bool { befunde.contains { $0.stufe == .verstoss } }
    private var hatZuPruefen: Bool { befunde.contains { $0.stufe == .zuPruefen } }
    private var hatFehler: Bool { !verweisfehler.isEmpty || !schrittfehler.isEmpty }
    private var leer: Bool { befunde.isEmpty && verweisfehler.isEmpty && schrittfehler.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Button(action: zeigeUebersicht) {
                    Label("Gesamtübersicht", systemImage: "chevron.left")
                }
                .buttonStyle(.link)
                if !folienTitel.isEmpty {
                    Text(folienTitel).font(.callout).foregroundStyle(.secondary)
                }
                if leer {
                    Label("Keine Befunde auf dieser Folie", systemImage: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                stufe(.verstoss, in: befunde)
                if hatVerstoss && hatZuPruefen { Divider() }
                stufe(.zuPruefen, in: befunde)
                if (hatVerstoss || hatZuPruefen) && hatFehler { Divider() }
                if hatFehler {
                    gruppe(titel: Text("Verweise und Schritte"), symbol: "link.badge.plus", farbe: .secondary,
                           anzahl: verweisfehler.count + schrittfehler.count) {
                        ForEach(Array(verweisfehler.enumerated()), id: \.offset) { _, fehler in
                            zeile(symbol: "photo.badge.exclamationmark", farbe: .red,
                                  text: Text("Verweisfehler: \(fehler.meldung)"), regel: nil)
                        }
                        ForEach(Array(schrittfehler.enumerated()), id: \.offset) { _, fehler in
                            zeile(symbol: "list.number", farbe: .orange,
                                  text: Text("Code-Schritte: \(fehler.meldung)"), regel: nil)
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Alle Regeln …", systemImage: "book") { zeigeRegel(nil) }
                .buttonStyle(.link)
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(.bar)
        }
        .accessibilityLabel("Befunde")
    }

    @ViewBuilder
    private func stufe(_ stufe: Befund.Stufe, in liste: [Befund]) -> some View {
        let gefiltert = liste.filter { $0.stufe == stufe }
        if !gefiltert.isEmpty {
            let farbe: Color = stufe == .verstoss ? .red : .orange
            gruppe(titel: Text(stufe.name), symbol: stufe.symbol, farbe: farbe, anzahl: gefiltert.count,
                   zaehlerGrund: farbe, zaehlerSchrift: stufe == .verstoss ? .white : .black) {
                ForEach(Array(gefiltert.enumerated()), id: \.offset) { _, befund in
                    zeile(symbol: befund.regel.info.symbol, farbe: farbe, text: Text(verbatim: befund.meldung),
                          regel: befund.regel, stufe: stufe)
                    if befund.regel == .textAufBild {
                        Button("Lesbarkeit öffnen", systemImage: "arrow.right", action: zeigeHintergrund)
                            .controlSize(.small)
                            .padding(.leading, 24)
                    }
                }
            }
        }
    }

    private func gruppe(titel: Text, symbol: String, farbe: Color, anzahl: Int, zaehlerGrund: Color? = nil,
                        zaehlerSchrift: Color = .primary, @ViewBuilder inhalt: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: symbol).foregroundStyle(farbe).font(.headline).accessibilityHidden(true)
                titel.font(.headline)
                Spacer(minLength: 8)
                // Counter as in the slide bar: red with a white number, orange with a black number.
                Text("\(anzahl)")
                    .font(.callout.weight(.semibold)).monospacedDigit()
                    .foregroundStyle(zaehlerSchrift)
                    .padding(.horizontal, 8).padding(.vertical, 1)
                    .background(zaehlerGrund ?? Color.secondary.opacity(0.2), in: .capsule)
                    .accessibilityHidden(true)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("\(titel), \(anzahl)"))
            .accessibilityAddTraits(.isHeader)
            inhalt()
        }
    }

    private func zeile(symbol: String, farbe: Color, text: Text, regel: RegelID?,
                       stufe: Befund.Stufe? = nil) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: symbol).foregroundStyle(farbe).frame(width: 16).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                text.fixedSize(horizontal: false, vertical: true)
                if let regel, Regelkatalog.istGelistet(regel) {
                    Button(regel.info.titel) { zeigeRegel(regel.rawValue) }
                        .buttonStyle(.link).font(.caption)
                        .help("Regel in der Regelseite zeigen")
                        .accessibilityLabel("Regel: \(regel.info.titel)")
                }
            }
        }
        .accessibilityElement(children: .contain)
    }
}

/// Overall overview in the "Befunde" tab: counter, slides with Befunde and Befunde of the whole deck.
struct BefundeUebersicht: View {
    let uebersicht: Befundeuebersicht
    let aktuelleSlide: Slide.ID?
    let waehle: (Slide.ID) -> Void
    @Environment(\.openWindow) private var oeffneFenster

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Befunde im Deck").font(.title3.weight(.semibold)).accessibilityAddTraits(.isHeader)
                if uebersicht.istLeer {
                    Label("Keine Befunde im Deck", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                }
                HStack(spacing: 8) {
                    zaehler(uebersicht.verstoesse, Text("Verstöße"), .red, symbol: Befund.Stufe.verstoss.symbol)
                    zaehler(uebersicht.zuPruefen, Text("Hinweis"), .orange, symbol: Befund.Stufe.zuPruefen.symbol)
                    zaehler(uebersicht.folienMitBefunden, Text("von \(uebersicht.folienGesamt) Folien"), .secondary, symbol: nil)
                }
                if !uebersicht.folien.isEmpty {
                    Text("Folien mit Befunden").font(.headline).accessibilityAddTraits(.isHeader)
                    VStack(spacing: 6) {
                        ForEach(uebersicht.folien, id: \.slideID) { folie in zeile(folie) }
                    }
                }
                if !uebersicht.deck.isEmpty {
                    Divider()
                    Text("Im ganzen Deck").font(.headline).accessibilityAddTraits(.isHeader)
                    ForEach(Array(uebersicht.deck.enumerated()), id: \.offset) { _, befund in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Image(systemName: befund.regel.info.symbol)
                                .foregroundStyle(befund.stufe == .verstoss ? Color.red : .orange)
                                .frame(width: 16).accessibilityHidden(true)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(verbatim: befund.meldung).fixedSize(horizontal: false, vertical: true)
                                if Regelkatalog.istGelistet(befund.regel) {
                                    Button(befund.regel.info.titel) {
                                        RegelnZiel.shared.regel = befund.regel.rawValue
                                        oeffneFenster(id: RegelnReferenz.fensterID)
                                    }
                                    .buttonStyle(.link).font(.caption)
                                }
                            }
                        }
                    }
                }
            }
            .padding()
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .safeAreaInset(edge: .bottom) {
            Button("Alle Regeln …", systemImage: "book") {
                RegelnZiel.shared.regel = nil
                oeffneFenster(id: RegelnReferenz.fensterID)
            }
            .buttonStyle(.link).padding(8).frame(maxWidth: .infinity, alignment: .leading).background(.bar)
        }
        .accessibilityLabel("Befunde im Deck")
    }

    /// Counter in the color of the level: tinted surface, border and symbol – text stays in the primary color so that contrast holds.
    private func zaehler(_ anzahl: Int, _ text: Text, _ farbe: Color, symbol: String?) -> some View {
        let aktiv = anzahl > 0 && symbol != nil
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 4) {
                if let symbol {
                    Image(systemName: symbol).font(.callout).foregroundStyle(aktiv ? farbe : .secondary).accessibilityHidden(true)
                }
                Text("\(anzahl)").font(.title2.weight(.medium)).monospacedDigit()
            }
            text.font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 10).padding(.vertical, 6)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(aktiv ? farbe.opacity(0.15) : Color.secondary.opacity(0.12), in: .rect(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).stroke(aktiv ? farbe : .clear, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func zeile(_ folie: Befundeuebersicht.Folie) -> some View {
        Button { waehle(folie.slideID) } label: {
            HStack(spacing: 8) {
                Text("Folie \(folie.nummer)").monospacedDigit()
                Spacer(minLength: 4)
                if folie.verstoesse > 0 { kapsel(folie.verstoesse, .red, .white, "xmark.octagon.fill") }
                if folie.zuPruefen > 0 { kapsel(folie.zuPruefen, .orange, .black, "exclamationmark.triangle.fill") }
            }
            .padding(.horizontal, 8).padding(.vertical, 6)
            .frame(maxWidth: .infinity)
            .background(folie.slideID == aktuelleSlide ? Color.accentColor.opacity(0.15) : .clear, in: .rect(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(.separator))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text("Folie \(folie.nummer), \(folie.titel ?? String(localized: "Ohne Titel")), \(folie.verstoesse) Verstöße, \(folie.zuPruefen) Hinweise"))
    }

    private func kapsel(_ anzahl: Int, _ grund: Color, _ schrift: Color, _ symbol: String) -> some View {
        HStack(spacing: 3) {
            Image(systemName: symbol).font(.caption2).accessibilityHidden(true)
            Text("\(anzahl)").font(.caption.weight(.semibold)).monospacedDigit()
        }
        .foregroundStyle(schrift).padding(.horizontal, 7).padding(.vertical, 1)
        .background(grund, in: .capsule)
    }
}
