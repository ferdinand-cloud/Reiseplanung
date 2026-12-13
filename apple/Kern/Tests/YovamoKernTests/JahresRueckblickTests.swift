import Foundation
import Testing
@testable import YovamoKern

@Suite("Dein Reisejahr wie yrTrips/yrYear/yrSlides")
struct JahresRueckblickTests {
    private func kopf(_ id: String, _ json: String, viewers: [String] = []) -> ReiseKopf {
        ReiseKopf(id: id, felder: ["json": json, "viewers": viewers])
    }

    @Test func reisenUndJahr() {
        let k = [
            kopf("a", #"{"name":"Rom","start":"2026-03-01","end":"2026-03-04"}"#),
            kopf("b", #"{"name":"Paris","start":"2026-01-10","end":"2026-01-12"}"#),
            kopf("c", #"{"name":"Zukunft","start":"2026-12-20","end":"2026-12-24"}"#),
            kopf("d", #"{"name":"Fremd","start":"2026-02-01","end":"2026-02-02"}"#, viewers: ["ich"]),
            kopf("e", #"{"name":"Alt","start":"2025-05-01","end":"2025-05-02"}"#),
        ]
        let r = JahresRueckblick.reisen(k, jahr: 2026, heute: "2026-12-13", ich: "ich")
        #expect(r.map(\.id) == ["b", "a"])
        #expect(JahresRueckblick.jahr(k, heute: "2026-12-13", ich: "ich") == 2026)
        #expect(JahresRueckblick.jahr(Array(k.suffix(1)), heute: "2026-12-13", ich: "ich") == 2025)
        #expect(JahresRueckblick.jahr([], heute: "2026-12-13", ich: "ich") == nil)
    }

    @Test func auswahlGleichmaessig() {
        #expect(JahresRueckblick.auswahl([1, 2], 3) == [1, 2])
        #expect(JahresRueckblick.auswahl(Array(0..<10), 3) == [1, 5, 8])
        #expect(JahresRueckblick.auswahl(Array(0..<10), 1) == [5])
    }

    @Test func folienUndSumme() throws {
        let json = #"{"name":"Rom","start":"2026-03-01","end":"2026-03-03","orte":[{"n":"Rom"}],"places":{"p1":{"n":"Kolosseum","la":41.89,"lo":12.49}},"photos":{"p1":["f1","f2","f3"]},"done":{"p1":1},"rate":{"p1":1}}"#
        let r = try Reise(id: "a", jsonText: json)
        let rb = ReiseRueckblick(reise: r, ich: "ich", besitzer: "ich")
        let j = JahresRueckblick(jahr: 2026, reisen: [rb], heute: "2026-12-13")
        #expect(j.summe.tage == 3)
        #expect(j.summe.fotos == 3)
        #expect(j.summe.ziele == 1)
        #expect(j.folien.first?.id == "titel")
        #expect(j.folien.last?.id == "ende")
        #expect(j.folien.contains { $0.id == "reise:0" })
        #expect(j.folien.filter { if case .foto = $0 { return true }; return false }.count == 2)
    }
}
