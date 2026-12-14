import SwiftUI
import YovamoKern

/// Abschnitte „Ziele“ und „Gemerkte Orte“ für die Suche der Leiste (Web `renderGs`, 07-ziele-suche.js; Kern `ZielSuche`).
/// Eingehängt in `Haupt/SucheSeite.swift` (Wunschliste-Thread). Ziel antippen → Zielseite (`ZielZiel`),
/// gemerkten Ort antippen → Ort auf der Karte (wie `zShow`).
struct GemerktSuchAbschnitte: View {
    let anfrage: String
    let gewaehlt: (OrtTreffer) -> Void
    @State private var ziele = ZieleModell.shared

    static let namen = Dictionary(Kategorie.alle, uniquingKeysWith: { a, _ in a })

    /// für die „Nichts gefunden“-Anzeige der Suche
    @MainActor static func leer(_ anfrage: String) -> Bool {
        let z = ZieleModell.shared.ziele
        return ZielSuche.ziele(z, anfrage).isEmpty && ZielSuche.orte(z, anfrage, hoechstens: 1, kategorieNamen: Self.namen).isEmpty
    }

    var body: some View {
        let zs = ZielSuche.ziele(ziele.ziele, anfrage)
        let os = ZielSuche.orte(ziele.ziele, anfrage, kategorieNamen: Self.namen)
        if !zs.isEmpty {
            Section("Ziele · \(zs.count)") {
                ForEach(zs, id: \.id) { z in
                    NavigationLink(value: ZielZiel(id: z.id)) {
                        HStack(spacing: 12) {
                            Image(systemName: "bookmark.fill").font(.system(size: 14)).foregroundStyle(.white)
                                .frame(width: 32, height: 32).background(ZielFarbe.von(z.id), in: Circle())
                            VStack(alignment: .leading, spacing: 2) {
                                Text(z.name.isEmpty ? "Ziel" : z.name).font(.system(size: 15.5, weight: .medium))
                                Text("\(ZielDetail.offen(z).count) gemerkt").font(.footnote).foregroundStyle(Farbe.leise)
                            }
                        }
                    }
                }
            }
        }
        if !os.isEmpty {
            Section("Gemerkte Orte · \(os.count)") {
                ForEach(os) { t in
                    Button {
                        if let la = t.ort.breite, let lo = t.ort.laenge {
                            gewaehlt(OrtTreffer(id: t.id, name: t.ort.name, adresse: t.ort.adresse ?? "", breite: la, laenge: lo, kategorie: t.ort.kategorie))
                        }
                    } label: {
                        HStack(spacing: 12) {
                            SymbolKreis(symbol: Kategorie.symbol(t.ort.kategorie))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(t.ort.name).font(.system(size: 15.5)).foregroundStyle(Farbe.text).lineLimit(1)
                                let teile = ["gemerkt in „\(t.zielName)“", Kategorie.name(t.ort.kategorie)].filter { !$0.isEmpty }
                                Text(teile.joined(separator: " · ")).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                            if t.ort.hatLage { Image(systemName: "map").font(.system(size: 13)).foregroundStyle(Farbe.akzent) }
                        }
                    }
                }
            }
        }
    }
}
