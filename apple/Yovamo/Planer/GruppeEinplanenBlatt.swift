import SwiftUI
import YovamoKern

/// Ganze Gruppe auf einen Tag legen (Web `gtOpen`/`gtRender`/`gtSave`, 17c-gruppen.js): Bereich von unten mit Titel
/// „„Name“ einplanen“, × rechts, Tage als Kreise, Hinweis, Häkchen-Liste der Gruppenorte, Hauptaktion unten „n Orte auf Tag“.
struct GruppeEinplanenBlatt: View {
    let reise: Reise
    let gruppe: OrtsGruppe
    let fertig: (ReiseAenderung, String) -> Void
    @State private var tag: String
    @State private var gewaehlt: Set<String>
    @Environment(\.dismiss) private var schliessen

    init(reise: Reise, gruppe: OrtsGruppe, tag: String, fertig: @escaping (ReiseAenderung, String) -> Void) {
        self.reise = reise
        self.gruppe = gruppe
        self.fertig = fertig
        _tag = State(initialValue: tag)
        _gewaehlt = State(initialValue: reise.gruppeVorauswahl(gruppe.id, tag: tag))
    }

    private var istOrt: Bool { reise.gruppeIstOrt(gruppe.id) }
    private var orte: [Ort] { reise.gruppenOrte(gruppe.id) }
    private var aktuellerTag: Tag? { reise.tage.first { $0.schluessel == tag } }
    private var tagText: String { aktuellerTag.map { "Tag \($0.nummer)" } ?? Datum.kurz(tag) }
    private var anzahl: Int { orte.filter { gewaehlt.contains($0.id) && reise.gruppeStand($0, tag: tag) != .hier }.count }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    tage
                    Text(istOrt
                         ? "Angehakte Orte kommen in kurzer Laufreihenfolge auf \(tagText), im Tagesplan unter der Überschrift „\(gruppe.name)“."
                         : "Themengruppe: angehakt sind die Orte nah an \(tagText). Sie kommen einzeln in den Tagesplan.")
                        .font(.system(size: 13.5))
                        .foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 4)
                    Insel {
                        ForEach(Array(orte.enumerated()), id: \.element.id) { i, o in
                            if i > 0 { InselLinie() }
                            zeile(o)
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .scrollGrundAus()
            .background(Farbe.grund)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: "„\(gruppe.name)“ einplanen", untertitel: istOrt ? "Ortsgruppe" : "Themengruppe") {
                    Color.clear.frame(width: 44, height: 44)
                }
                .padding(.top, 14)
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: anzahl == 0 ? "Orte antippen" : "\(anzahl) \(anzahl == 1 ? "Ort" : "Orte") auf \(tagText)") {
                    let ids = orte.map(\.id).filter { gewaehlt.contains($0) }
                    let neu = ids.map { _ in ReiseBearbeiten.neueId("v") }
                    fertig(.gruppeAufTag(gruppe: gruppe.id, tag: tag, orte: ids, neueIds: neu), tag)
                    schliessen()
                }
                .disabled(anzahl == 0)
            }
        }
        .bereich()
        .sensoryFeedback(.selection, trigger: gewaehlt)
    }

    private var tage: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(reise.tage) { t in
                    Button {
                        tag = t.schluessel
                        gewaehlt = reise.gruppeVorauswahl(gruppe.id, tag: t.schluessel)
                    } label: {
                        VStack(spacing: 4) {
                            TagKreis(nummer: t.nummer, groesse: 34)
                                .overlay(Circle().strokeBorder(Farbe.text, lineWidth: t.schluessel == tag ? 2 : 0).padding(-3))
                            Text(Datum.kurz(t.schluessel))
                                .font(.system(size: 11.5, weight: t.schluessel == tag ? .semibold : .regular))
                                .foregroundStyle(t.schluessel == tag ? Farbe.text : Farbe.leise)
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(t.schluessel == tag ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4)
        }
        .scrollGrundAus()
        .scrollIndicators(.hidden)
    }

    private func zeile(_ o: Ort) -> some View {
        let stand = reise.gruppeStand(o, tag: tag)
        let an = stand == .hier || gewaehlt.contains(o.id)
        return Button {
            guard stand != .hier else { return }
            if gewaehlt.contains(o.id) { gewaehlt.remove(o.id) } else { gewaehlt.insert(o.id) }
        } label: {
            HStack(spacing: 0) {
                InselZeile(titel: o.name.isEmpty ? "Ohne Namen" : o.name, unter: unterzeile(o, stand), pfeil: false) {
                    SymbolKreis(symbol: Kategorie.symbol(o))
                }
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21))
                    .foregroundStyle(an ? (stand == .hier ? Farbe.leise : Farbe.akzent) : Farbe.leise)
                    .padding(.trailing, 14)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(stand == .hier)
        .accessibilityAddTraits(an ? .isSelected : [])
    }

    /// Wie Web `gtRender`: „schon an diesem Tag“, „bereits besucht · Tag“, „eingeplant Tag · wird verschoben“ …
    private func unterzeile(_ o: Ort, _ s: GruppeStand) -> String {
        let an = gewaehlt.contains(o.id)
        switch s {
        case .hier: return "schon an diesem Tag"
        case .besucht(let k): return "bereits besucht" + (k.map { " · \(Datum.kurz($0))" } ?? "") + (an ? " · nochmal hin" : "")
        case .anderer(let k): return "eingeplant \(Datum.kurz(k))" + (an ? " · wird verschoben" : "")
        case .frei: return !istOrt && !reise.gruppeNahAmTag(o, tag: tag) ? "weiter weg" : "noch nicht eingeplant"
        }
    }
}
