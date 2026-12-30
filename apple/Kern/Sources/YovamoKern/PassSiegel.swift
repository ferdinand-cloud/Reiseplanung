import Foundation

// Zuständig: Thread „Reisepass Pass-Leiste“ (neue Kern-Datei, apple/ZUSTAENDIGKEIT.md).
/// Ein Siegel im Reisepass mit Weltkugel (Web `ppTrips` in 09q-reisepass-kugel.js, Ferdinand 21.12.2026 Runde 2 Variante 3):
/// je begonnene eigene Reise mit Lage ein Siegel, Ort = erstes Ziel, Zeit = Start bzw. ungefähre Zeit, neueste zuerst.
public struct PassSiegel: Sendable, Equatable, Identifiable, Hashable {
    public let reise: String
    public let ort: String
    public let breite: Double
    public let laenge: Double
    /// Ländercode oder leer (unbekannt)
    public let cc: String
    /// Sortier- und Zeitschlüssel (`JJJJ-MM-TT`, `JJJJ-MM` oder `JJJJ`)
    public let zeit: String
    public var id: String { reise }
    /// „Sep 2026“ wie `pfMonY`
    public var monatJahr: String { PassSiegel.monatJahr(zeit) }

    public init(reise: String, ort: String, breite: Double, laenge: Double, cc: String, zeit: String) {
        self.reise = reise; self.ort = ort; self.breite = breite; self.laenge = laenge; self.cc = cc; self.zeit = zeit
    }

    public struct Stelle: Sendable {
        public let reise: String, name: String, breite: Double, laenge: Double
        public init(reise: String, name: String, breite: Double, laenge: Double) { self.reise = reise; self.name = name; self.breite = breite; self.laenge = laenge }
    }

    /// Siegel aus den Zielen vergangener Reisen (je Reise das erste Ziel), neueste zuerst, bei gleicher Zeit nach Ort
    public static func aus(_ staedte: [Stelle], zeitJe: [String: String], land: (Double, Double) -> String?) -> [PassSiegel] {
        var gesehen = Set<String>(), out: [PassSiegel] = []
        for s in staedte where !gesehen.contains(s.reise) {
            gesehen.insert(s.reise)
            out.append(PassSiegel(reise: s.reise, ort: s.name, breite: s.breite, laenge: s.laenge, cc: land(s.breite, s.laenge) ?? "", zeit: zeitJe[s.reise] ?? ""))
        }
        return out.sorted { a, b in a.zeit != b.zeit ? a.zeit > b.zeit : a.ort.localizedCompare(b.ort) == .orderedAscending }
    }

    /// Zahl verschiedener Länder
    public static func laender(_ l: [PassSiegel]) -> Int { Set(l.map(\.cc).filter { !$0.isEmpty }).count }

    static let monate = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
    public static func monatJahr(_ zeit: String) -> String {
        let t = zeit.split(separator: "-")
        guard let j = t.first, j.count == 4, Int(j) != nil else { return "" }
        guard t.count > 1, let m = Int(t[1]), (1...12).contains(m) else { return String(j) }
        let n = monate[m - 1]
        return (n.count > 4 ? String(n.prefix(3)) : n) + " " + j
    }

    /// Drehung der Kugel, damit eine Stelle vorn liegt: Länge nach vorn, Breite gekappt (Pole nie ganz vorn)
    public static func drehung(breite: Double, laenge: Double, kappe: Double = 60) -> (laenge: Double, breite: Double) {
        (laenge, max(-kappe, min(kappe, breite)))
    }

    /// Kürzester Weg zwischen zwei Längen (Ergebnis in −180…180)
    public static func kuerzester(von a: Double, nach b: Double) -> Double {
        ((b - a).truncatingRemainder(dividingBy: 360) + 540).truncatingRemainder(dividingBy: 360) - 180
    }
}

extension LaenderKarte {
    /// Äußere Ränder je Land auf der Einheitskugel (für die Kugel im Reisepass: bereiste Länder eingefärbt)
    public func kugelJeLand() -> [(cc: String, ringe: [[SIMD3<Double>]])] {
        laender.map { l in (cc: l.cc, ringe: l.polygone.compactMap(\.first).map { ring in ring.map { Self.kugelPunkt(breite: $0.y, laenge: $0.x) } }) }
    }
}
