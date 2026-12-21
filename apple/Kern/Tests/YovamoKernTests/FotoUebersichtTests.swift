import Foundation
import Testing
@testable import YovamoKern

@Suite("Fotoübersicht der Reise")
struct FotoUebersichtTests {
    /// Zwei Tage; die Brücke wird an beiden Tagen besucht (b = Besuch von a), Pizza ist „Must Have“, ein Ort ohne Tag
    static func reise() throws -> Reise {
        try Reise(id: "t", jsonText: #"""
        {"start":"2026-10-21","end":"2026-10-23",
         "places":{"a":{"id":"a","n":"Brooklyn Bridge","c":"sight"},
                   "b":{"id":"b","n":"Brooklyn Bridge","c":"sight","of":"a"},
                   "p":{"id":"p","n":"Joe's Pizza","c":"essen"},
                   "x":{"id":"x","n":"Ohne Tag","c":"sight"},
                   "leer":{"id":"leer","n":"Leer","c":"sight"}},
         "order":{"2026-10-21":["a","p","leer","weg"],"2026-10-22":["b"]},
         "photos":{"a":["f1","f2"],"b":["f3","f1"],"p":["f4"],"x":["f5"],"weg":["f9"]},
         "rating":{"p":2}}
        """#)
    }

    @Test func alleInReihenfolgeDerTageOhneDoppelte() throws {
        let u = FotoUebersicht(reise: try Self.reise())
        #expect(u.alle == ["f1", "f2", "f4", "f3", "f5"])
    }

    @Test func tageNurMitFotos() throws {
        let u = FotoUebersicht(reise: try Self.reise())
        #expect(u.tage.map(\.tag.nummer) == [1, 2])
        #expect(u.tage.map(\.fotos) == [["f1", "f2", "f4"], ["f3"]])
    }

    @Test func orteFassenBesucheZusammenMeisteZuerst() throws {
        let u = FotoUebersicht(reise: try Self.reise())
        #expect(u.orte.map(\.ort) == ["a", "p", "x"])
        #expect(u.orte[0].fotos == ["f1", "f2", "f3"])
        #expect(u.orte[0].name == "Brooklyn Bridge")
    }

    @Test func highlightsAusGutBewertetenOrten() throws {
        let u = FotoUebersicht(reise: try Self.reise())
        #expect(u.highlights == ["f4"])
    }

    @Test func ohneFotosLeer() throws {
        let u = FotoUebersicht(reise: try Reise(id: "t", jsonText: #"{"start":"2026-10-21","end":"2026-10-22","places":{}}"#))
        #expect(u.alle.isEmpty && u.tage.isEmpty && u.orte.isEmpty && u.highlights.isEmpty)
    }

    @Test func anzahlText() {
        #expect(FotoUebersicht.anzahl(1) == "1 Foto")
        #expect(FotoUebersicht.anzahl(183) == "183 Fotos")
    }
}
