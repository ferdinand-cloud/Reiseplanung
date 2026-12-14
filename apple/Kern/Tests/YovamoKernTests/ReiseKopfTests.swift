import Foundation
import Testing
@testable import YovamoKern

@Suite("ReiseKopf liest trips/{id}")
struct ReiseKopfTests {
    let json = #"{"id":"t1","name":"New York","start":"2026-12-10","end":"2026-12-20","orte":[{"n":"New York"},{"n":""},{"n":"Boston"}],"places":{},"unbekannt":{"x":1}}"#

    @Test func liestFelderUndJson() {
        let r = ReiseKopf(id: "t1", felder: [
            "json": json, "name": "New York", "owner": "u1",
            "members": ["u1", "u2"], "viewers": ["u2"], "updatedAt": NSNumber(value: 1_765_000_000_000.0)
        ])
        #expect(r.name == "New York")
        #expect(r.start == "2026-12-10")
        #expect(r.ende == "2026-12-20")
        #expect(r.ziele == ["New York", "Boston"])
        #expect(r.istBeobachter("u2"))
        #expect(!r.istBeobachter("u1"))
        #expect(r.geaendert != nil)
    }

    @Test func gemeinsamWieWebIsShared() {
        #expect(!ReiseKopf(id: "a", felder: ["members": ["u1"]]).gemeinsam)
        #expect(ReiseKopf(id: "b", felder: ["members": ["u1", "u2"]]).gemeinsam)
        let c = ReiseKopf(id: "c", felder: ["members": ["u1"], "invites": ["x@y.de"]])
        #expect(c.gemeinsam)
        #expect(c.einladungen == ["x@y.de"])
    }

    @Test func toleriertKaputtesJson() {
        let r = ReiseKopf(id: "t2", felder: ["json": "{kaputt", "name": "Paris"])
        #expect(r.name == "Paris")
        #expect(r.start == "")
        #expect(r.status(heute: "2026-12-13") == .geplant)
    }

    @Test func nameAusJsonWennFeldFehlt() {
        let r = ReiseKopf(id: "t3", felder: ["json": json])
        #expect(r.name == "New York")
    }

    @Test(arguments: [
        ("2026-12-09", ReiseKopf.Status.geplant),
        ("2026-12-10", .jetzt),
        ("2026-12-20", .jetzt),
        ("2026-12-21", .vorbei)
    ])
    func statusWieWebApp(heute: String, erwartet: ReiseKopf.Status) {
        let r = ReiseKopf(id: "t1", felder: ["json": json])
        #expect(r.status(heute: heute) == erwartet)
    }

    @Test func optionUndAbgeschlossen() {
        let opt = ReiseKopf(id: "a", felder: ["json": #"{"start":"2026-01-01","end":"2026-01-02","opt":true}"#])
        #expect(opt.status(heute: "2026-12-13") == .option)
        let fin = ReiseKopf(id: "b", felder: ["json": #"{"start":"2027-01-01","end":"2027-01-02","fin":1}"#])
        #expect(fin.status(heute: "2026-12-13") == .vorbei)
        let reo = ReiseKopf(id: "c", felder: ["json": #"{"start":"2026-01-01","end":"2026-01-02","reo":true}"#])
        #expect(reo.status(heute: "2026-12-13") == .jetzt)
    }

    @Test func sortierungUndFilter() {
        let heute = "2026-12-13"
        let jetzt = ReiseKopf(id: "j", felder: ["json": #"{"start":"2026-12-10","end":"2026-12-20"}"#])
        let spaeter = ReiseKopf(id: "s", felder: ["json": #"{"start":"2027-03-01","end":"2027-03-05"}"#])
        let frueh = ReiseKopf(id: "f", felder: ["json": #"{"start":"2027-01-01","end":"2027-01-05"}"#])
        let opt = ReiseKopf(id: "o", felder: ["json": #"{"start":"2026-12-01","end":"2026-12-02","opt":true}"#])
        let weg = ReiseKopf(id: "d", felder: ["json": "", "deleted": true])
        let ziel = ReiseKopf(id: "z", felder: ["json": #"{"ziel":true}"#])
        let liste = ReiseKopf.sortiert(ReiseKopf.sichtbar([opt, spaeter, weg, frueh, ziel, jetzt]), heute: heute)
        #expect(liste.map(\.id) == ["j", "f", "s", "o"])
    }

    @Test func heuteImFormat() {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let d = Date(timeIntervalSince1970: 1_765_584_000) // 2025-12-13 00:00 UTC = 01:00 Berlin
        #expect(heuteSchluessel(d, kalender: k) == "2025-12-13")
    }
}
