import Foundation

/// Fotoübersicht einer Reise (Reiseseite › Fotos, Entwurf C „Erinnerungen“, Ferdinand 21.12.2026):
/// alle Fotos in Reihenfolge der Tage, Highlights (gut bewertete Orte und Tages-Highlights), je Tag und je Ort.
/// Quelle ist nur das Reise-Dokument (`photos` = Ort → Fotos, `order` = Tag → Orte), keine Foto-Dokumente.
public struct FotoUebersicht: Sendable, Equatable {
    public struct TagGruppe: Sendable, Equatable, Identifiable {
        public let tag: Tag
        public let fotos: [String]
        public var id: String { tag.schluessel }
    }

    public struct OrtGruppe: Sendable, Equatable, Identifiable {
        /// Hauptort (mehrere Besuche desselben Orts zählen zusammen)
        public let ort: String
        public let name: String
        public let fotos: [String]
        public var id: String { ort }
    }

    /// Fotos in Reihenfolge der Tage, dann die übrigen (Orte ohne Tag), jedes Foto einmal
    public let alle: [String]
    /// Fotos von gut bewerteten Orten (Outstanding, Must Have) und Tages-Highlights, Reihenfolge wie `alle`
    public let highlights: [String]
    /// nur Tage mit Fotos
    public let tage: [TagGruppe]
    /// Orte mit Fotos, die meisten Fotos zuerst
    public let orte: [OrtGruppe]

    public init(reise: Reise, ich: String = "", besitzer: String = "") {
        let roh = reise.roh
        let alleOrte = reise.orte
        var gesehen = Set<String>()
        var alle: [String] = []
        var tage: [TagGruppe] = []
        var jeOrt: [String: [String]] = [:]
        var reihenfolge: [String] = []

        func nimm(_ ort: String) -> [String] {
            var neu: [String] = []
            for f in reise.fotos(ort) where gesehen.insert(f).inserted { neu.append(f) }
            guard !neu.isEmpty else { return [] }
            let w = Sichtbarkeit.wurzel(roh, ort)
            if jeOrt[w] == nil { reihenfolge.append(w) }
            jeOrt[w, default: []].append(contentsOf: neu)
            return neu
        }

        for t in reise.tage {
            var fotos: [String] = []
            for id in roh["order"]?[t.schluessel]?.textListe ?? [] where alleOrte[id] != nil {
                fotos.append(contentsOf: nimm(id))
            }
            alle.append(contentsOf: fotos)
            if !fotos.isEmpty { tage.append(TagGruppe(tag: t, fotos: fotos)) }
        }
        for id in alleOrte.keys.sorted() { alle.append(contentsOf: nimm(id)) }

        let platz = Dictionary(reihenfolge.enumerated().map { ($1, $0) }, uniquingKeysWith: { a, _ in a })
        self.alle = alle
        self.tage = tage
        self.orte = reihenfolge
            .map { OrtGruppe(ort: $0, name: alleOrte[$0]?.name ?? "", fotos: jeOrt[$0] ?? []) }
            .sorted { a, b in
                a.fotos.count != b.fotos.count ? a.fotos.count > b.fotos.count : (platz[a.ort] ?? 0) < (platz[b.ort] ?? 0)
            }
        let top = Set(Sichtbarkeit.reiseFotos(roh, ich: ich, besitzer: besitzer).filter(\.top).map(\.foto))
        self.highlights = alle.filter { top.contains($0) }
    }

    /// „1 Foto“ / „12 Fotos“
    public static func anzahl(_ n: Int) -> String { n == 1 ? "1 Foto" : "\(n) Fotos" }
}
