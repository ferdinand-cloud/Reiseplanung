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
