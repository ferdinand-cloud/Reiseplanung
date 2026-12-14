import Testing
@testable import YovamoKern

@Suite("Ortskarte › Mehr: Nochmal besuchen, Danach ins Hotel")
struct OrtMehrTests {
    let roh = try! JSONWert(jsonText: #"{"start":"2027-05-01","end":"2027-05-04","order":{"2027-05-02":["a","b"]},"places":{"a":{"n":"Belém","la":38.69,"lo":-9.21,"g":"g1"},"b":{"n":"Alfama"},"f":{"n":"Frei"}},"hotels":[{"id":"h1","n":"Casa","from":"2027-05-01","to":"2027-05-04","la":38.71,"lo":-9.14,"addr":"Rua 1"}]}"#)

    @Test func nochmalBesuchenLegtKopieAn() {
        let w = ReiseAenderung.nochmalBesuchen(ort: "a", tag: "2027-05-03", neueId: "v1").anwenden(auf: roh)
        #expect(w["order"]?["2027-05-03"]?.textListe == ["v1"])
        #expect(w["places"]?["v1"]?["of"]?.text == "a")
        #expect(w["places"]?["v1"]?["g"]?.text == "g1")
        // gleicher Tag geht nicht
        #expect(ReiseBearbeiten.fehler(.nochmalBesuchen(ort: "v1", tag: "2027-05-03", neueId: "v2"), in: w) != nil)
        #expect(ReiseBearbeiten.fehler(.nochmalBesuchen(ort: "a", tag: "2027-05-02", neueId: "v2"), in: roh) != nil)
    }

    @Test func nochmalBesuchenPlantFreienOrtEin() {
        let w = ReiseAenderung.nochmalBesuchen(ort: "f", tag: "2027-05-03", neueId: "v1").anwenden(auf: roh)
        #expect(w["order"]?["2027-05-03"]?.textListe == ["f"])
        #expect(w["places"]?["v1"] == nil)
    }

    @Test func danachInsHotel() {
        let w = ReiseAenderung.hotelDanach(tag: "2027-05-02", nach: "a", neueId: "v9").anwenden(auf: roh)
        #expect(w["order"]?["2027-05-02"]?.textListe == ["a", "v9", "b"])
        #expect(w["places"]?["v9"]?["k"]?.text == "hotel")
        #expect(w["places"]?["v9"]?["of"]?.text == "h1")
        #expect(w["places"]?["v9"]?["n"]?.text == "Casa")
        let ohne = try! JSONWert(jsonText: #"{"order":{},"places":{}}"#)
        #expect(ReiseBearbeiten.fehler(.hotelDanach(tag: "2027-05-02", nach: "a", neueId: "v9"), in: ohne) != nil)
    }

    @Test func unterkunftVormerkenUmschalten() throws {
        let r = try JSONWert(jsonText: #"{"places":{"p":{"n":"Rua Augusta 12","c":"sight","la":38.7,"lo":-9.1},"q":{"n":"Café","c":"cafe","la":1,"lo":2,"cls":"amenity"}}}"#)
        let reise = Reise(id: "t", roh: r)
        #expect(reise.kannUnterkunft(reise.orte["p"]!))
        #expect(!reise.kannUnterkunft(reise.orte["q"]!))
        let w = ReiseAenderung.unterkunftVormerken(ort: "p").anwenden(auf: r)
        #expect(w["places"]?["p"]?["c"]?.text == "hotel")
        #expect(w["places"]?["p"]?["c0"]?.text == "sight")
        let z = ReiseAenderung.unterkunftVormerken(ort: "p").anwenden(auf: w)
        #expect(z["places"]?["p"]?["c"]?.text == "sight")
        #expect(z["places"]?["p"]?["c0"] == nil)
    }
}
