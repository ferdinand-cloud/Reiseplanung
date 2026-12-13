import Foundation
import Testing
@testable import YovamoKern

@Suite("Reise lesen")
struct ReiseTests {
    static let json = #"""
    {"id":"t1","name":"New York","start":"2026-12-30","end":"2027-01-02",
     "orte":[{"n":"New York","la":40.7,"lo":-74.0,"from":"2026-12-30","to":"2027-01-02"}],
     "hotels":[{"n":"Pod 51","from":"2026-12-30","to":"2027-01-02","la":40.75,"lo":-73.97}],
     "places":{"p1":{"n":"Top of the Rock","la":40.759,"lo":-73.979,"c":"sight"},
               "p2":{"n":"Mittagessen","k":"slot","alt":["p3"]},
               "p3":{"n":"Joe's Pizza","la":40.73,"lo":-74.0,"c":"food","addr":"7 Carmine St"}},
     "order":{"2026-12-31":["p1","weg","p2"],"2027-01-01":["p3"]},
     "done":{"p1":1},"times":{"p1":"10:30","p3":""},"notes":{"p3":"Käse"},
     "photos":{"p1":["f1","f2"]},"journal":{"2026-12-31":{"text":"Toll","hl":true}},
     "zukunft":{"a":[1,2.5,null,"x"]},"updatedAt":1765584000123}
    """#

    @Test func tageUeberJahreswechsel() throws {
        let r = try Reise(id: "t1", jsonText: Self.json)
        #expect(r.tage.map(\.schluessel) == ["2026-12-30", "2026-12-31", "2027-01-01", "2027-01-02"])
        #expect(r.tage.map(\.nummer) == [1, 2, 3, 4])
    }

    @Test func stoppsInReihenfolgeOhneUnbekannte() throws {
        let r = try Reise(id: "t1", jsonText: Self.json)
        let s = r.stopps("2026-12-31")
        #expect(s.map(\.id) == ["p1", "p2"])
        #expect(s[1].istPlatzhalter)
        #expect(!s[1].hatLage)
        #expect(r.stopps("2026-12-30").isEmpty)
    }

    @Test func felderJeOrt() throws {
        let r = try Reise(id: "t1", jsonText: Self.json)
        #expect(r.erledigt("p1"))
        #expect(!r.erledigt("p3"))
        #expect(r.uhrzeit("p1") == "10:30")
        #expect(r.uhrzeit("p3") == nil)
        #expect(r.notiz("p3") == "Käse")
        #expect(r.fotos("p1") == ["f1", "f2"])
        #expect(r.tagebuch("2026-12-31") == "Toll")
        #expect(r.istHighlightTag("2026-12-31"))
        #expect(r.orte["p3"]?.adresse == "7 Carmine St")
        #expect(r.ziele.first?.name == "New York")
        #expect(r.unterkuenfte.first?.name == "Pod 51")
    }

    @Test func nichtsGehtVerloren() throws {
        let r = try Reise(id: "t1", jsonText: Self.json)
        let zurueck = try JSONWert(jsonText: try r.roh.jsonText())
        #expect(zurueck == r.roh)
        #expect(try r.roh.jsonText().contains("\"updatedAt\":1765584000123"))
        #expect(r.roh["zukunft"]?["a"]?.liste?.count == 4)
    }
}

@Suite("Welche Fassung sieht wer")
struct ReiseQuelleTests {
    let pub = try! JSONWert(jsonText: #"{"places":{"p1":{"n":"A"}},"order":{"d1":["p1"]},"photos":{"p1":["f1"]}}"#)
    let priv = try! JSONWert(jsonText: #"{"places":{"p1":{"n":"A"},"p9":{"n":"Geheim"}},"privP":{"p9":1}}"#)

    @Test func mitreisendeLesenPrivatWennAktuell() {
        #expect(ReiseQuelle.fuerMitreisende(oeffentlich: pub, oeffentlichGeaendert: 10, privat: priv, privatGeaendert: 10) == priv)
        #expect(ReiseQuelle.fuerMitreisende(oeffentlich: pub, oeffentlichGeaendert: 11, privat: priv, privatGeaendert: 10) == pub)
        #expect(ReiseQuelle.fuerMitreisende(oeffentlich: pub, oeffentlichGeaendert: 1, privat: nil, privatGeaendert: 0) == pub)
    }

    @Test func beobachterBekommenFreigabeDazu() throws {
        let sh = try JSONWert(jsonText: #"{"places":{"p2":{"n":"Freigegeben"},"p1":{"n":"NICHT"}},"notes":{"p1":"Hallo"},"photos":{"p1":["f2","f1"],"px":["f9"]},"order":{"d1":["p2","p1","zz"]}}"#)
        let r = ReiseQuelle.fuerBeobachter(oeffentlich: pub, freigabe: sh)
        #expect(r["places"]?["p1"]?["n"]?.text == "A")          // Vorhandenes bleibt
        #expect(r["places"]?["p2"]?["n"]?.text == "Freigegeben")
        #expect(r["notes"]?["p1"]?.text == "Hallo")
        #expect(r["photos"]?["p1"]?.textListe == ["f1", "f2"])
        #expect(r["photos"]?["px"] == nil)                       // Fotos nur zu vorhandenen Orten
        #expect(r["order"]?["d1"]?.textListe == ["p2", "p1"])     // Reihenfolge der Freigabe, Unbekanntes raus
        #expect(Set(r["sharedMe"]?.textListe ?? []) == ["p2", "p1"])
    }

    @Test func ohneFreigabeUnveraendert() {
        #expect(ReiseQuelle.fuerBeobachter(oeffentlich: pub, freigabe: nil) == pub)
    }
}
