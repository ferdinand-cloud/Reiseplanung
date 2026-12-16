import Foundation
import Testing
@testable import YovamoKern

/// „Passt zu“-Kärtchen wie Web `bestInsert`/`suggest`
@Suite("Gemerkt-Vorschläge")
struct GemerktVorschlaegeTests {
    static func reise(_ order: String) throws -> Reise {
        Reise(id: "t", roh: try JSONWert(jsonText: #"""
        {"id":"t","name":"L","start":"2026-05-01","end":"2026-05-02",
         "places":{"a":{"id":"a","n":"A","c":"sight","la":38.70,"lo":-9.14},
                   "b":{"id":"b","n":"B","c":"sight","la":38.72,"lo":-9.14},
                   "m":{"id":"m","n":"Mitte","c":"essen","la":38.71,"lo":-9.14},
                   "x":{"id":"x","n":"Ohne Lage","c":"bar"}},
         "order":{"2026-05-01":\#(order)}}
        """#))
    }

    @Test func umwegAnDerBestenStelle() throws {
        let r = try Self.reise(#"["a","b"]"#)
        let m = r.orte["m"]!
        // je 1,1 km zu A und B (tmin 18 Min.); dazwischen wären es 18 + 18 − 14 = 22 → am Anfang bzw. Ende am günstigsten
        #expect(r.umwegMinuten(m, tag: "2026-05-01") == 18)
        #expect(r.umwegMinuten(r.orte["x"]!, tag: "2026-05-01") == nil)
    }

    @Test func leererTagOhneUnterkunft() throws {
        let r = try Self.reise("[]")
        #expect(r.umwegMinuten(r.orte["m"]!, tag: "2026-05-01") == 0)
    }

    @Test func umwegAmEnde() throws {
        let r = try Self.reise(#"["a"]"#)
        // nur ein Stopp, keine Unterkunft: Weg A → B (2,2 km) = 8 + 2,2·1,3·2,2 ≈ 14 Min.
        #expect(r.umwegMinuten(r.orte["b"]!, tag: "2026-05-01") == 14)
    }

    @Test func essenZaehltMehrWennKeinsDa() throws {
        let r = try Self.reise(#"["a"]"#)
        #expect(r.vorschlagWert(r.orte["m"]!, abstand: 1000, tag: "2026-05-01") == 600)
        #expect(r.vorschlagWert(r.orte["b"]!, abstand: 1000, tag: "2026-05-01") == 1000)
    }
}
