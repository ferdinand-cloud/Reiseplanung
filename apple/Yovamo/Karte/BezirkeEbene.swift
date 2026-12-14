import Foundation
import Observation
import UIKit
import MapLibre
import YovamoKern

/// Bezirke je Reiseziel (Kartenmenü „Bezirke“, Web 12-kartenebenen.js destNeed("nb")/nbFetch, Ebene nb-line in 10-karte.js).
/// Lädt einmal je Ziel über Overpass (öffentlicher Dienst, darum Zwischenspeicher im Gerät, 60 Tage wie Web) und zeichnet
/// die Grenzen fein gestrichelt unter den Beschriftungen.
@MainActor
@Observable
final class BezirkeModell {
    private(set) var stand: Bezirke.Stand?
    @ObservationIgnored private var laedtFuer: String?

    /// Zielpunkt der Reise (Mitte der Karte entscheidet, welches Ziel), Suchradius in Metern
    func laden(schluessel: String, la: Double, lo: Double, radius: Double = 10_000) {
        guard laedtFuer != schluessel else { return }
        laedtFuer = schluessel
        if let s = Self.gespeichert(schluessel), Date().timeIntervalSince1970 * 1000 - s.zeit < 60 * 864e5 {
            stand = s
            return
        }
        stand = nil
        Task {
            guard let s = await Self.holen(la: la, lo: lo, radius: radius), laedtFuer == schluessel else { return }
            stand = s
            Self.speichern(s, schluessel)
        }
    }

    private static func datei(_ k: String) -> URL? {
        let sauber = k.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "-" }.joined()
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("bezirke-\(sauber).json")
    }

    private static func gespeichert(_ k: String) -> Bezirke.Stand? {
        guard let u = datei(k), let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(Bezirke.Stand.self, from: d)
    }

    private static func speichern(_ s: Bezirke.Stand, _ k: String) {
        guard let u = datei(k), let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: u)
    }

    /// Abfrage mit Ersatzserver (Web ovq); abgebrochene Antworten gelten als Fehler
    nonisolated private static func abfrage(_ q: String) async -> JSONWert? {
        for s in Bezirke.server {
            guard let u = URL(string: s) else { continue }
            var r = URLRequest(url: u, timeoutInterval: 45)
            r.httpMethod = "POST"
            r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            var erlaubt = CharacterSet.alphanumerics
            erlaubt.insert(charactersIn: "-._~")
            r.httpBody = ("data=" + (q.addingPercentEncoding(withAllowedCharacters: erlaubt) ?? "")).data(using: .utf8)
            guard let antwort = try? await URLSession.shared.data(for: r), (antwort.1 as? HTTPURLResponse)?.statusCode == 200,
                  let d = Optional(antwort.0),
                  let t = String(data: d, encoding: .utf8), let j = try? JSONWert(jsonText: t) else { continue }
            if let rem = j["remark"]?.text, rem.range(of: "error|timed out|out of memory", options: [.regularExpression, .caseInsensitive]) != nil { continue }
            return j
        }
        return nil
    }

    nonisolated private static func holen(la: Double, lo: Double, radius: Double) async -> Bezirke.Stand? {
        guard let a = await abfrage(Bezirke.abfrageUmgebung(la, lo)) else { return nil }
        for c in Bezirke.kandidaten(a, la: la, lo: lo).prefix(3) {
            guard let b = await abfrage(Bezirke.abfrageUnter(c, la: la, lo: lo, radius: radius)) else { return nil }
            guard let ids = Bezirke.unterStufe(b, in: c) else { continue }
            guard let g = await abfrage(Bezirke.abfrageGeometrie(ids)) else { return nil }
            return Bezirke.Stand(zeit: Date().timeIntervalSince1970 * 1000, stadt: String(c.name.prefix(60)), bezirke: Bezirke.auswerten(g))
        }
        return Bezirke.Stand(zeit: Date().timeIntervalSince1970 * 1000, stadt: "", bezirke: [])
    }
}

/// Ebene auf der MapLibre-Karte
enum BezirkeEbene {
    static let quelle = "yv-bezirke"
    static let linie = "yv-bezirke-linie"

    /// Grenzen setzen bzw. aus-/einblenden; `unter` = Name der Ebene, unter der sie liegen (Beschriftungen)
    static func abgleichen(_ stil: MLNStyle, stand: Bezirke.Stand?, an: Bool, unter: String?) {
        if stil.source(withIdentifier: quelle) == nil {
            let q = MLNShapeSource(identifier: quelle, shape: nil, options: nil)
            stil.addSource(q)
            let l = MLNLineStyleLayer(identifier: linie, source: q)
            l.lineColor = NSExpression(forConstantValue: UIColor(red: 23 / 255, green: 33 / 255, blue: 44 / 255, alpha: 0.28))
            l.lineWidth = NSExpression(forConstantValue: 1.2)
            l.lineDashPattern = NSExpression(forConstantValue: [4, 3])
            if let u = unter, let n = stil.layer(withIdentifier: u) { stil.insertLayer(l, below: n) } else { stil.addLayer(l) }
        }
        guard let q = stil.source(withIdentifier: quelle) as? MLNShapeSource else { return }
        let fs: [[String: Any]] = (an ? stand?.bezirke ?? [] : []).map { b in
            ["type": "Feature", "properties": ["n": b.name],
             "geometry": ["type": "MultiPolygon", "coordinates": b.ringe.map { r in [r + (r.first.map { [$0] } ?? [])] }]]
        }
        let geo: [String: Any] = ["type": "FeatureCollection", "features": fs]
        if let d = try? JSONSerialization.data(withJSONObject: geo), let s = try? MLNShape(data: d, encoding: String.Encoding.utf8.rawValue) {
            q.shape = s
        }
        stil.layer(withIdentifier: linie)?.isVisible = an
    }
}
