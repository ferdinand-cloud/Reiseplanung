import Foundation

/// Offline-Karte einer Reise (Web 05-export-offline.js `offBox`/`offPlan`): Gebiet aus Unterkünften, Zielen und Orten mit Lage
/// plus etwas Rand, Zoomstufen 10 bis höchstens 16, solange es unter `hoechstens` Kacheln bleibt (Web OFFMAX 1500).
public struct OfflineGebiet: Equatable, Sendable {
    public let west: Double
    public let sued: Double
    public let ost: Double
    public let nord: Double
    /// höchste Zoomstufe des Pakets
    public let bisZoom: Int
    /// Zahl der Kacheln (Web `P0.n`)
    public let kacheln: Int

    public static let vonZoom = 10
    public static let hoechstens = 1500
    static let rand = 0.012

    public init?(punkte: [(Double, Double)], hoechstens: Int = OfflineGebiet.hoechstens) {
        guard !punkte.isEmpty else { return nil }
        var w = 180.0, s = 90.0, o = -180.0, n = -90.0
        for (la, lo) in punkte {
            w = min(w, lo); o = max(o, lo); s = min(s, la); n = max(n, la)
        }
        west = w - Self.rand; sued = s - Self.rand; ost = o + Self.rand; nord = n + Self.rand
        var summe = 0, z = Self.vonZoom - 1
        for zoom in Self.vonZoom...16 {
            let k = Self.anzahl(west: west, sued: sued, ost: ost, nord: nord, zoom: zoom)
            if zoom > 12 && summe + k > hoechstens { break }
            summe += k; z = zoom
        }
        bisZoom = z
        kacheln = summe
    }

    /// Kacheln einer Zoomstufe im Gebiet (Web `offRange`)
    static func anzahl(west: Double, sued: Double, ost: Double, nord: Double, zoom: Int) -> Int {
        let x0 = kachelX(west, zoom), x1 = kachelX(ost, zoom), y0 = kachelY(nord, zoom), y1 = kachelY(sued, zoom)
        return (x1 - x0 + 1) * (y1 - y0 + 1)
    }
    static func kachelX(_ lo: Double, _ z: Int) -> Int { Int(floor((lo + 180) / 360 * pow(2, Double(z)))) }
    static func kachelY(_ la: Double, _ z: Int) -> Int {
        let r = la * .pi / 180
        return Int(floor((1 - log(tan(r) + 1 / cos(r)) / .pi) / 2 * pow(2, Double(z))))
    }

    /// Ob ein Rechteck `[west, süd, ost, nord]` (Linienkarte index.json `bb`) das Gebiet berührt:
    /// diese Länder-Datei kommt mit in die Offline-Karte (ÖPNV-Linien und Haltestellen, Ferdinand 16.12.2026)
    public func schneidet(_ bb: [Double]) -> Bool {
        guard bb.count == 4 else { return false }
        return !(bb[0] > ost || bb[2] < west || bb[1] > nord || bb[3] < sued)
    }

    /// Geschätzte Größe wie Web: ca. 0,05 MB je Kachel, mindestens 1 MB
    public var megabyte: Int { max(1, Int((Double(kacheln) * 0.05).rounded())) }
}

public extension Reise {
    /// Gebiet der Offline-Karte: Unterkünfte, Ziele und alle Orte mit Lage (Web `offBox`); nil ohne Orte mit Adresse
    var offlineGebiet: OfflineGebiet? {
        var p: [(Double, Double)] = []
        for h in unterkuenfte { if let la = h.breite, let lo = h.laenge { p.append((la, lo)) } }
        for z in ziele { if let la = z.breite, let lo = z.laenge { p.append((la, lo)) } }
        for o in orte.values { if let la = o.breite, let lo = o.laenge { p.append((la, lo)) } }
        return OfflineGebiet(punkte: p)
    }
}
