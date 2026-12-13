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
