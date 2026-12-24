import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (neue Kern-Datei, apple/ZUSTAENDIGKEIT.md).
/// Land zu einer Lage ohne Netz: Punkt-in-Polygon über `laender.json` (GeoJSON, Eigenschaft `cc`) wie `wmPip` in der Web-App (09j-weltkarte.js).
public struct LaenderKarte: Sendable {
    struct Land: Sendable {
        let cc: String
        /// Polygone: je Polygon Ringe (erster außen, weitere Löcher), Punkte (x = Länge, y = Breite)
        let polygone: [[[SIMD2<Double>]]]
        let rahmen: (Double, Double, Double, Double)   // minX, minY, maxX, maxY
    }

    let laender: [Land]

    /// Äußere Ränder aller Länder als Punkte auf der Einheitskugel (x rechts, y oben, z zum Betrachter; Länge 0 vorn),
    /// für den gezeichneten Globus im Rundgang
    public func kugel() -> [[SIMD3<Double>]] {
        laender.flatMap(\.polygone).compactMap(\.first).map { ring in ring.map { Self.kugelPunkt(breite: $0.y, laenge: $0.x) } }
    }
    public static func kugelPunkt(breite: Double, laenge: Double) -> SIMD3<Double> {
        let b = breite * .pi / 180, l = laenge * .pi / 180
        return SIMD3(cos(b) * sin(l), sin(b), cos(b) * cos(l))
    }

    public init(geojson: Data) throws {
        let j = try JSONSerialization.jsonObject(with: geojson) as? [String: Any] ?? [:]
        var l: [Land] = []
        for f in j["features"] as? [[String: Any]] ?? [] {
            guard let cc = (f["properties"] as? [String: Any])?["cc"] as? String,
                  let g = f["geometry"] as? [String: Any], let typ = g["type"] as? String else { continue }
            let roh: [Any] = typ == "Polygon" ? [g["coordinates"] as Any] : (g["coordinates"] as? [Any] ?? [])
            var polys: [[[SIMD2<Double>]]] = []
            var r = (180.0, 90.0, -180.0, -90.0)
            for p in roh {
                let ringe = (p as? [[[Double]]] ?? []).map { ring in ring.compactMap { $0.count >= 2 ? SIMD2($0[0], $0[1]) : nil } }
                guard let aussen = ringe.first, !aussen.isEmpty else { continue }
                for c in aussen {
                    r = (min(r.0, c.x), min(r.1, c.y), max(r.2, c.x), max(r.3, c.y))
                }
                polys.append(ringe)
            }
            if !polys.isEmpty { l.append(Land(cc: cc, polygone: polys, rahmen: r)) }
        }
        laender = l
    }

    /// Ländercode (z. B. „DE“) oder nil (Meer, unbekannt)
    public func land(breite y: Double, laenge x: Double) -> String? {
        for f in laender where x >= f.rahmen.0 && x <= f.rahmen.2 && y >= f.rahmen.1 && y <= f.rahmen.3 {
            for p in f.polygone where Self.drin(x, y, p[0]) {
                if !p.dropFirst().contains(where: { Self.drin(x, y, $0) }) { return f.cc }
            }
        }
        return nil
    }

    static func drin(_ x: Double, _ y: Double, _ r: [SIMD2<Double>]) -> Bool {
        var innen = false
        var j = r.count - 1
        for i in r.indices {
            let a = r[i], b = r[j]
            if (a.y > y) != (b.y > y) && x < (b.x - a.x) * (y - a.y) / (b.y - a.y) + a.x { innen.toggle() }
            j = i
        }
        return innen
    }
}

/// Ein Stempel im Reisepass (`pfStamps`): je Land die neueste Stelle, Zeitpunkt, Zahl der Reisen
public struct Stempel: Sendable, Equatable, Identifiable {
    public let cc: String
    public let unterzeile: String
    public let um: Double
    public let reisen: Int
    public var id: String { cc }

    public init(cc: String, unterzeile: String, um: Double, reisen: Int) {
        self.cc = cc; self.unterzeile = unterzeile; self.um = um; self.reisen = reisen
    }
}

public enum Reisepass {
    /// - Parameter orte: (Ländercode, Unterzeile, Zeitpunkt ms, Reise-Schlüssel)
    public static func stempel(_ orte: [(cc: String, unter: String, um: Double, reise: String)]) -> [Stempel] {
        var je: [String: (unter: String, um: Double, reisen: Set<String>)] = [:]
        for o in orte where !o.cc.isEmpty {
            var e = je[o.cc] ?? (unter: o.unter, um: o.um, reisen: Set<String>())
            if o.um > e.um { e.unter = o.unter; e.um = o.um }
            e.reisen.insert(o.reise)
            je[o.cc] = e
        }
        return je.map { Stempel(cc: $0.key, unterzeile: $0.value.unter, um: $0.value.um, reisen: $0.value.reisen.count) }
            .sorted { $0.um != $1.um ? $0.um > $1.um : $0.cc < $1.cc }
    }
}
