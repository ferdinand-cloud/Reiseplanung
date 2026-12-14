import Foundation

/// „Besucht auf Reisen“ auf der Zielseite (Web `zVisited` in 07-ziele-suche.js):
/// erledigte Orte eigener Reisen im Gebiet des Ziels (ohne Hotels, ohne Orte, die schon im Ziel stehen)
/// und gemerkte Orte des Ziels, die auf einer Reise erledigt wurden – je mit der eigenen Bewertung.
public enum ZielBesucht {
    public struct Eintrag: Sendable, Equatable, Identifiable {
        public let reise: String
        public let reiseName: String
        public let ort: Ort
        /// Bewertung (Code wie `RATES`), 0 = keine
        public let bewertung: Int
        /// gemerkter Ort im Ziel, falls der Besuch zu einem gehört
        public let zielOrt: String?
        public var id: String { reise + "/" + ort.id }
    }

    /// Besuche eines Orts in einer Reise (`zVisits`): der Ort selbst und seine weiteren Besuche (`of`)
    static func besuche(_ t: Reise, _ k: String) -> [String] {
        [k] + (t.roh["places"]?.objekt ?? [:]).filter { $0.value["of"]?.text == k }.map(\.key)
    }

    /// `reisen`: eigene Reisen mit Besitzer (für die alte gemeinsame Bewertung)
    public static func liste(ziel z: Reise, reisen: [(reise: Reise, besitzer: String)], ich: String) -> [Eintrag] {
        let gebiete = z.roh["orte"]?.liste ?? []
        let zielOrte = z.roh["places"]?.objekt ?? [:]
        var out: [Eintrag] = []
        var zielBesucht: Set<String> = []
        for (t, besitzer) in reisen.sorted(by: { $0.reise.start > $1.reise.start }) {
            guard !(t.roh["ziel"]?.istWahr ?? false), !(t.roh["arch"]?.istWahr ?? false), !(t.roh["seed"]?.istWahr ?? false) else { continue }
            for (k, q) in (t.roh["places"]?.objekt ?? [:]).sorted(by: { $0.key < $1.key }) {
                guard q["of"] == nil, q["k"]?.text != "hotel", q["c"]?.text != "hotel", let l = Lage.aus(q),
                      gebiete.contains(where: { GemerktZiele.imGebiet($0, l) }),
                      besuche(t, k).contains(where: { t.erledigt($0) }) else { continue }
                let bew = t.bewertung(k, von: ich, besitzer: besitzer)
                // zum Ziel gehörig: Verweis `zl` oder gleicher Ort → als „besuchter gemerkter Ort“ (einmal je Zielort)
                var zp: String?
                if let zl = q["zl"]?.text, zl.hasPrefix(z.id + "/"), zielOrte[String(zl.dropFirst(z.id.count + 1))] != nil {
                    zp = String(zl.dropFirst(z.id.count + 1))
                } else if let g = zielOrte.first(where: { GemerktZiele.gleich($0.value, q) }) {
                    zp = g.key
                }
                if let zp {
                    guard !zielBesucht.contains(zp) else { continue }
                    zielBesucht.insert(zp)
                }
                out.append(Eintrag(reise: t.id, reiseName: t.name, ort: Ort(id: k, roh: q), bewertung: bew, zielOrt: zp))
            }
        }
        return out
    }
}
