import Testing
@testable import YovamoKern

@Suite("Letzte Aktivitäten")
struct AktivitaetenTests {
    @Test func erfassenNurNeuesUndEinmal() throws {
        let b = try JSONWert(jsonText: #"{"places":{"a":{"n":"A"}},"photos":{"a":["ph1"]},"done":{},"rateU":{}}"#)
        let n = try JSONWert(jsonText: #"{"places":{"a":{"n":"A"},"b":{"n":"B"},"h":{"n":"H","k":"hotel"}},"photos":{"a":["ph1","ph2"]},"done":{"a":true},"rateU":{"u":{"a":2}}}"#)
        let m = Aktivitaeten.erfassen(basis: b, neu: n, ich: "u", jetzt: 1000)
        let akt = try #require(m["akt"]?.objekt)
        #expect(Set(akt.keys) == ["pl_b", "ph_ph2", "vs_a", "rt_u_a"])
        #expect(akt["rt_u_a"]?["v"]?.zahl == 2)
        #expect(akt["pl_b"]?["by"]?.text == "u")
        // noch einmal: nichts Neues
        #expect(Aktivitaeten.erfassen(basis: b, neu: m, ich: "u", jetzt: 2000)["akt"]?["pl_b"]?["at"]?.zahl == 1000)
    }

    @Test func listeMitKommentarenUndFotoserie() throws {
        let r = try JSONWert(jsonText: #"""
        {"places":{"a":{"n":"A"},"b":{"n":"B"}},"photos":{"a":["x1","x2"]},
         "akt":{"ph_x1":{"t":"ph","p":"a","ph":"x1","by":"u","at":5000},"ph_x2":{"t":"ph","p":"a","ph":"x2","by":"u","at":4000},
                "vs_b":{"t":"vs","p":"b","by":"v","at":3000},"pl_weg":{"t":"pl","p":"weg","by":"u","at":9000}}}
        """#)
        let k = [Aktivitaeten.Kommentar(id: "c1", ort: "ph:x2", text: "Schön", von: "v", zeit: 6000, antwort: false),
                 Aktivitaeten.Kommentar(id: "c2", ort: "lc:a", text: "", von: "v", zeit: 7000, antwort: false)]
        let l = Aktivitaeten.liste(Reise(id: "t", roh: r), kommentare: k, jetzt: 10_000)
        #expect(l.map(\.id) == ["cm_c1", "ph_x1", "vs_b"])
        #expect(l[0].ort == "a" && l[0].foto == "x2")
        #expect(l[1].anzahl == 2)
    }

    @Test func zeitAusKennung() {
        let ms: Int64 = 1_765_600_000_000
        let id = "w" + String(ms, radix: 36) + "abcd"
        #expect(Aktivitaeten.zeitAusId(id, "w", jetzt: 1_765_700_000_000) == Double(ms))
        #expect(Aktivitaeten.zeitAusId("p_alt", "p", jetzt: 1) == 0)
    }
}
