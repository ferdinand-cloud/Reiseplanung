import Foundation

/// Ein Weg zwischen zwei aufeinanderfolgenden Stopps eines Tages, für die Karte (echte Wege per Apple, keine Luftlinien).
public struct KartenWeg: Sendable, Hashable, Identifiable {
    public let von: Ort
    public let nach: Ort
    public let art: Wegart
    /// Ist die Art gespeichert (`legMode`) oder nur ein Vorschlag nach Entfernung?
    public let gespeichert: Bool
    public var id: String { "\(von.id)>\(nach.id)|\(art.rawValue)" }

    public static func == (a: KartenWeg, b: KartenWeg) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

extension Reise {
    /// Wege eines Tages in Reihenfolge (nur Stopps mit Lage; Platzhalter ohne Lage fallen weg).
    /// Beobachter bekommen keine Wege (Privatsphäre: „Beobachter: keine Routen“).
    public func kartenWege(tag: String, beobachter: Bool) -> [KartenWeg] {
        guard !beobachter else { return [] }
        let s = stopps(tag).filter { $0.hatLage }
        guard s.count > 1 else { return [] }
        return zip(s, s.dropFirst()).compactMap { a, b in
            guard let la = a.breite, let lo = a.laenge, let lb = b.breite, let lob = b.laenge else { return nil }
            if let art = wegart(tag: tag, nach: b.id) {
                return KartenWeg(von: a, nach: b, art: art, gespeichert: true)
            }
            let m = EntdeckenListe.abstand((la, lo), (lb, lob))
            return KartenWeg(von: a, nach: b, art: Reise.wegVorschlag(m), gespeichert: false)
        }
    }
}
