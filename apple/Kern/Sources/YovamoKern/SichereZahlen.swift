import Foundation

// `Int(x)` und `Int64(x)` beenden die App, wenn x unendlich, keine Zahl oder zu groß ist. Zahlen aus Nachrichten, Reisen und fremden
// Diensten hat die App nicht in der Hand: eine einzige unsinnige Zahl in einer Chat-Nachricht ließe den Chat bei jedem Öffnen abstürzen
// (Analyse 31.12.2026). Darum Werte von außen immer hierüber wandeln.

extension Int {
    /// Wandeln ohne Absturz: keine Zahl → 0, zu groß → begrenzt (±2^53, genauer rechnet Double ohnehin nicht)
    public init(sicher x: Double) {
        self = x.isNaN ? 0 : Int(Swift.max(-9_007_199_254_740_992, Swift.min(9_007_199_254_740_992, x)))
    }
}

extension Int64 {
    public init(sicher x: Double) { self = Int64(Int(sicher: x)) }
}

extension JSONWert {
    /// Breiten- bzw. Längengrad, nur wenn gültig: MapLibre und MapKit beenden die App bei einer Lage außerhalb der Erde
    public var alsBreite: Double? { Lage.gueltig(zahl, bis: 90) }
    public var alsLaenge: Double? { Lage.gueltig(zahl, bis: 180) }
}

extension Lage {
    static func gueltig(_ x: Double?, bis grenze: Double) -> Double? { x.flatMap { $0.isFinite && abs($0) <= grenze ? $0 : nil } }
}

/// Kennung aus fremden Daten (Foto, Tondatei, Person, Reise): Firestore beendet die App bei `document("")` und bei `document("a/b")`
public enum Kennung {
    public static func gueltig(_ s: String) -> Bool { !s.isEmpty && s.utf8.count <= 1500 && !s.contains("/") }
    /// Kennung aus einem Feld, sonst nil
    static func aus(_ v: Any?) -> String? { (v as? String).flatMap { gueltig($0) ? $0 : nil } }
}
