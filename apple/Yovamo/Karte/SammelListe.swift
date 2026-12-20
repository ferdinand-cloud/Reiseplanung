import SwiftUI
import YovamoKern

/// Sammelkreis mit Orten fast am selben Punkt (z. B. gleiches Gebäude) angetippt (Web clList): Liste von unten
/// „n Orte an dieser Stelle“, Tipp öffnet den Ort.
nonisolated struct SammelListe: Identifiable, Sendable {
    let ids: [String]
    var id: String { ids.joined(separator: ",") }
}

struct SammelListeBlatt: View {
    let reise: Reise
    let ids: [String]
    let waehlen: (String) -> Void
    @Environment(\.dismiss) private var schliessen

    private struct Zeile: Identifiable {
        let id: String
        let name: String
        let kategorie: String
        let unter: String
        let farbe: Color
    }

    private var zeilen: [Zeile] {
        ids.compactMap { id in
            if let h = reise.hotels.first(where: { $0.id == id }) {
                return Zeile(id: id, name: h.name, kategorie: "hotel", unter: "Unterkunft", farbe: Farbe.leise)
            }
            guard let o = reise.orte[id] else { return nil }
            for t in reise.tage {
                let s = reise.stopps(t.schluessel).filter { $0.art != "hotel" }
                if let n = s.firstIndex(where: { $0.id == id }) {
                    return Zeile(id: id, name: o.name, kategorie: o.kategorie, unter: "Stopp \(n + 1) · \(Datum.kurz(t.schluessel))", farbe: Farbe.tag(t.nummer))
                }
            }
            return Zeile(id: id, name: o.name, kategorie: o.kategorie, unter: "Gemerkt", farbe: Farbe.leise)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            BereichKopf(titel: "\(ids.count) Orte an dieser Stelle")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(zeilen) { z in
                        Button {
                            schliessen()
                            waehlen(z.id)
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: Kategorie.symbol(z.kategorie))
                                    .font(.system(size: 15))
                                    .foregroundStyle(z.farbe)
                                    .frame(width: 32, height: 32)
                                    .background(z.farbe.opacity(0.14), in: Circle())
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(z.name).font(.body).foregroundStyle(Farbe.text).lineLimit(1)
                                    Text(z.unter).font(.footnote).foregroundStyle(Farbe.leise)
                                }
                                Spacer(minLength: 0)
                            }
                            .padding(.horizontal, 20)
                            .padding(.vertical, 8)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .weicheKante()
        }
        .padding(.top, 16)
        .bereich()
    }
}
