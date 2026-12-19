import Testing
@testable import Yovamo

/// Orte-Ebene (Cafés, Lokale & Sehenswertes) flüssig (18.12.2026): MapLibre Native zeichnet je Sortwert und Kachel
/// einen eigenen Aufruf – der Sortwert darf daher nur wenige Stufen haben, die Reihenfolge wie Web bleibt.
@Suite("Karte: Orte-Ebene flüssig")
struct OrteEbeneTests {
    @Test func wenigeSortwerte() {
        var werte = Set<Int>()
        for rang in ([nil] as [Int?]) + (1...250).map({ Optional($0) }) {
            for g in OrteEbene.gruppen.map({ $0.0 }) {
                for unter in [nil, "place_of_worship", "bakery"] { werte.insert(OrteEbene.sortWert(rang: rang, gruppe: g, unter: unter)) }
            }
        }
        #expect(werte.count <= 12, "zu viele Sortwerte: \(werte.count) → je Wert ein Zeichenaufruf je Kachel")
    }

    @Test func vorrangWieWeb() {
        // Sehenswertes vor übrigen Orten gleichen Rangs, Kirchen zuletzt, wichtiger Rang vor unwichtigem
        #expect(OrteEbene.sortWert(rang: 3, gruppe: "sight", unter: nil) < OrteEbene.sortWert(rang: 3, gruppe: "cafe", unter: nil))
        #expect(OrteEbene.sortWert(rang: 80, gruppe: "cafe", unter: nil) < OrteEbene.sortWert(rang: 1, gruppe: "sight", unter: "place_of_worship"))
        #expect(OrteEbene.sortWert(rang: 2, gruppe: "essen", unter: nil) < OrteEbene.sortWert(rang: 60, gruppe: "essen", unter: nil))
        #expect(OrteEbene.sortWert(rang: nil, gruppe: "park", unter: nil) == OrteEbene.sortWert(rang: 99, gruppe: "park", unter: nil))
    }

    @Test func ausdruckOhneRohenRang() {
        // Der rohe rank darf nicht direkt in die Summe (das waren 100+ Werte); nur über die Stufen
        let a = OrteEbene.sortAusdruck
        #expect((a.first as? String) == "+")
        #expect(((a[1] as? [Any])?.first as? String) == "step")
    }
}
