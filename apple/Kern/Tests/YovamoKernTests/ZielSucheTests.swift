import Testing
import Foundation
@testable import YovamoKern

@Suite("Ziele in der Suche")
struct ZielSucheTests {
    static let ziel = #"""
    {"id":"z1","name":"Lissabon","ziel":1,"orte":[{"id":"g","n":"Lissabon","la":38.72,"lo":-9.14,"r":30000}],
     "places":{"a":{"id":"a","n":"Time Out Market","c":"food","la":38.7069,"lo":-9.1458},
               "b":{"id":"b","n":"Oceanário","note":"Pinguine ansehen","la":38.7635,"lo":-9.0937},
               "v":{"id":"v","n":"Time Out Market","of":"a","la":38.7069,"lo":-9.1458}}}
    """#
    static let alt = #"{"id":"z2","name":"Lissabon alt","ziel":1,"arch":1,"places":{"x":{"id":"x","n":"Market Hall"}}}"#

    @Test func zieleNachName() throws {
        let z = try Reise(id: "z1", jsonText: Self.ziel)
        let a = try Reise(id: "z2", jsonText: Self.alt)
        #expect(ZielSuche.ziele([z, a], "lissa").map(\.id) == ["z1"])
        #expect(ZielSuche.ziele([z, a], "porto").isEmpty)
    }

    @Test func orteNachNameNotizKategorie() throws {
        let z = try Reise(id: "z1", jsonText: Self.ziel)
        let a = try Reise(id: "z2", jsonText: Self.alt)
        // „market“: nur a (v ist weiterer Besuch, z2 gelöscht)
        #expect(ZielSuche.orte([z, a], "market").map(\.id) == ["z1/a"])
        #expect(ZielSuche.orte([z], "oceanario").map(\.ort.id) == ["b"])
        #expect(ZielSuche.orte([z], "pinguine").map(\.ort.id) == ["b"])
        #expect(ZielSuche.orte([z], "essen", kategorieNamen: ["food": "Essen"]).map(\.ort.id) == ["a"])
        #expect(ZielSuche.orte([z], "market").first?.zielName == "Lissabon")
    }
}
