import Foundation

// Planer-Thread: Empfehlungen anderer zu einem Ort der Ortskarte (Web `friendRecs`/`rvChips`, 09-profil.js)

extension Vorschlag {
    public init(beitrag: Beitrag, oeffentlich: Bool, mit auch: [Beitrag]) {
        self.beitrag = beitrag
        self.oeffentlich = oeffentlich
        self.auch = auch
    }
}

public enum OrtEmpfehlungen {
    /// Empfehlungen zum selben Ort: näher als 40 m, oder näher als 150 m mit gleichen ersten 6 Buchstaben im Namen
    public static func passend(name: String, breite: Double, laenge: Double, in alle: [Beitrag]) -> [Beitrag] {
        let n0 = String(name.lowercased().prefix(6))
        return alle.filter { b in
            guard let la = b.breite, let lo = b.laenge else { return false }
            let d = Geo.entfernung((breite, laenge), (la, lo))
            return d < 40 || (d < 150 && String(b.name.lowercased().prefix(6)) == n0)
        }
    }

    /// beste Bewertung (Rang wie `RATES`: Outstanding zuerst), nil ohne Bewertung
    public static func beste(_ l: [Beitrag]) -> Int? {
        let rang = Dictionary(uniqueKeysWithValues: Bewertung.stufen.enumerated().map { ($0.element.code, $0.offset) })
        return l.compactMap(\.bewertung).filter { rang[$0] != nil }.min { rang[$0]! < rang[$1]! }
    }

    /// Text der Kapsel „Freunde“ (`rvChips`): „Freunde: keine“, „2 · Very Good“ oder „2 Empfehlungen“
    public static func freundeText(_ l: [Beitrag]) -> String {
        guard !l.isEmpty else { return "Freunde: keine" }
        if let b = beste(l), let n = Bewertung.name(b) { return "\(l.count) · \(n)" }
        return l.count == 1 ? "1 Empfehlung" : "\(l.count) Empfehlungen"
    }

    /// Text der Kapsel „Öffentlich“: „Öffentlich: bald“ oder „n Empfehlungen“
    public static func oeffentlichText(_ l: [Beitrag]) -> String {
        l.isEmpty ? "Öffentlich: bald" : (l.count == 1 ? "1 Empfehlung" : "\(l.count) Empfehlungen")
    }
}
