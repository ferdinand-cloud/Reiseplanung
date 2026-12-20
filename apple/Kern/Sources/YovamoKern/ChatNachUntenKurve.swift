import Foundation

/// Bewegung des Knopfs „Nach unten“ im Chat (Ferdinand 20.12.2026: „nicht flüssig genug, in der Claude-App gut gelöst“).
/// EINE weiche Kurve von der aktuellen Stelle bis ans Ende, egal wie weit – kein Sprung vorab, kein Neuansatz am Ende.
///
/// - Kurve: Apples Standard-Zeitkurve (`CAMediaTimingFunction(.default)` = kubische Bézierkurve 0,25 · 0,1 · 0,25 · 1):
///   sanfter Start, früh zügig, langer weicher Auslauf.
/// - Dauer wächst leicht mit der Strecke (0,3 s für einen Bildschirm, höchstens 0,5 s), damit kurze Wege nicht träge
///   und lange nicht hektisch wirken.
/// - Lange Strecken (mehr als `sichtWeg` Bildschirme): die Bewegung zeigt nur `sichtWeg` Bildschirme Weg. Das erste Drittel
///   fährt ab der Startstelle, der Rest endet am (lebendigen) Ende; der Rest dazwischen wird **mitten in der
///   schnellsten Phase** übersprungen, wo das Auge keine Zeilen verfolgen kann. Vorher sprang der Verlauf schon vor der
///   Bewegung sichtbar um viele Bildschirme (ruckartig), dann begann erst das Gleiten.
/// - Das Ende wird in jedem Bild neu gelesen (LazyVStack schätzt Höhen und korrigiert sie unterwegs): die Kurve läuft
///   einfach zum neuen Ende weiter, ohne anzuhalten und neu anzusetzen.
public enum ChatNachUntenKurve {
    /// Sichtbarer Weg bei langen Strecken, in Bildschirmhöhen
    public static let sichtWeg = 3.0
    /// Anteil des sichtbaren Wegs, an dem der Rest übersprungen wird: dort ist die Kurve am schnellsten (bei t ≈ 0,2)
    public static let sprungBei = 0.33

    /// Dauer in Sekunden je Strecke (pt) und sichtbarer Höhe (pt)
    public static func dauer(strecke: Double, hoehe: Double) -> Double {
        guard hoehe > 0 else { return 0.3 }
        let b = min(abs(strecke) / hoehe, sichtWeg)
        return min(0.5, max(0.26, 0.22 + 0.08 * b))
    }

    /// Fortschritt 0…1 der Kurve zur Zeit t (0…1): kubische Bézierkurve mit P1 (0,25 | 0,1), P2 (0,25 | 1)
    public static func kurve(_ t: Double) -> Double {
        if t <= 0 { return 0 }
        if t >= 1 { return 1 }
        let x1 = 0.25, y1 = 0.1, x2 = 0.25, y2 = 1.0
        func bx(_ s: Double) -> Double { 3 * (1 - s) * (1 - s) * s * x1 + 3 * (1 - s) * s * s * x2 + s * s * s }
        func by(_ s: Double) -> Double { 3 * (1 - s) * (1 - s) * s * y1 + 3 * (1 - s) * s * s * y2 + s * s * s }
        func dx(_ s: Double) -> Double { 3 * (1 - s) * (1 - s) * x1 + 6 * (1 - s) * s * (x2 - x1) + 3 * s * s * (1 - x2) }
        // Newton, mit Halbieren als Rückfall (dx kann nahe 0 sein)
        var s = t
        for _ in 0..<8 {
            let f = bx(s) - t, d = dx(s)
            if abs(f) < 1e-7 { return by(s) }
            if abs(d) < 1e-6 { break }
            s -= f / d
        }
        var lo = 0.0, hi = 1.0
        s = t
        for _ in 0..<40 {
            let f = bx(s) - t
            if abs(f) < 1e-7 { break }
            if f > 0 { hi = s } else { lo = s }
            s = (lo + hi) / 2
        }
        return by(s)
    }

    /// Stelle (contentOffset.y) zur Zeit t (0…1) von `start` zum aktuellen `ende`, `hoehe` = sichtbare Höhe
    public static func stelle(start: Double, ende: Double, hoehe: Double, t: Double) -> Double {
        let p = kurve(t)
        if p >= 1 { return ende }
        let weg = ende - start, dir: Double = weg < 0 ? -1 : 1
        let sicht = sichtWeg * max(hoehe, 1)
        // kurze Strecke: direkt, Ziel lebt mit
        guard abs(weg) > sicht else { return start + weg * p }
        // lange Strecke: sichtbarer Weg `sicht`, Mitte übersprungen
        let v = sicht * p
        return v < sicht * sprungBei ? start + dir * v : ende - dir * (sicht - v)
    }
}
