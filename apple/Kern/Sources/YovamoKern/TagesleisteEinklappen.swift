import Foundation

/// Rechnung zum Einklappen der kleinen Tagesleiste auf der Karte (Ferdinand 20.12.2026, Entwurf C „Punktlinie“;
/// Web 24-karte-v1.js: KVSW/kvMiniSet). Die App (Karte/TagesLinieEinklappen.swift) misst den Finger, hier steht nur die Logik.
public enum TagesleisteEinklappen {
    /// Zählt die Bewegung als Wischen quer? Senkrechtes Ziehen (Rollen der Linie) tut nichts.
    public static func quer(dx: Double, dy: Double) -> Bool {
        abs(dx) >= 8 && abs(dx) >= abs(dy) * 1.2
    }

    /// Verschiebung der Leiste unter dem Finger: in Klapprichtung 1:1 (begrenzt), dagegen nur ein Hauch Gummiband.
    public static func versatz(dx: Double, eingeklappt: Bool) -> Double {
        if eingeklappt { return max(-4, min(dx, 26)) }
        return dx > 0 ? min(6, dx * 0.25) : max(dx, -64)
    }

    /// Deckkraft der ausgeklappten Leiste beim Wegwischen (wird blasser, nie unsichtbar)
    public static func deckkraft(versatz: Double) -> Double {
        max(0.2, 1 + min(0, versatz) / 70)
    }

    /// Wechselt der Zustand beim Loslassen? Ausgeklappt: 22 pt nach links oder Schwung; eingeklappt: 16 pt nach rechts oder Schwung.
    /// `schwung` = vorhergesagtes Ende der Bewegung (SwiftUI predictedEndTranslation).
    public static func wechselt(dx: Double, schwung: Double, eingeklappt: Bool) -> Bool {
        eingeklappt ? (dx > 16 || schwung > 70) : (dx < -22 || schwung < -90)
    }

    /// Art eines Punkts der Punktlinie
    public enum Punkt: Equatable, Sendable { case offen, erledigt, naechster, platzhalter }

    /// Ein Punkt je Stopp in Tagesreihenfolge. `naechster` = ID des nächsten offenen Stopps (nur heute), sonst nil.
    public static func punkte(ids: [String], erledigt: Set<String>, platzhalter: Set<String>, naechster: String?, hoechstens: Int = 24) -> [Punkt] {
        ids.prefix(max(0, hoechstens)).map { id in
            if platzhalter.contains(id) { return .platzhalter }
            if erledigt.contains(id) { return .erledigt }
            return id == naechster ? .naechster : .offen
        }
    }
}
