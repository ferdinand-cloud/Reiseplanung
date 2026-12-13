import Foundation
import Testing
@testable import YovamoKern

@Suite("Unterkünfte eintragen")
struct UnterkunftTests {
    @Test func einplanenAendernEntfernen() throws {
        let r = try JSONWert(jsonText: #"""
        {"start":"2027-05-01","end":"2027-05-05","lists":[{"id":"l1"}],
         "places":{"k":{"id":"k","n":"Casa Azul","c":"hotel","la":38.7,"lo":-9.1,"addr":"Rua 1"}},"hotels":[]}
        """#)
        var e = UnterkunftEntwurf(neueId: "h1", ort: "k", name: "Casa Azul", breite: 38.7, laenge: -9.1, adresse: "Rua 1", von: "2027-05-03", bis: "2027-05-03")
        #expect(e.fehler == "Der Check-out muss nach dem Check-in liegen.")
        #expect(ReiseAenderung.unterkunftSpeichern(e).anwenden(auf: r) == r)
        e.bis = "2027-05-05"; e.checkIn = "15:00"; e.checkOut = "11"; e.preis = "320 €"; e.link = "booking.com/x"
        let n = ReiseAenderung.unterkunftSpeichern(e).anwenden(auf: r)
        let reise = Reise(id: "t", roh: n)
        #expect(reise.hotels.first?.id == "h1")
        #expect(reise.hotels.first?.roh["src"]?.text == "k")
        #expect(reise.hotels.first?.checkIn == "15:00")
        #expect(reise.hotels.first?.checkOut == nil)
        #expect(reise.unterkunftBuchung("h1")?["url"]?.text == "https://booking.com/x")
        #expect(reise.unterkunftBuchung("k")?["pr"]?.text == "320 €")
        #expect(reise.unterkunft(nacht: "2027-05-04")?.id == "h1")
        #expect(reise.unterkunftKandidaten.isEmpty)
        // ungültiger Link
        var u = e; u.link = "kein link"
        #expect(u.fehler == "Der Link sieht nicht gültig aus.")
        // ändern
        var x = UnterkunftEntwurf(hotel: reise.hotels[0], buchung: reise.unterkunftBuchung("h1"))
        #expect(x.preis == "320 €")
        x.von = "2027-05-02"; x.preis = ""
        let m = ReiseAenderung.unterkunftSpeichern(x).anwenden(auf: n)
        #expect(Reise(id: "t", roh: m).hotels.count == 1)
        #expect(Reise(id: "t", roh: m).hotels.first?.von == "2027-05-02")
        #expect(Reise(id: "t", roh: m).unterkunftBuchung("h1")?["pr"] == nil)
        // entfernen: Quelle ist da → bleibt Kandidat, kein neuer Ort
        let d = ReiseAenderung.unterkunftEntfernen(id: "h1", neueOrtId: "p9").anwenden(auf: n)
        #expect(Reise(id: "t", roh: d).hotels.isEmpty)
        #expect(d["places"]?["p9"] == nil)
        #expect(Reise(id: "t", roh: d).unterkunftKandidaten.map(\.id) == ["k"])
        #expect(d["stayB"]?["h1"] == nil)
    }

    @Test func ohneQuelleWirdKandidat() throws {
        let r = try JSONWert(jsonText: #"""
        {"lists":[{"id":"l1"}],"places":{},"hotels":[{"id":"h1","n":"Hotel X","la":1,"lo":2,"from":"2027-05-01","to":"2027-05-02"}],
         "stayB":{"h1":{"pr":"99","nr":"A1"}}}
        """#)
        let d = ReiseAenderung.unterkunftEntfernen(id: "h1", neueOrtId: "p9").anwenden(auf: r)
        #expect(d["places"]?["p9"]?["c"]?.text == "hotel")
        #expect(d["places"]?["p9"]?["list"]?.text == "l1")
        #expect(d["stayB"]?["p9"]?["pr"]?.text == "99")
        #expect(d["stayB"]?["h1"] == nil)
    }
}
