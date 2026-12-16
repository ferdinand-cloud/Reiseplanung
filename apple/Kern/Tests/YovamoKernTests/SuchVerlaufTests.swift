import Foundation
import Testing
@testable import YovamoKern

@Suite("Kartensuche: Zuletzt gesucht wie Web srHist")
struct SuchVerlaufTests {
    @Test func neuVorneOhneDoppelteHoechstensFuenf() {
        var l: [SuchVerlauf.Eintrag] = []
        for i in 1...6 { l = SuchVerlauf.hinzu(.init(kind: "poi", n: "Café \(i)", la: 1, lo: Double(i)), zu: l) }
        #expect(l.count == 5 && l.first?.n == "Café 6" && l.last?.n == "Café 2")
        l = SuchVerlauf.hinzu(.init(kind: "poi", n: "café 4", la: 1, lo: 4), zu: l)   // gleicher Ort, andere Schreibung
        #expect(l.count == 5 && l.first?.n == "café 4" && l.filter { $0.lo == 4 }.count == 1)
        l = SuchVerlauf.hinzu(.init(kind: "place", id: "p1", n: "Belém"), zu: l)
        l = SuchVerlauf.hinzu(.init(kind: "place", id: "p1", n: "Belém (neu)"), zu: l)
        #expect(l.first?.n == "Belém (neu)" && l.filter { $0.kind == "place" }.count == 1)
    }

    @Test func geloeschteOrteDerReiseFallenWeg() throws {
        let l = [SuchVerlauf.Eintrag(kind: "place", id: "weg", n: "Alt"), .init(kind: "place", id: "da", n: "Da"), .init(kind: "poi", n: "X", la: 1, lo: 2)]
        #expect(SuchVerlauf.sichtbar(l) { $0 == "da" }.map(\.n) == ["Da", "X"])
        let d = try #require(SuchVerlauf.daten(l))
        #expect(SuchVerlauf.lesen(d) == l)
        // Web-Format (gleiche Schlüssel) lässt sich lesen
        let web = #"[{"kind":"poi","n":"Pastéis de Belém","sub":"Café","la":38.6975,"lo":-9.2032,"c":"cafe"}]"#
        #expect(SuchVerlauf.lesen(Data(web.utf8)).first?.c == "cafe")
    }
}
