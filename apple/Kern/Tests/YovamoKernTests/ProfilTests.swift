import Foundation
import Testing
@testable import YovamoKern

@Suite("Freunde und Anfragen wie frWatch/frState")
struct FreundeskreisTests {
    @Test func gegenseitigAngenommenIstFreund() {
        let k = Freundeskreis(
            zuMir: [Folgen(von: "a", an: "ich"), Folgen(von: "b", an: "ich", stand: "req", um: 5), Folgen(von: "c", an: "ich", stand: "ok")],
            vonMir: [Folgen(von: "ich", an: "a", stand: "ok"), Folgen(von: "ich", an: "d", stand: "req"), Folgen(von: "ich", an: "c", stand: "req")])
        #expect(k.freunde == ["a"])
        #expect(k.beziehung("a") == .freund)
        #expect(k.beziehung("b") == .anfrageAnMich)
        // c folgt mir angenommen, meine Seite ist nur Anfrage → für mich eine offene Anfrage an mich
        #expect(k.beziehung("c") == .anfrageAnMich)
        #expect(k.beziehung("d") == .angefragt)
        #expect(k.beziehung("x") == .keine)
    }

    @Test func liestFelder() {
        let f = Folgen(felder: ["from": "a", "to": "b", "st": "req", "at": NSNumber(value: 12.0)])
        #expect(f.von == "a" && f.an == "b" && f.stand == "req" && f.um == 12)
    }
}

@Suite("Veröffentlichte Orte im Profil (pfoTrips)")
struct BeitraegeTests {
    func b(_ id: String, _ reise: String, _ at: Double, fotos: [String] = [], rating: Double? = nil) -> Beitrag {
        var o: [String: Any] = ["n": "Ort \(id)", "trip": reise, "at": NSNumber(value: at), "photos": fotos, "c": "food"]
        if let rating { o["rating"] = NSNumber(value: rating) }
        return Beitrag(id: id, von: "u", roh: JSONWert(beliebig: o))
    }

    @Test func gruppiertNachReiseNeuesteZuerstOhneNameZuletzt() {
        let l = [b("1", "Rom", 10), b("2", "", 50), b("3", "Paris", 30), b("4", "Rom", 40)]
        let r = Beitraege.reisen(l)
        #expect(r.map(\.name) == ["Rom", "Paris", ""])
        #expect(r[0].beitraege.count == 2)
        #expect(r[0].zuletzt == 40)
    }

    @Test func felderUndBewertung() {
        let x = b("1", "Rom", 10, fotos: ["data:image/jpeg;base64,AAA"], rating: 6)
        #expect(x.fotos.count == 1)
        #expect(x.bewertung == 6)
        #expect(Bewertung.name(x.bewertung) == "Very Good")
        #expect(Bewertung.rang(1) < Bewertung.rang(6))
        #expect(Bewertung.rang(nil) == 99)
        #expect(Beitraege.kategorien([x, x]).first?.1 == 2)
    }

    @Test func byGehtVor() {
        let x = Beitrag(id: "1", von: "u", roh: JSONWert(beliebig: ["by": "v"]))
        #expect(x.von == "v")
    }
}

@Suite("Entdecken wie dcList")
struct EntdeckenTests {
    func b(_ id: String, von: String, n: String = "Café Luna", la: Double = 52.5, lo: Double = 13.4, at: Double = 0, rating: Double? = nil, hl: Bool = false) -> Beitrag {
        var o: [String: Any] = ["n": n, "la": NSNumber(value: la), "lo": NSNumber(value: lo), "at": NSNumber(value: at), "c": "cafe"]
        if let rating { o["rating"] = NSNumber(value: rating) }
        if hl { o["hl"] = true }
        return Beitrag(id: id, von: von, roh: JSONWert(beliebig: o))
    }

    @Test func gleicherOrtUndNamensKern() {
        #expect(EntdeckenListe.namensKern("Café Lüna!") == "cafelu")
        #expect(EntdeckenListe.gleicherOrt(b("1", von: "a"), b("2", von: "b", la: 52.5005)))
        #expect(!EntdeckenListe.gleicherOrt(b("1", von: "a"), b("2", von: "b", la: 52.51)))
    }

    @Test func zusammenfassenSortierenUndFiltern() {
        let fr = [b("1", von: "a", at: 1), b("2", von: "b", la: 52.5003, at: 2, rating: 1), b("3", von: "c", n: "Bar X", at: 3, hl: true)]
        let pub = [b("9", von: "x", n: "Museum", la: 48, lo: 11, at: 9), b("8", von: "ich", n: "Eigenes", la: 1, lo: 1)]
        let l = EntdeckenListe.liste(quelle: .alle, freunde: fr, oeffentlich: pub, abos: [],
                                     istFreund: { ["a", "b", "c"].contains($0) }, abonniert: { $0 != "c" }, ich: "ich")
        // c ist Freund, aber nicht abonniert → nirgends; „ich“ nie
        #expect(l.map(\.beitrag.id) == ["2", "9"])
        #expect(l[0].auch.map(\.von) == ["a"])
        #expect(l[1].oeffentlich)
    }

