import Foundation

public extension Reise {
    /// Hinweis, wenn ein Flug nicht zur Reihenfolge der Ziele passt (Web `flOff`): liegt ein Flughafen nahe einem Ziel
    /// (≤ 250 km), muss am Abflug- bzw. Ankunftstag ein Ziel in dieser Nähe sein. Heimatflughäfen (weit weg) bleiben frei.
    func flugHinweis(_ f: Flug) -> String? {
        let ziele = planZiele.compactMap { z -> (lage: Lage, von: String, bis: String)? in
            guard let l = z.lage, let v = z.von else { return nil }
            return (l, v, z.bis ?? v)
        }
        guard !ziele.isEmpty else { return nil }
        func nah(_ p: Lage?) -> Bool { p.map { p in ziele.contains { $0.lage.entfernung(p) <= 250_000 } } ?? false }
        func passt(_ p: Lage, _ k: String) -> Bool {
            k.isEmpty || ziele.contains { $0.von <= k && k <= $0.bis && $0.lage.entfernung(p) <= 250_000 }
        }
        if let a = f.von?.lage, nah(a), !passt(a, f.abTag) { return "Abflug passt nicht zur Reihenfolge der Ziele" }
        if let b = f.nach?.lage, nah(b), !passt(b, f.anTag.isEmpty ? f.abTag : f.anTag) { return "Ankunft passt nicht zur Reihenfolge der Ziele" }
        return nil
    }
}
