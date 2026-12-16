import Foundation
import YovamoKern

/// „Dort weiter, wo ich aufgehört habe“ (Web 19b-willkommen.js · lstSave/lstRestore, `rp-last`):
/// Beim Verlassen merkt sich die App Reiter, Reise, Tag, Welt und Kartenausschnitt im Gerät.
/// Beim Öffnen nach kurzer Pause (unter 5 Std., `StartLage.pause`) kommt diese Lage zurück,
/// auch wenn iOS die App inzwischen beendet hat. Nach langer Pause wählt die Startseite (StartModell).
nonisolated struct LetzteLage: Codable, Equatable, Sendable {
    nonisolated struct Kamera: Codable, Equatable, Sendable {
        var breite: Double
        var laenge: Double
        var zoom: Double
        var richtung: Double
        var neigung: Double
    }

    /// Zeitpunkt in ms (wie Web `at`)
    var at: Double
    var reiter: String?
    var reise: String?
    /// Schlüssel des Tages, nil = alle Tage
    var tag: String?
    var welt = false
    var kamera: Kamera?
    /// Offener Kartenbereich (suche/gemerkt/plan), hoch = große Höhe; offene Ortskarte (Ort-ID) – Web mapSnap
    var bereich: String?
    var hoch: Bool?
    var ort: String?

    private static let schluessel = "rp-last"

    static func lesen() -> LetzteLage? {
        guard let d = UserDefaults.standard.data(forKey: schluessel),
              let l = try? JSONDecoder().decode(LetzteLage.self, from: d) else { return nil }
        let jetzt = Date().timeIntervalSince1970 * 1000
        return StartLage.nachPause(verlassen: l.at, jetzt: jetzt) ? nil : l
    }

    /// Teil der Lage ändern (Reiter von den Hauptseiten, der Rest von der Karte) und Zeit setzen
    static func merken(_ aendern: (inout LetzteLage) -> Void) {
        var l = (UserDefaults.standard.data(forKey: schluessel)).flatMap { try? JSONDecoder().decode(LetzteLage.self, from: $0) }
            ?? LetzteLage(at: 0)
        aendern(&l)
        l.at = Date().timeIntervalSince1970 * 1000
        if let d = try? JSONEncoder().encode(l) { UserDefaults.standard.set(d, forKey: schluessel) }
    }
}