    @Test func eigeneReiseErkannt() {
        let x = Beitrag(id: "t_1abc_p5", von: "a", roh: JSONWert(beliebig: [:] as [String: Any]))
        #expect(EntdeckenListe.ausEigenerReise(x, reisen: ["t_1abc"]))
        #expect(!EntdeckenListe.ausEigenerReise(x, reisen: ["t_2"]))
    }
}

@Suite("Länder ohne Netz (wmPip) und Reisepass")
struct LaenderTests {
    let geo = #"{"type":"FeatureCollection","features":[{"type":"Feature","properties":{"cc":"AA"},"geometry":{"type":"Polygon","coordinates":[[[0,0],[10,0],[10,10],[0,10],[0,0]],[[4,4],[6,4],[6,6],[4,6],[4,4]]]}},{"type":"Feature","properties":{"cc":"BB"},"geometry":{"type":"MultiPolygon","coordinates":[[[[20,20],[30,20],[30,30],[20,30],[20,20]]]]}}]}"#

    @Test func punktImPolygonMitLoch() throws {
        let k = try LaenderKarte(geojson: Data(geo.utf8))
        #expect(k.land(breite: 2, laenge: 2) == "AA")
        #expect(k.land(breite: 5, laenge: 5) == nil)      // Loch
        #expect(k.land(breite: 25, laenge: 25) == "BB")
        #expect(k.land(breite: 50, laenge: 50) == nil)
    }

    @Test func stempelJeLandNeuesteZuerst() {
        let s = Reisepass.stempel([("DE", "Berlin", 10, "a"), ("DE", "München", 30, "b"), ("FR", "Paris", 20, "c"), ("", "x", 99, "d")])
        #expect(s.map(\.cc) == ["DE", "FR"])
        #expect(s[0].unterzeile == "München" && s[0].reisen == 2)
    }
}

@Suite("Abonnieren")
struct AbosTests {
    @Test func abonnierenWieWebApp() {
        var a = Abos(felder: ["c": ["c1", ""], "off": ["f2"], "cnt": ["c1", "c9"]])
        #expect(a.creator == ["c1"] && a.aus == ["f2"])
        #expect(a.an("f1", freund: true) && !a.an("f2", freund: true))
        #expect(a.an("c1", freund: false) && !a.an("x", freund: false))
        #expect(a.setzen("x", an: true, freund: false, istCreator: false) == nil)   // nur Creator
        a = a.setzen("c2", an: true, freund: false, istCreator: true)!
        a = a.setzen("f1", an: false, freund: true, istCreator: false)!
        #expect(a.creator == ["c1", "c2"] && a.aus == ["f2", "f1"])
        let z = a.zaehlen(freunde: ["f1", "f2", "c1"]) { $0 == "c2" }
        #expect(z.plus == ["c2"])            // c1 ist jetzt Freund → zählt nicht mehr extra
        #expect(z.minus == ["c1", "c9"])
        #expect(a.freundAngenommen("f2").aus == ["f1"])
    }
}

@Suite("Reise-Fotos im Profil")
struct ReiseKopfFotosTests {
    @Test func fotosOhneDoppelte() {
        let k = ReiseKopf(id: "t", felder: ["json": #"{"name":"A","photos":{"p1":["a","b"],"p2":["b","c"]}}"#])
        #expect(k.fotos == ["a", "b", "c"])
        #expect(ReiseKopf(id: "u", felder: ["json": #"{"name":"B"}"#]).fotos.isEmpty)
    }
}

@Suite("Demo-Konten in Entdecken (pub.demo, pub.cr, 20.12.2026)")
struct DemoBeitragTests {
    @Test func demoUndFotoNachweis() {
        let d = Beitrag(id: "joes", von: "demo_hannah", roh: JSONWert(beliebig: [
            "demo": NSNumber(value: 1), "cr": ["Foto: A · CC BY 2.0", "Foto: A · CC BY 2.0", "", "Foto: B · CC0"]]))
        #expect(d.demo)
        #expect(d.fotoNachweis == ["Foto: A · CC BY 2.0", "Foto: B · CC0"])
        let e = Beitrag(id: "x", von: "u", roh: JSONWert(beliebig: ["n": "Ort"]))
        #expect(!e.demo && e.fotoNachweis.isEmpty)
        #expect(!e.offiziell)
    }
    @Test func offizielleEmpfehlung() {
        let y = Beitrag(id: "par_louvre", von: "yovamo", roh: JSONWert(beliebig: ["off": NSNumber(value: 1), "trip": "Paris", "cr": ["Foto: A · CC BY-SA 4.0"]]))
        #expect(y.offiziell && !y.demo && y.fotoNachweis == ["Foto: A · CC BY-SA 4.0"])
    }
}
