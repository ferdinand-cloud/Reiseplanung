import Foundation
import Testing
@testable import YovamoKern

/// ReiseIndex liefert dasselbe wie die Reise selbst, nur einmal berechnet (Karte schneller, 16.12.2026)
@Suite("ReiseIndex")
struct ReiseIndexTests {
    @Test func gleichWieReise() throws {
        let r = Reise(id: "t", roh: try GemerktTests.reise())
        let ix = ReiseIndex(r)
        #expect(ix.tage == r.tage)
        #expect(ix.orte == r.orte)
        for t in r.tage {
            #expect(ix.stopps(t.schluessel) == r.stopps(t.schluessel))
            #expect(ix.tagNach[t.schluessel] == t)
        }
        for id in r.orte.keys {
            #expect(ix.erledigt(id) == r.erledigt(id))
            #expect(ix.tag(von: id) == r.tag(von: id))
        }
        #expect(ix.erledigt("p1"))
        #expect(ix.tag(von: "p1") == "2026-05-01")
        #expect(ix.tag(von: "w1") == nil)
    }

    @Test func ersterTagGewinnt() throws {
        let r = try Reise(id: "t", jsonText: #"""
        {"start":"2026-05-01","end":"2026-05-02","places":{"a":{"n":"A"}},
         "order":{"2026-05-01":["a"],"2026-05-02":["a"]},"done":{"a":false}}
        """#)
        let ix = ReiseIndex(r)
        #expect(ix.tag(von: "a") == "2026-05-01")
        #expect(ix.tag(von: "a") == r.tag(von: "a"))
        #expect(!ix.erledigt("a"))
    }
}
