import SwiftUI
import YovamoKern

/// „„Name“ einplanen“ als Bereich von unten (Vorbild Web `planAsk`, 18-aktionen.js): Frage „Zu welchem Tag – und wohin
/// im Tagesplan?“, Tage als Kapseln (Tage im Ziel des Orts hervorgehoben, „Heute“), dann **Ans Ende** („als Stopp n“),
/// **Dazwischen einschieben …** (ausgegraut, wenn am Tag nichts offen ist) und „Als Alternative für einen Platzhalter“
/// mit den Platzhaltern des gewählten Tages. × rechts.
struct EinplanenBlatt: View {
    let reise: Reise
    let ort: Ort
    /// Kartentag bzw. Tag der Liste (Web `cur`); nil = heute bzw. erster Tag
    var start: String?
    let ende: (String) -> Void
    /// Tag und Stelle in der Tagesreihenfolge (0 = am Anfang)
    let dazwischen: (String, Int) -> Void
    /// Platzhalter-ID
    let alternative: (String) -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var tag = ""

    /// Ziel, bei dem der Ort liegt (unter 40 km), für die Hervorhebung der passenden Tage (Web `zielOfP`, nur bei mehreren Zielen)
    private var ziel: PlanZiel? {
        guard reise.planZiele.count > 1, let la = ort.breite, let lo = ort.laenge else { return nil }
        let p = Lage(breite: la, laenge: lo)
        return reise.planZiele
            .compactMap { z in z.lage.map { (z, $0.entfernung(p)) } }
            .filter { $0.1 < 40_000 && $0.0.von != nil }
            .min { $0.1 < $1.1 }?.0
    }

    private func passt(_ k: String) -> Bool {
        guard let z = ziel, let v = z.von else { return false }
        return v <= k && k <= (z.bis ?? reise.ende)
    }

    private var wurzel: String { ort.unterortVon ?? ort.id }

    private func schonDa(_ k: String) -> Bool {
        (reise.roh["order"]?[k]?.textListe ?? []).contains { $0 == wurzel || reise.orte[$0]?.unterortVon == wurzel }
    }

    /// Einfügestellen wie `GemerktBlatt`: „Am Anfang“, „Nach „…““ (ohne die letzte = Ans Ende)
    private func stellen(_ k: String) -> [(index: Int, text: String)] {
        let l = reise.roh["order"]?[k]?.textListe ?? []
        guard !l.isEmpty else { return [] }
        var out: [(index: Int, text: String)] = [(0, "Am Anfang")]
        for (i, id) in l.enumerated().dropLast() { out.append((i + 1, "Nach „\(reise.orte[id]?.name ?? "Stopp")“")) }
        return out
    }

    private func vorwahl() -> String {
        let tage = reise.tage.map(\.schluessel)
        let s = start.flatMap { tage.contains($0) ? $0 : nil } ?? (tage.contains(heuteSchluessel()) ? heuteSchluessel() : tage.first ?? "")
        // Roadtrip: Ort liegt bei einem anderen Ziel als der Tag → ersten passenden Tag vorschlagen
        if ziel != nil, !passt(s), let p = tage.first(where: passt) { return p }
        return s
    }

