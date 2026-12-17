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

/// Messung (kein Bestehen/Scheitern nach Zeit): große Reise 21 Tage × 300 Orte, alter Weg vs. ReiseIndex.
/// Ergebnis steht im Protokoll der Action („Messung ReiseIndex“), Grundlage der Auswertung Karte 16.12.2026.
@Suite("ReiseIndex Messung")
struct ReiseIndexMessung {
    static func grosseReise() throws -> Reise {
        var places: [String] = [], order: [String] = [], done: [String] = []
        for i in 0..<300 {
            places.append(#""p\#(i)":{"n":"Ort \#(i)","c":"sight","la":\#(40 + Double(i) / 1000),"lo":\#(-74 + Double(i) / 1000)}"#)
            if i % 3 == 0 { done.append(#""p\#(i)":true"#) }
        }
        for d in 1...21 {
            let ids = (0..<10).map { #""p\#((d - 1) * 10 + $0)""# }.joined(separator: ",")
            order.append(#""2026-05-\#(String(format: "%02d", d))":[\#(ids)]"#)
        }
        return try Reise(id: "gross", jsonText: #"{"start":"2026-05-01","end":"2026-05-21","places":{\#(places.joined(separator: ","))},"order":{\#(order.joined(separator: ","))},"done":{\#(done.joined(separator: ","))}}"#)
    }

    /// wie KarteSeite.inhalt (Stopps aller Tage + übrige Orte mit Tag), alter Weg
    static func alt(_ r: Reise) -> Int {
        var n = 0, gesehen = Set<String>()
        for t in r.tage { for o in r.stopps(t.schluessel) where gesehen.insert(o.id).inserted { n += r.erledigt(o.id) ? 2 : 1 } }
        for o in r.orte.values where !gesehen.contains(o.id) {
            if let t = r.tag(von: o.id), r.tage.first(where: { $0.schluessel == t }) != nil { n += 1 }
        }
        return n
    }

    static func neu(_ r: Reise) -> Int {
        let ix = ReiseIndex(r)
        var n = 0, gesehen = Set<String>()
        for t in ix.tage { for o in ix.stopps(t.schluessel) where gesehen.insert(o.id).inserted { n += ix.erledigt(o.id) ? 2 : 1 } }
        for o in ix.orte.values where !gesehen.contains(o.id) {
            if let t = ix.tag(von: o.id), ix.tagNach[t] != nil { n += 1 }
        }
        return n
    }

    @Test func altGegenNeu() throws {
        let r = try Self.grosseReise()
        #expect(Self.alt(r) == Self.neu(r))
        let uhr = ContinuousClock()
        let runden = 20
        let a = uhr.measure { for _ in 0..<runden { _ = Self.alt(r) } }
        let b = uhr.measure { for _ in 0..<runden { _ = Self.neu(r) } }
        func ms(_ d: Duration) -> Double { Double(d.components.seconds) * 1000 + Double(d.components.attoseconds) / 1e15 }
        print("Messung ReiseIndex (21 Tage, 300 Orte, je Durchlauf): alt \(String(format: "%.2f", ms(a) / Double(runden))) ms · neu \(String(format: "%.2f", ms(b) / Double(runden))) ms")
        #expect(ms(b) <= ms(a))
    }
}
