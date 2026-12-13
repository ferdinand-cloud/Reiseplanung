import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (neue Kern-Datei, apple/ZUSTAENDIGKEIT.md).
// Wie `dcList`/`dcMerge`/`pubLoad`/`samePl` in der Web-App (06-kommentare-entdecken.js, 07-ziele-suche.js).

/// Ein Vorschlag im Entdecken: ein Ort, ggf. von mehreren empfohlen („auch empfohlen von …“)
public struct Vorschlag: Sendable, Equatable, Identifiable {
    public let beitrag: Beitrag
    /// stammt aus `pub` (öffentlich) statt von Freunden
    public let oeffentlich: Bool
    public var auch: [Beitrag]
    /// `{uid}/{id}` wie `r.key`
    public var id: String { "\(beitrag.von)/\(beitrag.id)" }
}

public enum EntdeckenListe {
    /// 9 Geohash-Zellen (Genauigkeit 4) rund um einen Punkt (`pubCells`)
    public static func zellen(_ la: Double, _ lo: Double) -> [String] {
        var r: [String] = []
        for dy in [-1.0, 0, 1] { for dx in [-1.0, 0, 1] {
            let z = Sichtbarkeit.geohash(la + dy * 0.176, lo + dx * 0.352, 4)
            if !r.contains(z) { r.append(z) }
        } }
        return r
    }

    /// Mitte einer Reise (`tripCenter`, vereinfacht): Unterkünfte und Ziele, sonst alle Orte; nil ohne Koordinaten
    public static func reiseMitte(_ roh: JSONWert) -> (Double, Double)? {
        func punkte(_ l: [JSONWert]) -> [(Double, Double)] {
            l.compactMap { p in
                guard let a = p["la"]?.zahl, let b = p["lo"]?.zahl, a != 0 || b != 0 else { return nil }
                return (a, b)
            }
        }
        var pts = punkte((roh["hotels"]?.liste ?? []) + (roh["orte"]?.liste ?? []))
        if pts.isEmpty { pts = punkte(Array((roh["places"]?.objekt ?? [:]).values)) }
        guard !pts.isEmpty else { return nil }
        return (pts.map(\.0).reduce(0, +) / Double(pts.count), pts.map(\.1).reduce(0, +) / Double(pts.count))
    }

    public enum Quelle: String, Sendable, CaseIterable { case alle, freunde, abos }

    /// Entfernung in Metern (Haversine wie `dist`)
    public static func abstand(_ a: (Double, Double), _ b: (Double, Double)) -> Double {
        let r = Double.pi / 180, R = 6_371_000.0
        let dLa = (b.0 - a.0) * r, dLo = (b.1 - a.1) * r
        let x = sin(dLa / 2) * sin(dLa / 2) + cos(a.0 * r) * cos(b.0 * r) * sin(dLo / 2) * sin(dLo / 2)
        return 2 * R * asin(min(1, sqrt(x)))
    }

    /// `zKey`: klein, ohne Akzente, nur a–z0–9, die ersten 6 Zeichen
    public static func namensKern(_ n: String) -> String {
        let s = n.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "en_US_POSIX"))
        return String(s.unicodeScalars.filter { ("a"..."z").contains($0) || ("0"..."9").contains($0) }.map(Character.init).prefix(6))
    }

    /// derselbe Ort (`samePl`): unter 120 m und gleicher Namenskern
    public static func gleicherOrt(_ a: Beitrag, _ b: Beitrag) -> Bool {
        guard let la = a.breite, let lo = a.laenge, let lb = b.breite, let ob = b.laenge else { return false }
        return abstand((la, lo), (lb, ob)) < 120 && namensKern(a.name) == namensKern(b.name)
    }

    /// Stammt die Empfehlung aus einer eigenen (gemeinsamen) Reise? Dann ist es dieselbe Reise-Bewertung, nicht „Freund empfiehlt“
    /// (`recFromMyTrip`: Dokument-ID beginnt mit der bereinigten Reise-ID + „_“)
    public static func ausEigenerReise(_ b: Beitrag, reisen: [String]) -> Bool {
        reisen.contains { tid in
            let c = String(tid.unicodeScalars.filter { CharacterSet.alphanumerics.contains($0) && $0.isASCII || $0 == "_" || $0 == "-" }.map(Character.init))
            return !c.isEmpty && b.id.hasPrefix(c + "_")
        }
    }

    /// Liste wie `dcList`:
    /// - `freunde`: Beiträge abonnierter Freunde (recs), `oeffentlich`: neueste öffentliche (pub), `abos`: pub abonnierter Creator.
    /// - Freunde, die man nicht abonniert hat, erscheinen nirgends (`dcShowFriend`).
    /// - Sortierung: Highlight zuerst, dann Bewertung, dann neueste; derselbe Ort von mehreren = ein Vorschlag.
    public static func liste(quelle: Quelle, freunde: [Beitrag], oeffentlich: [Beitrag], abos: [Beitrag],
                             istFreund: @escaping (String) -> Bool, abonniert: @escaping (String) -> Bool, ich: String,
                             kategorien: Set<String> = []) -> [Vorschlag] {
        let zeigen: (Beitrag) -> Bool = { !istFreund($0.von) || abonniert($0.von) }
        var l: [Vorschlag]
        switch quelle {
        case .abos:
            l = abos.filter { !istFreund($0.von) && $0.von != ich }.map { Vorschlag(beitrag: $0, oeffentlich: true, auch: []) }
        case .freunde:
            l = freunde.filter(zeigen).map { Vorschlag(beitrag: $0, oeffentlich: false, auch: []) }
        case .alle:
            l = freunde.filter(zeigen).map { Vorschlag(beitrag: $0, oeffentlich: false, auch: []) }
            var ids = Set(l.map(\.id))
            for b in oeffentlich where b.von != ich && zeigen(b) {
                let v = Vorschlag(beitrag: b, oeffentlich: true, auch: [])
                if ids.insert(v.id).inserted { l.append(v) }
            }
        }
        if !kategorien.isEmpty {
            l = l.filter { kategorien.contains($0.beitrag.kategorie.isEmpty ? "sight" : $0.beitrag.kategorie) }
        }
        func rang(_ b: Beitrag) -> Int { b.highlight ? 0 : (b.bewertung == nil ? 99 : Bewertung.rang(b.bewertung) + 1) }
        l.sort { a, b in
            let ra = rang(a.beitrag), rb = rang(b.beitrag)
            return ra != rb ? ra < rb : a.beitrag.um > b.beitrag.um
        }
        var behalten: [Vorschlag] = []
        for v in l {
            if v.beitrag.hatLage, let i = behalten.firstIndex(where: { $0.beitrag.hatLage && gleicherOrt($0.beitrag, v.beitrag) }) {
                if behalten[i].beitrag.von != v.beitrag.von && !behalten[i].auch.contains(where: { $0.von == v.beitrag.von }) {
                    behalten[i].auch.append(v.beitrag)
                }
            } else {
                behalten.append(v)
            }
        }
        return behalten
    }
}