    var body: some View {
        let offen = reise.stopps(tag).filter { !$0.istPlatzhalter && $0.art != "hotel" && !reise.erledigt($0.id) }.count
        let n = reise.echteStopps(tag).count
        let da = schonDa(tag)
        let platzhalter = reise.stopps(tag).filter(\.istPlatzhalter)
        VStack(spacing: 0) {
            BereichKopf(titel: "„\(ort.name.isEmpty ? "Ort" : ort.name)“ einplanen")
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(reise.tage.count > 1 ? "Zu welchem Tag – und wohin im Tagesplan?" : "Wohin im Tagesplan?")
                        .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 6)
                    if reise.tage.count > 1 { tageLeiste }
                    if da {
                        Label("Schon an diesem Tag eingeplant", systemImage: "checkmark.circle")
                            .font(.system(size: 14, weight: .medium)).foregroundStyle(Farbe.leise)
                            .padding(.horizontal, 6)
                    }
                    Insel {
                        Button { ende(tag); schliessen() } label: {
                            InselZeile(titel: "Ans Ende", unter: "als Stopp \(n + 1)", pfeil: false) { SymbolKreis(symbol: "text.append") }
                        }
                        .buttonStyle(.plain)
                        InselLinie()
                        Menu {
                            ForEach(stellen(tag), id: \.index) { st in
                                Button(st.text) { dazwischen(tag, st.index); schliessen() }
                            }
                        } label: {
                            InselZeile(titel: "Dazwischen einschieben …",
                                       unter: offen > 0 ? "zwischen zwei Punkte des Tages" : "an diesem Tag noch nichts offen", pfeil: false) {
                                SymbolKreis(symbol: "text.insert")
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(offen == 0)
                        .opacity(offen == 0 ? 0.45 : 1)
                    }
                    .disabled(da)
                    .opacity(da ? 0.5 : 1)
                    if !platzhalter.isEmpty && !ort.istPlatzhalter {
                        InselTitel(text: "Als Alternative für einen Platzhalter")
                        Insel {
                            ForEach(Array(platzhalter.enumerated()), id: \.element.id) { i, p in
                                if i > 0 { InselLinie() }
                                let alt = reise.alternativen(p.id)
                                let schon = alt.contains { $0.id == wurzel }
                                let unter = (reise.uhrzeit(p.id).map { "\($0) · " } ?? "")
                                    + (schon ? "schon Alternative" : alt.isEmpty ? "noch keine Alternative" : alt.count == 1 ? "1 Alternative" : "\(alt.count) Alternativen")
                                Button { alternative(p.id); schliessen() } label: {
                                    InselZeile(titel: p.name, unter: unter, pfeil: false) {
                                        Image(systemName: PlatzhalterBlatt.symbol(p))
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(farbe(tag))
                                            .frame(width: 32, height: 32)
                                            .overlay(Circle().strokeBorder(farbe(tag), style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.6])))
                                    }
                                }
                                .buttonStyle(.plain)
                                .disabled(schon)
                                .opacity(schon ? 0.5 : 1)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
                .animation(.smooth(duration: 0.25), value: tag)
            }
            .weicheKante()
        }
        .bereich()
        .onAppear { if tag.isEmpty { tag = vorwahl() } }
        .sensoryFeedback(.selection, trigger: tag)
    }

    private func farbe(_ k: String) -> Color { Farbe.tag(reise.tage.first { $0.schluessel == k }?.nummer ?? 1) }

    /// Tage als Kapseln (`.plan-days`): Kreis mit Nummer, „Sa 12. Dez.“, darunter „Heute“; gewählt mit Ring in Tagesfarbe,
    /// Tage im Ziel des Orts mit Punkt
    private var tageLeiste: some View {
        ScrollViewReader { leser in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(reise.tage) { t in
                        let an = t.schluessel == tag
                        Button { tag = t.schluessel } label: {
                            HStack(spacing: 8) {
                                TagKreis(nummer: t.nummer, groesse: 26)
                                VStack(alignment: .leading, spacing: 0) {
                                    Text(TagWahlMenue.kurzesDatum(t)).font(.system(size: 14, weight: .medium)).foregroundStyle(Farbe.text)
                                    if t.schluessel == heuteSchluessel() {
                                        Text("Heute").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.akzent)
                                    } else if passt(t.schluessel), let z = ziel {
                                        Text(z.name).font(.system(size: 11, weight: .medium)).foregroundStyle(Farbe.leise).lineLimit(1)
                                    }
                                }
                            }
                            .padding(.leading, 6).padding(.trailing, 12).padding(.vertical, 6)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
                            .overlay(Capsule().strokeBorder(an ? Farbe.tag(t.nummer) : .clear, lineWidth: 2))
                            .opacity(ziel == nil || passt(t.schluessel) || an ? 1 : 0.6)
                        }
                        .buttonStyle(.plain)
                        .id(t.schluessel)
                        .accessibilityAddTraits(an ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 2).padding(.vertical, 2)
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
            .onAppear { leser.scrollTo(tag, anchor: .center) }
            .onChange(of: tag) { withAnimation(.smooth) { leser.scrollTo(tag, anchor: .center) } }
        }
    }
}
