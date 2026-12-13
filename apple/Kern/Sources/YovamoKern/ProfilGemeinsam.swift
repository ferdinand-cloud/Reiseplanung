import Foundation

/// Reiter „Gemeinsam“ im Profil eines Freundes wie die Web-App (09b-profil-fremd.js `pfoGemHTML`, 08-chat.js `chMatch`):
/// gemeinsame Reisen und Orte, an denen wir beide waren (veröffentlichter Ort des Freundes liegt < 120 m von einem Ort
/// einer meiner Reisen und die ersten 6 Buchstaben des Namens stimmen überein).
public enum ProfilGemeinsam {
    public struct Ort: Sendable, Equatable {
        public let name: String
        public let breite: Double
        public let laenge: Double
        public init(name: String, breite: Double, laenge: Double) { self.name = name; self.breite = breite; self.laenge = laenge }
    }

    /// Orte einer Reise (`places`, ohne Unterorte `of`), nur mit Lage
    public static func orte(_ roh: JSONWert) -> [Ort] {
        (roh["places"]?.objekt ?? [:]).values.compactMap { p in
            guard p["of"] == nil, let la = p["la"]?.zahl, let lo = p["lo"]?.zahl, la.isFinite, lo.isFinite else { return nil }
            return Ort(name: p["n"]?.text ?? "", breite: la, laenge: lo)
        }
    }

    /// Beiträge des Freundes, deren Ort auch in meinen Reisen vorkommt
    public static func beideHier(_ beitraege: [Beitrag], meine: [Ort]) -> [Beitrag] {
        beitraege.filter { b in
            guard let la = b.breite, let lo = b.laenge else { return false }
            let k = String(b.name.lowercased().prefix(6))
            return meine.contains { o in
                EntdeckenListe.abstand((o.breite, o.laenge), (la, lo)) < 120 && String(o.name.lowercased().prefix(6)) == k
            }
        }
    }
}
