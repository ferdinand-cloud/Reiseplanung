import Testing
@testable import YovamoKern

@Suite("Reise anlegen")
struct ReiseAnlegenTests {
    @Test func pruefen() {
        #expect(ReiseAnlegen.fehler(name: " ", start: nil, ende: nil) != nil)
        #expect(ReiseAnlegen.fehler(name: "Rom", start: nil, ende: nil) == nil)
        #expect(ReiseAnlegen.fehler(name: "Rom", start: "2026-05-03", ende: "2026-05-01") == "Die Abreise liegt vor der Anreise.")
        #expect(ReiseAnlegen.fehler(name: "Rom", start: "2026-05-01", ende: "2026-08-01") != nil)
    }

    @Test func roadtripVerteiltNaechte() throws {
        let r = ReiseAnlegen.reise(id: "t1", name: "Portugal", start: "2026-05-01", ende: "2026-05-08",
                                   ziele: [.init(name: "Lissabon", breite: 38.7, laenge: -9.1), .init(name: "Porto", breite: 41.1, laenge: -8.6)],
                                   zielIds: ["a", "b"])
        #expect(r["orte"]?.liste?.map { $0["from"]?.text } == ["2026-05-01", "2026-05-05"])
        #expect(r["orte"]?.liste?.map { $0["to"]?.text } == ["2026-05-05", "2026-05-08"])
        #expect(r["lists"]?.liste?.first?["id"]?.text == "l_main")
        #expect(r["opt"] == nil)
        #expect(Reise(id: "t1", roh: r).naechteJeZiel == [4, 3])
        #expect(ReiseAnlegen.kurzJSON(r) == .objekt(["id": .text("t1"), "name": .text("Portugal"), "start": .text("2026-05-01"), "end": .text("2026-05-08")]))
    }

    @Test func optionOhneZeitraum() {
        let r = ReiseAnlegen.reise(id: "t2", name: "Irgendwann Japan", start: nil, ende: nil, ziele: [.init(name: "Tokio", breite: nil, laenge: nil)])
        #expect(r["opt"] == .wahr(true))
        #expect(r["start"]?.text == "")
        #expect(r["orte"]?.liste?.first?["la"] == nil)
        #expect((r["orte"]?.liste?.first?["id"]?.text ?? "").hasPrefix("o"))
    }

    @Test func naechteAusSchrittZwei() {
        #expect(ReiseAnlegen.naechteVorschlag(start: "2026-05-01", ende: "2026-05-08", anzahl: 2) == [4, 3])
        #expect(ReiseAnlegen.naechteVorschlag(start: "2026-05-01", ende: "2026-05-08", anzahl: 0) == [])
        let z = ReiseAnlegen.zeitraeume(start: "2026-05-01", ende: "2026-05-08", naechte: [2, 5])
        #expect(z.map(\.von) == ["2026-05-01", "2026-05-03"])
        #expect(z.map(\.bis) == ["2026-05-03", "2026-05-08"])
        #expect(ReiseAnlegen.zeitraeume(start: "2026-05-01", ende: "2026-05-08", naechte: [7]).isEmpty)
        let r = ReiseAnlegen.reise(id: "t3", name: "Portugal", start: "2026-05-01", ende: "2026-05-08",
                                   ziele: [.init(name: "Lissabon", breite: 38.7, laenge: -9.1), .init(name: "Porto", breite: 41.1, laenge: -8.6)],
                                   zielIds: ["a", "b"], naechte: [2, 5])
        #expect(r["orte"]?.liste?.map { $0["from"]?.text } == ["2026-05-01", "2026-05-03"])
        #expect(Reise(id: "t3", roh: r).naechteJeZiel == [2, 5])
    }
}
