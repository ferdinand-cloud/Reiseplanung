import Foundation
import Testing
@testable import YovamoKern

/// Reise-Rückblick wie die Web-App (tripStats, trcRange, trcFavs, trcHero, trsDayPhotos, trsSlides)
@Suite("Reise-Rückblick")
struct ReiseRueckblickTests {
    static func reise() throws -> Reise {
        Reise(id: "t", roh: try JSONWert(jsonText: #"""
        {"id":"t","name":"Lissabon","start":"2026-05-01","end":"2026-05-03",
         "orte":[{"id":"a","n":"Lissabon","from":"2026-05-01","to":"2026-05-03","la":38.72,"lo":-9.14}],
         "flights":[{"a":{"c":"BER","la":52.36,"lo":13.5},"b":{"c":"LIS","la":38.77,"lo":-9.13},"dd":"2026-05-01"}],
         "places":{"p1":{"id":"p1","n":"Belém","c":"sight","la":38.6916,"lo":-9.2160},
                   "p2":{"id":"p2","n":"Pastéis","c":"cafe","la":38.6975,"lo":-9.2065},
                   "p3":{"id":"p3","n":"Alfama","c":"sight","la":38.7114,"lo":-9.1300},
                   "v":{"id":"v","n":"Belém","of":"p1","la":38.6916,"lo":-9.2160}},
         "order":{"2026-05-01":["p1","p2"],"2026-05-02":["p3","v"]},
         "done":{"p1":true,"p2":true,"p3":true,"v":true},
         "photos":{"p1":["f1","f2"],"p2":["f3"],"p3":["f4"]},
         "rateU":{"u1":{"p2":1,"p3":2,"p1":3}},
         "journal":{"2026-05-01":{"text":"Schön","hl":"Pastéis"}},
         "privP":{"p3":1},"privPh":{"f2":1}}
        """#))
    }

    @Test func zahlen() throws {
        let z = ReiseZahlen(try Self.reise(), ich: "u1", besitzer: "u1")
        #expect(z.tage == 3)
        #expect(z.orte == 3)                 // Belém zählt einmal (weiterer Besuch)
        #expect(z.fotos == 4)
        #expect(z.lieblinge == 2)
        #expect(z.fluege == 1)
        #expect(z.flugKm > 2000 && z.flugKm < 2400)
        #expect(z.km == 9)                   // Belém → Pastéis ≈ 1,1 km + Alfama → Belém ≈ 7,8 km
        #expect(z.ziele == 1)
    }

    @Test func lieblingeTitelUndFotos() throws {
        let r = ReiseRueckblick(reise: try Self.reise(), ich: "u1", besitzer: "u1")
        #expect(r.lieblinge.map(\.ort.id) == ["p2", "p3"])
        #expect(r.titelFoto == "f3")
        #expect(r.zeitraum == "1.–3. Mai 2026")
        #expect(ReiseRueckblick.zeitraum("2026-12-30", "2027-01-02") == "30. Dezember 2026 – 2. Januar 2027")
        #expect(ReiseRueckblick.zeitraum("2026-04-28", "2026-05-02") == "28. April – 2. Mai 2026")
        let t1 = try #require(r.tage.first)
        #expect(r.tagFotos(t1, 2).map(\.foto) == ["f3", "f1"])   // Highlight zuerst
        #expect(r.privat(ort: "p3"))
        #expect(r.privat(foto: "f2", ort: "p1"))
        #expect(!r.privat(foto: "f1", ort: "p1"))
        let f = r.folien
        #expect(f.first?.id == "titel")
        #expect(f.contains { $0.id == "route" })
        #expect(f.contains { $0.id == "lieblinge" })
        #expect(f.last?.id == "ende")
    }
}
