import Foundation

/// Chat: Tastatur geht auf → der Verlauf bleibt an der Eingabe „hängen“ (Ferdinand 25.12.2026: „teilweise, wenn man auf die
/// Tastatur geht, sieht man nicht die neusten Nachrichten, sondern ist etwas weiter oben“).
///
/// Ursache: Die Eingabe sitzt in `safeAreaBar`. Mit der Tastatur wächst nur der untere Rand des Verlaufs (`contentInsets.bottom`),
/// die Größe der Scroll-Fläche bleibt gleich. `defaultScrollAnchor(.bottom)` hält das Ende bei Größenänderungen von Inhalt
/// oder Fläche, ein wachsender Rand gehört nicht sicher dazu: bleibt die Stelle (`contentOffset`) stehen, liegen die
/// neuesten Nachrichten um die Tastaturhöhe unter Eingabe und Tastatur. Das traf vor allem lange Verläufe (LazyVStack schätzt
/// Höhen, das Ende liegt dann oft ein paar Punkte daneben) und Chats, die an „Neue Nachrichten“ geöffnet wurden.
///
/// Regel (wie WhatsApp/iMessage): Was direkt über der Eingabe stand, steht nach dem Öffnen der Tastatur wieder direkt über
/// ihr – der Verlauf fährt um den Zuwachs mit hoch. Stand er (fast) am Ende (Rest bis `nahAmEnde`), geht er ganz ans Ende,
/// damit die neueste Nachricht sicher sichtbar ist. Nie zurück nach unten, nie über das Ende hinaus.
public enum ChatTastaturAnker {
    /// Abstand vom Ende, der noch als „unten“ gilt (pt): gut eine kurze Blase, wie die Schwelle des Knopfs „Nach unten“
    public static let nahAmEnde: Double = 120
    /// Kleinster Zuwachs des unteren Rands, der als Tastatur zählt (mehrzeilige Eingabe wächst je Zeile ~20 pt)
    public static let tastaturAb: Double = 40

    /// Neue Stelle (contentOffset.y) oder nil, wenn nichts zu tun ist.
    /// - y: aktuelle Stelle, ende: Stelle ganz unten mit dem NEUEN Rand
    /// - restVorher: Abstand zum Ende vor dem Zuwachs (mit dem alten Rand), zuwachs: wie viel der untere Rand gewachsen ist
    public static func ziel(y: Double, ende: Double, restVorher: Double, zuwachs: Double) -> Double? {
        guard zuwachs >= tastaturAb else { return nil }
        let rest = restVorher <= nahAmEnde ? 0 : restVorher
        let z = min(ende, ende - rest)
        return z - y > 0.5 ? z : nil
    }
}
