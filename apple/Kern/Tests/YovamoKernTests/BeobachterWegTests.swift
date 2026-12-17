import Testing
@testable import YovamoKern

@Suite("Bisheriger Weg für Beobachter wie obsWayPts")
struct BeobachterWegTests {
    func reise() throws -> Reise {
        try Reise(id: "t", jsonText: """
        {"name":"T","start":"2026-12-10","end":"2026-12-12",
         "places":{"a":{"n":"A","la":52.5,"lo":13.4},"b":{"n":"B","la":52.505,"lo":13.4},"c":{"n":"C","la":52.9,"lo":13.4},
                   "d":{"n":"D","la":52.51,"lo":13.41},"p":{"n":"Mittag","k":"slot"}},
         "order":{"2026-12-10":["a","p","b","c"],"2026-12-11":["d"]},
         "done":{"a":true},"photos":{"c":["ph1"]},"rateU":{"u1":{"d":"nice"}},
         "hotels":[{"n":"Hotel","la":52.52,"lo":13.42,"from":"2026-12-10","to":"2026-12-12"}]}
        """)
    }

    @Test func nurErlebtesMitUnterkunft() throws {
        let r = try reise()
        #expect(r.erlebt("a") && !r.erlebt("b") && r.erlebt("c") && r.erlebt("d"))
        // erster Tag: kein Start im Hotel (Anreise), b nicht erlebt, Ende im Hotel, weil vergangen
        let p = r.beobachterWegPunkte(tag: "2026-12-10", heute: "2026-12-11")
        #expect(p.count == 3)
        #expect(p.first == Lage(breite: 52.5, laenge: 13.4) && p.last == Lage(breite: 52.52, laenge: 13.42))
        // heute: Start im Hotel der Vornacht, ohne End-Unterkunft
        #expect(r.beobachterWegPunkte(tag: "2026-12-11", heute: "2026-12-11") == [Lage(breite: 52.52, laenge: 13.42), Lage(breite: 52.51, laenge: 13.41)])
        // Zukunft: nichts
        #expect(r.beobachterWegPunkte(tag: "2026-12-12", heute: "2026-12-11").isEmpty)
    }

    @Test func etappenZuFussOderStrasse() throws {
        let e = try reise().beobachterEtappen(tag: "2026-12-10", heute: "2026-12-11")
        #expect(e.count == 2)
        #expect(!e[0].zuFuss)          // a → c ~44 km
        #expect(!e[1].zuFuss)          // c → Hotel ~42 km
        let alle = try reise().beobachterEtappen(tag: nil, heute: "2026-12-11")
        #expect(alle.count == 3 && alle[2].zuFuss)   // Hotel → d ~1,3 km
    }
}
