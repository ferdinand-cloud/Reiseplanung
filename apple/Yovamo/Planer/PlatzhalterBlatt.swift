import SwiftUI
import YovamoKern

/// Platzhalter (Mittagessen, Abendprogramm …) mit seinen Alternativen als Bereich von unten
/// (Vorbild `slotRender`/Platzhalter-Karte, 17b-platzhalter.js): Titel mittig, × rechts,
/// Alternativen mit Weg vom Stopp davor, die gewählte mit Haken. Antippen öffnet den Ort.
/// Nur lesen: Wählen, Tauschen und Abstimmen kommen mit dem Schreiben.
struct PlatzhalterBlatt: View {
    let reise: Reise
    let platzhalter: Ort
    let tag: String
    @Environment(\.dismiss) private var schliessen

    /// Symbol je Vorlage (`SLOTT`): Frühstück, Mittagessen, Kaffee, Abendessen, Abendprogramm, eigener Name
    static func symbol(_ p: Ort) -> String {
        switch p.roh["st"]?.text ?? "" {
        case "fr": return "sun.horizon"
        case "mi": return "fork.knife"
        case "ka": return "cup.and.saucer"
        case "ab": return "moon"
        case "pr": return "star"
        default: return "flag"
        }
    }

    private var gewaehlt: String? { platzhalter.roh["pick"]?.text }

    /// Bezug für „n Min. zu Fuß“: der Stopp mit Lage davor, sonst die Unterkunft am Tagesbeginn (`slotRef`)
    private var bezug: (lage: Lage, name: String)? {
        let ids = reise.roh["order"]?[tag]?.textListe ?? []
        let eigene = gewaehlt.flatMap { g in ids.firstIndex(of: g) } ?? ids.firstIndex(of: platzhalter.id) ?? ids.count
        let alle = reise.orte
        for id in ids.prefix(eigene).reversed() {
            if let o = alle[id], let la = o.breite, let lo = o.laenge { return (Lage(breite: la, laenge: lo), o.name) }
        }
        if let h = reise.tagesStart(tag) ?? reise.tagesEnde(tag), let l = h.lage { return (l, "der Unterkunft") }
        return nil
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 12) {
                    kopf
                    let alt = reise.alternativen(platzhalter.id)
                    if alt.isEmpty {
                        Insel {
                            Text("Noch keine Alternative")
                                .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                                .frame(maxWidth: .infinity).padding(.vertical, 22)
                        }
                    } else {
                        Insel {
                            ForEach(Array(alt.enumerated()), id: \.element.id) { i, o in
                                if i > 0 { InselLinie() }
                                NavigationLink {
                                    OrtInhalt(reise: reise, ort: o, tag: tag)
                                } label: {
                                    InselZeile(titel: o.name, unter: unterzeile(o)) {
                                        ZStack {
                                            SymbolKreis(symbol: Kategorie.symbol(o))
                                            if istGewaehlt(o) {
                                                Image(systemName: "checkmark.circle.fill")
                                                    .font(.system(size: 15))
                                                    .foregroundStyle(.white, Farbe.akzent)
                                                    .offset(x: 12, y: 11)
                                            }
                                        }
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    NurLesenHinweis(text: "Wählen, Tauschen und Abstimmen gehen vorerst in der Web-App.")
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 20)
            }
            .navigationTitle(platzhalter.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() }
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var kopf: some View {
        let n = reise.alternativen(platzhalter.id).count
        let tagNr = reise.tage.first { $0.schluessel == tag }?.nummer ?? 1
        return HStack(spacing: 12) {
            Image(systemName: Self.symbol(platzhalter))
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(Farbe.tag(tagNr))
                .frame(width: 40, height: 40)
                .overlay(Circle().strokeBorder(Farbe.tag(tagNr), style: StrokeStyle(lineWidth: 1.8, dash: [3.4, 3])))
            VStack(alignment: .leading, spacing: 2) {
                Text("Platzhalter · Tag \(tagNr)" + (reise.uhrzeit(platzhalter.id).map { " · \($0)" } ?? ""))
                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                Text(n == 0 ? "Keine Alternative" : n == 1 ? "1 Alternative" : "\(n) Alternativen")
                    .font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
            }
            Spacer()
        }
        .padding(.horizontal, 4)
        .padding(.top, 6)
    }

    private func istGewaehlt(_ o: Ort) -> Bool {
        guard let g = gewaehlt else { return false }
        return g == o.id || reise.orte[g]?.unterortVon == o.id
    }

    private func unterzeile(_ o: Ort) -> String {
        var t: [String] = []
        if istGewaehlt(o) { t.append("Gewählt") }
        if let b = bezug, let la = o.breite, let lo = o.laenge {
            let m = b.lage.entfernung(Lage(breite: la, laenge: lo))
            t.append("\(Wegart.fuss.minuten(m)) Min. zu Fuß von \(b.name)")
        } else if let k = KategorieName.text(o) { t.append(k) }
        return t.joined(separator: " · ")
    }
}
