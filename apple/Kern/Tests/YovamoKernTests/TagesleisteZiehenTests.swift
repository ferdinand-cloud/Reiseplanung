import Foundation
import Testing
@testable import YovamoKern

/// Umsortieren in der Tagesleiste wie Web (kvDropHint/kvDropAt), Fehler 19.12.2026 (IMG_3520/3521)
@Suite("Tagesleiste ziehen")
struct TagesleisteZiehenTests {
    @Test func lueckeZaehltMittenOberhalb() {
        let m: [Double] = [20, 80, 140]
        #expect(TagesleisteZiehen.luecke(y: 0, mitten: m, bisher: nil) == 0)
        #expect(TagesleisteZiehen.luecke(y: 100, mitten: m, bisher: nil) == 2)
        #expect(TagesleisteZiehen.luecke(y: 500, mitten: m, bisher: nil) == 3)
    }

    @Test func ruhezoneHaeltLuecke() {
        let m: [Double] = [20, 80, 140]
        // knapp über die Mitte von 80 → bleibt bei 1
        #expect(TagesleisteZiehen.luecke(y: 85, mitten: m, bisher: 1) == 1)
        #expect(TagesleisteZiehen.luecke(y: 95, mitten: m, bisher: 1) == 2)
        // zurück knapp unter die Mitte → bleibt bei 2
        #expect(TagesleisteZiehen.luecke(y: 75, mitten: m, bisher: 2) == 2)
        #expect(TagesleisteZiehen.luecke(y: 65, mitten: m, bisher: 2) == 1)
    }

    @Test func folgeSetztInLuecke() {
        let ids = ["a", "b", "c", "d"]
        #expect(TagesleisteZiehen.folge(ids: ids, gezogen: "d", luecke: 0) == ["d", "a", "b", "c"])
        #expect(TagesleisteZiehen.folge(ids: ids, gezogen: "a", luecke: 3) == ["b", "c", "d", "a"])
        #expect(TagesleisteZiehen.folge(ids: ids, gezogen: "b", luecke: 2) == ["a", "c", "b", "d"])
        // gleiche Stelle = keine Änderung
        #expect(TagesleisteZiehen.folge(ids: ids, gezogen: "b", luecke: 1) == nil)
    }

    @Test func einsetzenBehaeltVersteckteEintraege() {
        // Unterkunft „h“ steht in order, aber nicht in der Leiste
        let order = ["h", "a", "b", "c"]
        #expect(TagesleisteZiehen.einsetzen(order: order, gezogen: "c", folge: ["c", "a", "b"]) == ["h", "c", "a", "b"])
        #expect(TagesleisteZiehen.einsetzen(order: order, gezogen: "a", folge: ["b", "c", "a"]) == ["h", "b", "c", "a"])
        #expect(TagesleisteZiehen.einsetzen(order: order, gezogen: "a", folge: ["a", "b", "c"]) == nil)
        #expect(TagesleisteZiehen.einsetzen(order: order, gezogen: "x", folge: ["x"]) == nil)
    }

    @Test func nummerZaehltPlatzhalterNicht() {
        // Bellagio, Fountains, Gloria, El Pollo, Mittagessen (Platzhalter), Subway, Little Italy, Hill Street – gehoben: Grand Central (Platz 7)
        let g: [Bool] = [true, true, true, true, false, true, true, true]
        #expect(TagesleisteZiehen.nummer(luecke: 7, gezaehlt: g) == 7)
        #expect(TagesleisteZiehen.nummer(luecke: 8, gezaehlt: g) == 8)
        #expect(TagesleisteZiehen.nummer(luecke: 0, gezaehlt: g) == 1)
        #expect(TagesleisteZiehen.nummer(luecke: 5, gezaehlt: g) == 5)
    }
}
