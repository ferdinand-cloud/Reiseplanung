import Foundation

/// „Passt zu Tag n“ in Gemerkt (Web `suggest`/`bestInsert`/`gmCards`, 10-karte.js): Umweg in Minuten an der besten Stelle
/// des Tages und Reihenfolge der Vorschläge.
public extension Reise {
    /// Grobe Dauer ohne Netz wie `tmin` der Web-App (Minuten, nicht gerundet)
    static func tmin(_ a: Lage, _ b: Lage) -> Double {
        let d = a.entfernung(b)
        return d < 1800 ? d * 1.3 / 80 : 8 + d * 1.3 / 1000 * 2.2
    }

    /// Zusätzliche Minuten, wenn `o` an der günstigsten Stelle des Tages `k` eingefügt wird (`bestInsert().extra`).
    /// Ohne Lage nil; Tag ohne Stopps und ohne Unterkunft 0.
    func umwegMinuten(_ o: Ort, tag k: String) -> Int? {
        guard let p = Lage.aus(o.roh) else { return nil }
        let pts = stopps(k).compactMap { Lage.aus($0.roh) }
        let hs = tagesStart(k)?.lage, he = tagesEnde(k)?.lage
        if hs == nil && he == nil && pts.isEmpty { return 0 }
        var best = Double.infinity
        for j in 0...pts.count {
            let vor = j == 0 ? hs : pts[j - 1]
            let nach = j == pts.count ? he : pts[j]
            var e = 0.0
            if let a = vor { e += Self.tmin(a, p) }
            if let b = nach { e += Self.tmin(p, b) }
            if let a = vor, let b = nach { e -= Self.tmin(a, b) }
            best = min(best, e)
        }
        return max(0, Int(best.rounded()))
    }

    /// Wert zum Sortieren (`suggest`): Abstand; Essen zählt ×0,6, wenn am Tag noch keins ist, Bar ×0,8
    func vorschlagWert(_ o: Ort, abstand d: Double, tag k: String) -> Double {
        let da = Set(stopps(k).map(\.kategorie))
        if o.kategorie == "essen" && !da.contains("essen") { return d * 0.6 }
        if o.kategorie == "bar" && !da.contains("bar") { return d * 0.8 }
        return d
    }
}
