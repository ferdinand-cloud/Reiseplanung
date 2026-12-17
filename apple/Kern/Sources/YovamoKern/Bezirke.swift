import Foundation

/// Bezirke je Reiseziel aus OpenStreetMap (Web 12-kartenebenen.js nbFetch/nbParse/joinRings/simp).
/// Ablauf wie Web, drei Overpass-Abfragen:
/// 1. `abfrageUmgebung`: Verwaltungsgrenzen, in denen der Zielpunkt liegt → `kandidaten` (Stufe 4–10, > 4 km Diagonale, feinste zuerst)
/// 2. `abfrageUnter`: benannte Grenzen feinerer Stufen im Suchgebiet → `unterStufe` (gröbste Stufe mit 3–120 Bezirken)
/// 3. `abfrageGeometrie`: deren Umrisse → `auswerten` (äußere Wege zu Ringen verbunden, vereinfacht)
/// Overpass ist ein öffentlicher Dienst: Ergebnis je Ziel zwischenspeichern (Web 60 Tage).
public enum Bezirke {
    public struct Grenze: Sendable, Equatable {
        public let id: Int
        public let stufe: Int
        public let name: String
        public let minB: Double, minL: Double, maxB: Double, maxL: Double
    }

    public struct Bezirk: Codable, Sendable, Equatable {
        public let name: String
        /// Ringe als [Länge, Breite]-Paare (GeoJSON-Reihenfolge), ohne den doppelten Schlusspunkt
        public let ringe: [[[Double]]]
    }

    public struct Stand: Codable, Sendable, Equatable {
        public let zeit: Double
        public let stadt: String
        public let bezirke: [Bezirk]
        public init(zeit: Double, stadt: String, bezirke: [Bezirk]) { self.zeit = zeit; self.stadt = stadt; self.bezirke = bezirke }
    }

    public static let server = ["https://overpass-api.de/api/interpreter", "https://overpass.kumi.systems/api/interpreter"]

    public static func abfrageUmgebung(_ la: Double, _ lo: Double) -> String {
        "[out:json][timeout:25];is_in(\(la),\(lo))->.a;rel(pivot.a)[boundary=administrative][admin_level];out tags bb;"
    }

    /// Suchgebiet um das Ziel (Web destBB mit r × 1,3), geschnitten mit der Grenze.
    /// nil, wenn es keine feinere Stufe bis 10 gibt (Stufe ≥ 10): `c.stufe + 1...10` wäre dann ein ungültiger Bereich
    /// und beendet die App (Absturz beim Start 17.12.2026, Fehlerprotokoll).
    public static func abfrageUnter(_ c: Grenze, la: Double, lo: Double, radius: Double) -> String? {
        guard c.stufe < 10 else { return nil }
        let r = radius * 1.3
        let a = r / 111_320, b = r / (111_320 * cos(la * .pi / 180))
        let qb = [max(la - a, c.minB), max(lo - b, c.minL), min(la + a, c.maxB), min(lo + b, c.maxL)].map { String(format: "%.4f", $0) }.joined(separator: ",")
        let stufen = (c.stufe + 1...10).map(String.init).joined(separator: "|")
        return "[out:json][timeout:30];rel[boundary=administrative][admin_level~\"^(\(stufen))$\"][name](\(qb));out tags bb;"
    }

    public static func abfrageGeometrie(_ ids: [Int]) -> String {
        "[out:json][timeout:40];rel(id:\(ids.map(String.init).joined(separator: ",")));out geom;"
    }

    static func grenze(_ e: JSONWert) -> Grenze? {
        guard let b = e["bounds"], let id = e["id"]?.zahl, let lv = e["tags"]?["admin_level"]?.zahl,
              let a = b["minlat"]?.zahl, let c = b["minlon"]?.zahl, let d = b["maxlat"]?.zahl, let f = b["maxlon"]?.zahl else { return nil }
        return Grenze(id: Int(id), stufe: Int(lv), name: e["tags"]?["name"]?.text ?? "", minB: a, minL: c, maxB: d, maxL: f)
    }

    /// Schritt 1: Grenzen um den Punkt, Stufe 4–9, Diagonale > 4 km, feinste Stufe zuerst (höchstens 3 versuchen).
    /// Stufe 10 fällt weg: darunter gibt es keine feinere Stufe bis 10 (Web fragt dann mit leerer Liste, findet nichts).
    public static func kandidaten(_ antwort: JSONWert, la: Double, lo: Double) -> [Grenze] {
        (antwort["elements"]?.liste ?? []).compactMap(grenze).filter { g in
            (4...9).contains(g.stufe) && la >= g.minB && la <= g.maxB && lo >= g.minL && lo <= g.maxL
                && Geo.entfernung((g.minB, g.minL), (g.maxB, g.maxL)) > 4000
        }.sorted { $0.stufe > $1.stufe }
    }

