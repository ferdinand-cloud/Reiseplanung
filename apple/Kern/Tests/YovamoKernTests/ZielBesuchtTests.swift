import Testing
import Foundation
@testable import YovamoKern

@Suite("Ziel besucht auf Reisen")
struct ZielBesuchtTests {
    static let ziel = #"""
    {"id":"z1","name":"Lissabon","ziel":1,"orte":[{"id":"g","n":"Lissabon","la":38.72,"lo":-9.14,"r":30000}],
     "places":{"a":{"id":"a","n":"Time Out Market","la":38.7069,"lo":-9.1458},"b":{"id":"b","n":"Oceanário","la":38.7635,"lo":-9.0937}}}
    """#
    static let reise = #"""
    {"id":"t1","name":"Portugal","start":"2025-05-01","end":"2025-05-05",
     "places":{"p1":{"id":"p1","n":"Time Out Market","la":38.70691,"lo":-9.14581},
               "p2":{"id":"p2","n":"Belém Tower","la":38.6916,"lo":-9.2160},
               "p3":{"id":"p3","n":"Hotel X","c":"hotel","la":38.71,"lo":-9.14},
               "p4":{"id":"p4","n":"Porto Ribeira","la":41.14,"lo":-8.61},
               "p5":{"id":"p5","n":"Oceanário","la":38.7635,"lo":-9.0937},
               "v5":{"id":"v5","n":"Oceanário","of":"p5","la":38.7635,"lo":-9.0937}},
     "done":{"p1":true,"p2":true,"p3":true,"p4":true,"v5":true},
     "rateU":{"me":{"p2":1}}}
    """#

    @Test func liste() throws {
        let z = try Reise(id: "z1", jsonText: Self.ziel)
        let t = try Reise(id: "t1", jsonText: Self.reise)
        let l = ZielBesucht.liste(ziel: z, reisen: [(t, "me")], ich: "me")
        let ids = l.map(\.ort.id).sorted()
        // Hotel und Porto (außerhalb) fehlen; p5 zählt über den weiteren Besuch v5
        #expect(ids == ["p1", "p2", "p5"])
        let p1 = l.first { $0.ort.id == "p1" }
        #expect(p1?.zielOrt == "a")
        let p2 = l.first { $0.ort.id == "p2" }
        #expect(p2?.bewertung == 1)
        #expect(p2?.zielOrt == nil)
        #expect(l.first { $0.ort.id == "p5" }?.zielOrt == "b")
    }
}

@Suite("Ziel bearbeiten")
struct ZielBearbeitenTests {
    @Test func nameUndGebiete() throws {
        let roh = try JSONWert(jsonText: ZielBesuchtTests.ziel)
        let g: JSONWert = .objekt(["id": .text("g2"), "n": .text("Sintra"), "la": .zahl(38.8), "lo": .zahl(-9.39), "r": .zahl(15000)])
        let neu = ReiseAenderung.gemerkt(.zielBearbeiten(name: "  Lissabon & Sintra ", gebiete: [g])).anwenden(auf: roh)
        #expect(neu["name"]?.text == "Lissabon & Sintra")
        #expect(neu["orte"]?.liste?.count == 1)
        #expect(neu["orte"]?.liste?.first?["n"]?.text == "Sintra")
        // leerer Name und keine Gebiete ändern nichts
        let gleich = ReiseAenderung.gemerkt(.zielBearbeiten(name: " ", gebiete: [])).anwenden(auf: roh)
        #expect(gleich["name"]?.text == "Lissabon")
        #expect(gleich["orte"]?.liste?.count == 1)
    }
}
