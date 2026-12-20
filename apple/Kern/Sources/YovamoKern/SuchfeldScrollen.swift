import Foundation

/// Suchfeld oben auf der Suchseite (Ferdinand 20.12.2026): steht fest, lässt sich nicht mit der Seite herunterziehen.
/// Beim Scrollen der Treffer nach unten verschwindet es, beim Scrollen nach oben erscheint es sofort wieder –
/// egal wie weit unten man ist (wie Safaris Leisten, nicht erst ganz oben wie Apples `hidesSearchBarWhenScrolling`).
///
/// - `lage` = wie weit der Inhalt gescrollt ist (0 = ganz oben, negativ = oben überzogen).
/// - Nahe oben (innerhalb der Feldhöhe), beim Überziehen und mit offener Tastatur bleibt das Feld immer sichtbar.
/// - Umgeschaltet wird erst nach `schwelle` pt in einer Richtung, damit kleines Zittern des Fingers nichts auslöst.
/// - Unten überzogen (Zurückfedern am Ende) zählt nicht als „nach oben“: die Lage wird auf `ende` begrenzt.
public struct SuchfeldScrollen: Sendable, Equatable {
    public static let schwelle = 10.0

    public private(set) var sichtbar = true
    /// Lage, ab der die aktuelle Richtung gemessen wird (Wendepunkt)
    private var anker = 0.0
    private var letzte = 0.0

    public init() {}

    /// Neue Scroll-Lage melden. `ende` = größte Lage (Inhalt − sichtbare Höhe), `feldHoehe` = Zone oben, in der das Feld bleibt.
    public mutating func lage(_ roh: Double, ende: Double, feldHoehe: Double, fokus: Bool = false) {
        let y = min(roh, max(ende, 0))
        if fokus || y <= feldHoehe {
            sichtbar = true
            anker = y
            letzte = y
            return
        }
        let schritt = y - letzte
        guard schritt != 0 else { return }
        // Richtungswechsel: ab hier neu messen
        if (schritt > 0) != (letzte > anker) || letzte == anker { anker = letzte }
        if sichtbar, y - anker > Self.schwelle { sichtbar = false; anker = y }
        else if !sichtbar, anker - y > Self.schwelle { sichtbar = true; anker = y }
        letzte = y
    }
}
