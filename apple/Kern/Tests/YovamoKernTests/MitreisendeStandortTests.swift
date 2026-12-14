import Foundation
import Testing
@testable import YovamoKern

struct MitreisendeStandortTests {
    private var kal: Calendar { var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Berlin")!; return k }
    private func datum(_ s: String, _ h: Int = 12) -> Date {
        let t = s.split(separator: "-").map { Int($0)! }
        return kal.date(from: DateComponents(year: t[0], month: t[1], day: t[2], hour: h))!
    }
    private func reise(_ id: String, mitglieder: [String], beobachter: [String] = [], start: String = "2026-12-10", ende: String = "2026-12-14",
                       ziel: Bool = false) -> ReiseKopf {
        var json = "{\"id\":\"\(id)\",\"start\":\"\(start)\",\"end\":\"\(ende)\""
        if ziel { json += ",\"ziel\":true" }
        json += "}"
        return ReiseKopf(id: id, felder: ["json": json, "owner": mitglieder[0], "members": mitglieder, "viewers": beobachter])
    }

    @Test func zieleNurGemeinsamUndLaufend() {
        let r = [reise("a", mitglieder: ["ich", "anna"]),
                 reise("allein", mitglieder: ["ich"]),
                 reise("mitBeob", mitglieder: ["ich"], beobachter: ["bob"]),
                 reise("alsBeob", mitglieder: ["anna", "ich"], beobachter: ["ich"]),
                 reise("spaeter", mitglieder: ["ich", "anna"], start: "2027-01-10", ende: "2027-01-12"),
                 reise("ziel", mitglieder: ["ich", "anna"], ziel: true)]
        #expect(MitreisendeLogik.ziele(r, uid: "ich", jetzt: datum("2026-12-12"), kalender: kal) == ["a", "mitBeob"])
    }

    @Test func zieleEinTagVorherUndNachher() {
        let r = [reise("a", mitglieder: ["ich", "anna"])]
        #expect(MitreisendeLogik.ziele(r, uid: "ich", jetzt: datum("2026-12-09", 1), kalender: kal) == ["a"])
        #expect(MitreisendeLogik.ziele(r, uid: "ich", jetzt: datum("2026-12-08", 23), kalender: kal).isEmpty)
        #expect(MitreisendeLogik.ziele(r, uid: "ich", jetzt: datum("2026-12-15", 23), kalender: kal) == ["a"])
        #expect(MitreisendeLogik.ziele(r, uid: "ich", jetzt: datum("2026-12-16", 1), kalender: kal).isEmpty)
    }

    @Test func sendenGedrosselt() {
        var s = MitreisendeLogik.Stand()
        #expect(MitreisendeLogik.senden(stand: s, breite: 52, laenge: 13, jetzt: 100_000))
        s.zeit = 100_000; s.breite = 52; s.laenge = 13
        #expect(!MitreisendeLogik.senden(stand: s, breite: 52.01, laenge: 13, jetzt: 105_000))      // < 8 s
        #expect(!MitreisendeLogik.senden(stand: s, breite: 52.0001, laenge: 13, jetzt: 110_000))    // 11 m, < 20 s
        #expect(MitreisendeLogik.senden(stand: s, breite: 52.001, laenge: 13, jetzt: 110_000))      // 111 m
        #expect(MitreisendeLogik.senden(stand: s, breite: 52, laenge: 13, jetzt: 121_000))          // > 20 s
        #expect(MitreisendeLogik.senden(stand: s, breite: 52, laenge: 13, jetzt: 101_000, erzwingen: true))
    }

    @Test func eintragUndPosition() {
        let e = MitreisendeLogik.eintrag(breite: 52.123456789, laenge: 13.987654321, genauigkeit: 14.6, jetzt: 1_000, name: "Ferdinand")
        #expect(e["la"] as? Double == 52.12346)
        #expect(e["lo"] as? Double == 13.98765)
        #expect(e["acc"] as? Int == 15)
        let jetzt = 50 * 60_000.0
        let p = MitreisendeLogik.position(uid: "u1", daten: ["la": 52.1, "lo": 13.2, "at": jetzt - 20 * 60_000, "name": "Anna"], jetzt: jetzt)
        #expect(p?.name == "Anna")
        #expect(p?.alt(jetzt: jetzt) == true)
        #expect(MitreisendeLogik.position(uid: "u1", daten: ["la": 52.1, "lo": 13.2, "at": 0], jetzt: jetzt) == nil)
        #expect(MitreisendeLogik.position(uid: "u1", daten: ["la": 52.1, "at": jetzt], jetzt: jetzt) == nil)
    }

    @Test func vorText() {
        #expect(MitreisendeLogik.vor(0, jetzt: 20_000) == "gerade eben")
        #expect(MitreisendeLogik.vor(0, jetzt: 5 * 60_000) == "vor 5 Min.")
        #expect(MitreisendeLogik.vor(0, jetzt: 130 * 60_000) == "vor 2 Std.")
    }
}
