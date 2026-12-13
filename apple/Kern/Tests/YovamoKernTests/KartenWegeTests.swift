import Testing
@testable import YovamoKern

@Suite("Karten-Wege")
struct KartenWegeTests {
    func reise(_ legMode: String = "{}") throws -> Reise {
        try Reise(id: "t", jsonText: """
        {"name":"T","start":"2026-12-10","end":"2026-12-11",
         "places":{"a":{"n":"A","la":52.5,"lo":13.4},"b":{"n":"B","la":52.505,"lo":13.4},"c":{"n":"C","la":52.9,"lo":13.4},"p":{"n":"Mittag","k":"slot"}},
         "order":{"2026-12-10":["a","p","b","c"]},"legMode":\(legMode)}
        """)
    }

    @Test func vorschlagNachEntfernung() throws {
        let w = try reise().kartenWege(tag: "2026-12-10", beobachter: false)
        #expect(w.map(\.nach.id) == ["b", "c"])      // Platzhalter ohne Lage übersprungen
        #expect(w[0].art == .fuss)                     // ~550 m
        #expect(w[1].art == .auto)                     // ~44 km
        #expect(w.allSatisfy { !$0.gespeichert })
    }

    @Test func gespeicherteArt() throws {
        let w = try reise(#"{"2026-12-10|>b":"bike"}"#).kartenWege(tag: "2026-12-10", beobachter: false)
        #expect(w[0].art == .rad && w[0].gespeichert)
    }

    @Test func beobachterOhneWege() throws {
        #expect(try reise().kartenWege(tag: "2026-12-10", beobachter: true).isEmpty)
    }
}
