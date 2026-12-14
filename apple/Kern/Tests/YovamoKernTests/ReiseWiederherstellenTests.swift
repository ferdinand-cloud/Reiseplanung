import Testing
@testable import YovamoKern

@Suite("Gelöschte Reise wiederherstellen")
struct ReiseWiederherstellenTests {
    @Test func wiederherstellenEntferntArch() throws {
        let r = try JSONWert(jsonText: #"{"name":"Lissabon","arch":1234}"#)
        #expect(Reise(id: "t", roh: r).geloescht)
        let w = ReiseAenderung.wiederherstellen.anwenden(auf: r)
        #expect(w["arch"] == nil)
        #expect(!Reise(id: "t", roh: w).geloescht)
        #expect(w["name"]?.text == "Lissabon")
        // Löschen und Wiederherstellen heben sich auf
        let g = ReiseAenderung.loeschen.anwenden(auf: w, jetzt: 99)
        #expect(ReiseAenderung.wiederherstellen.anwenden(auf: g)["arch"] == nil)
    }
}
