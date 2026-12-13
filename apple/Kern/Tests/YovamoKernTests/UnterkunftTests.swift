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

@Suite("Unterkunft im Tagesplan verschieben")
struct UnterkunftVerschiebenTests {
    static let roh = #"""
    {"start":"2027-05-01","end":"2027-05-04",
     "hotels":[{"id":"h1","n":"Casa","la":1,"lo":2,"from":"2027-05-01","to":"2027-05-04"}],
     "places":{"a":{"id":"a","n":"A"},"b":{"id":"b","n":"B"}},
     "order":{"2027-05-02":["a","b"]}}
    """#

    @Test func endeNachVorn() throws {
        let r = try JSONWert(jsonText: Self.roh)
        // nur umsortieren, Unterkunft bleibt am Rand
        let n = ReiseAenderung.tagesReihenfolge(tag: "2027-05-02", sichtbar: ["@hs", "b", "a", "@he"], startId: "v1", endeId: "v2").anwenden(auf: r)
        #expect(n["order"]?["2027-05-02"]?.textListe == ["b", "a"])
        #expect(n["hfree"]?["2027-05-02"] == nil)
        // End-Unterkunft zwischen a und b: beide werden Stopps
        let f = ReiseAenderung.tagesReihenfolge(tag: "2027-05-02", sichtbar: ["@hs", "a", "@he", "b"], startId: "v1", endeId: "v2").anwenden(auf: r)
        #expect(f["order"]?["2027-05-02"]?.textListe == ["v1", "a", "v2", "b"])
        #expect(f["hfree"]?["2027-05-02"]?.istWahr == true)
        #expect(f["places"]?["v2"]?["k"]?.text == "hotel")
        #expect(f["places"]?["v2"]?["of"]?.text == "h1")
        #expect(Reise(id: "t", roh: f).tagesEnde("2027-05-02") == nil)
        // zurück an Anfang und Ende → Vorlage
        let z = ReiseAenderung.tagesReihenfolge(tag: "2027-05-02", sichtbar: ["v1", "a", "b", "v2"], startId: "x", endeId: "y").anwenden(auf: f)
        #expect(z["order"]?["2027-05-02"]?.textListe == ["a", "b"])
        #expect(z["hfree"]?["2027-05-02"] == nil)
        #expect(z["places"]?["v1"] == nil)
        #expect(z["places"]?["v2"] == nil)
        // falsche Menge: nichts
        #expect(ReiseAenderung.tagesReihenfolge(tag: "2027-05-02", sichtbar: ["a"], startId: "x", endeId: "y").anwenden(auf: r) == r)
    }

    @Test func anreisetagImHotelStarten() throws {
        let r = try JSONWert(jsonText: Self.roh)
        let reise = Reise(id: "t", roh: r)
        #expect(reise.tagesStart("2027-05-01") == nil)
        let n = ReiseAenderung.imHotelStarten(tag: "2027-05-01", an: true).anwenden(auf: r)
        #expect(Reise(id: "t", roh: n).tagesStart("2027-05-01")?.id == "h1")
        let a = ReiseAenderung.imHotelStarten(tag: "2027-05-01", an: false).anwenden(auf: n)
        #expect(a["hsIn"]?["2027-05-01"] == nil)
    }
}
