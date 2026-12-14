import Testing
@testable import YovamoKern

@Suite("Termin wieder offen (Option)")
struct TerminOffenTests {
    @Test func leertZeitraumUndPlan() throws {
        let r = try JSONWert(jsonText: #"{"name":"Lissabon","start":"2027-05-01","end":"2027-05-06","arr":"10:00","orte":[{"id":"z1","n":"Lissabon","from":"2027-05-01","to":"2027-05-04","nn":3},{"id":"z2","n":"Porto","from":"2027-05-04","to":"2027-05-06"}],"order":{"2027-05-02":["p1"]},"places":{"p1":{"n":"Belém"}}}"#)
        let w = ReiseAenderung.terminOffen.anwenden(auf: r)
        #expect(w["opt"]?.istWahr == true)
        #expect(w["start"]?.text == "")
        #expect(w["end"]?.text == "")
        #expect(w["arr"]?.text == "")
        #expect(w["order"]?.objekt?.isEmpty == true)
        let orte = w["orte"]?.liste ?? []
        #expect(orte.count == 2)
        #expect(orte[0]["from"]?.text == "")
        #expect(orte[0]["nn"] == nil)
        #expect(orte[1]["n"]?.text == "Porto")
        // Orte bleiben (zurück bei Gemerkt)
        #expect(w["places"]?["p1"]?["n"]?.text == "Belém")
        // Rückweg: Zeitraum beendet die Option
        let z = ReiseAenderung.zeitraum(start: "2027-06-01", ende: "2027-06-03").anwenden(auf: w)
        #expect(z["opt"]?.istWahr != true)
        #expect(z["start"]?.text == "2027-06-01")
    }
}