    /// Schritt 2: Bezirke innerhalb der Grenze, gröbste Stufe mit 3–120 Einträgen; nil = nächsten Kandidaten versuchen
    public static func unterStufe(_ antwort: JSONWert, in c: Grenze, toleranz t: Double = 0.003) -> [Int]? {
        var je: [Int: [Int]] = [:]
        for g in (antwort["elements"]?.liste ?? []).compactMap(grenze) where g.id != c.id {
            if g.minB < c.minB - t || g.maxB > c.maxB + t || g.minL < c.minL - t || g.maxL > c.maxL + t { continue }
            je[g.stufe, default: []].append(g.id)
        }
        guard let lv = je.keys.sorted().first(where: { (3...120).contains(je[$0]!.count) }) else { return nil }
        return je[lv]
    }

    /// Schritt 3: Umrisse (äußere Wege verbinden, vereinfachen), Namen eindeutig, natürlich sortiert
    public static func auswerten(_ antwort: JSONWert) -> [Bezirk] {
        var aus: [Bezirk] = []
        var gesehen = Set<String>()
        for e in antwort["elements"]?.liste ?? [] {
            guard e["type"]?.text == "relation", let n0 = e["tags"]?["name"]?.text, !n0.isEmpty else { continue }
            let n = String(n0.prefix(60))
            guard !gesehen.contains(n) else { continue }
            let wege: [[[Double]]] = (e["members"]?.liste ?? []).compactMap { m in
                guard m["type"]?.text == "way", m["role"]?.text != "inner", let g = m["geometry"]?.liste else { return nil }
                let p = g.compactMap { q -> [Double]? in
                    guard let lo = q["lon"]?.zahl, let la = q["lat"]?.zahl else { return nil }
                    return [lo, la]
                }
                return p.count > 1 ? p : nil
            }
            let ringe = ringeVerbinden(wege).map { r in Array(vereinfachen(r, toleranz: 0.0001).dropLast()) }.filter { $0.count >= 3 }
            guard !ringe.isEmpty else { continue }
            gesehen.insert(n)
            aus.append(Bezirk(name: n, ringe: ringe))
        }
        return aus.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Liegt der Punkt im Bezirk? (Strahlverfahren über alle Ringe, gerade/ungerade)
    public static func enthaelt(_ b: Bezirk, la: Double, lo: Double) -> Bool {
        var drin = false
        for r in b.ringe where r.count >= 3 {
            var j = r.count - 1
            for i in 0..<r.count {
                let xi = r[i][0], yi = r[i][1], xj = r[j][0], yj = r[j][1]
                if (yi > la) != (yj > la) && lo < (xj - xi) * (la - yi) / (yj - yi) + xi { drin.toggle() }
                j = i
            }
        }
        return drin
    }

    /// Wege zu geschlossenen Ringen zusammensetzen (Web joinRings)
    static func ringeVerbinden(_ wege: [[[Double]]]) -> [[[Double]]] {
        var rest = wege.filter { $0.count > 1 }
        var aus: [[[Double]]] = []
        while !rest.isEmpty {
            var r = rest.removeFirst()
            var schutz = 0
            while r.first! != r.last!, schutz < 5000 {
                schutz += 1
                var treffer = false
                for i in rest.indices {
                    let s = rest[i]
                    let ohneErsten = Array(r.dropFirst())
                    if r.last! == s.first! { r += Array(s.dropFirst()) }
                    else if r.last! == s.last! { r += Array(s.reversed().dropFirst()) }
                    else if r.first! == s.last! { r = s + ohneErsten }
                    else if r.first! == s.first! { r = Array(s.reversed()) + ohneErsten }
                    else { continue }
                    rest.remove(at: i)
                    treffer = true
                    break
                }
                if !treffer { break }
            }
            if r.count >= 4 { aus.append(r) }
        }
        return aus
    }

    /// Douglas-Peucker (Web simp), Toleranz in Grad
    static func vereinfachen(_ p: [[Double]], toleranz tol: Double) -> [[Double]] {
        guard p.count >= 5 else { return p }
        var behalten = [Bool](repeating: false, count: p.count)
        behalten[0] = true
        behalten[p.count - 1] = true
        var stapel = [(0, p.count - 1)]
        while let oben = stapel.popLast() {
            let (s, e) = oben
            let a = p[s], b = p[e], dx = b[0] - a[0], dy = b[1] - a[1], l2 = dx * dx + dy * dy
            var md = 0.0, mi = -1
            if e - s > 1 {
                for i in (s + 1)..<e {
                    let q = p[i]
                    let t = l2 > 0 ? max(0, min(1, ((q[0] - a[0]) * dx + (q[1] - a[1]) * dy) / l2)) : 0
                    let ex = a[0] + t * dx - q[0], ey = a[1] + t * dy - q[1], dd = ex * ex + ey * ey
                    if dd > md { md = dd; mi = i }
                }
            }
            if mi > -1, md > tol * tol {
                behalten[mi] = true
                stapel.append((s, mi))
                stapel.append((mi, e))
            }
        }
        return p.indices.filter { behalten[$0] }.map { p[$0] }
    }
}
