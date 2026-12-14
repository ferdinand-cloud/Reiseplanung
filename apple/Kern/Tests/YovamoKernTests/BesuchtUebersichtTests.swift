import Foundation
import Testing
@testable import YovamoKern

@Suite("Liste „Besucht“ wie renderList")
struct BesuchtUebersichtTests {
    let reise: Reise = try! Reise(id: "t1", jsonText: #"""
    {"name":"Test","start":"2026-12-01","end":"2026-12-02",
     "places":{"a":{"n":"Café A","c":"cafe"},"b":{"n":"Museum B","c":"kultur"},"h":{"n":"Hotel","k":"hotel"},"x":{"n":"Ohne Tag"}},
     "order":{"2026-12-01":["a","h"],"2026-12-02":["b"]},
     "done":{"a":true,"h":true,"b":true},
     "rateU":{"me":{"a":2}},
     "journal":{"2026-12-02":{"hl":"Museum B"}},
     "photos":{"a":["f1","f2"],"x":["f3"]}}
    """#)

    @Test func besuchtOhneUnterkunft() {
        let u = BesuchtUebersicht(reise, ich: "me", besitzer: "me")
        #expect(u.besucht.map(\.ort) == ["a", "b"])
        #expect(u.unbewertet.map(\.ort) == ["b"])
        #expect(u.beste.map(\.ort) == ["a"])
        #expect(u.bewertung("a") == 2)
    }

    @Test func highlightsUndFotos() {
        let u = BesuchtUebersicht(reise, ich: "me", besitzer: "me")
        #expect(u.highlights == [.init(name: "Museum B", ort: "b", tag: "2026-12-02")])
        #expect(u.fotos.map(\.foto) == ["f1", "f2", "f3"])
        #expect(u.fotos.last?.tag == nil)
        #expect(u.anzahl(.highlights) == 2)
        #expect(u.anzahl(.fotos) == 3)
        #expect(u.highlightOrte == ["a", "b"])
        let ohne = BesuchtUebersicht(reise, ich: "me", besitzer: "me", mitFremdenFotos: false)
        #expect(ohne.fotos.count == 2)
    }
}
