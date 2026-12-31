import Foundation
import Testing
@testable import YovamoKern

@Suite("Sichtbarkeit wie setVis/pubPrompt/cmCol/recCollect der Web-App")
struct SichtbarkeitTests {
    /// Ort a (besucht über den zweiten Besuch a2), Ort b (nicht besucht), Fotos f1 (privat), f2, f3
    static let reise = try! JSONWert(jsonText: """
    {"name":"Berlin","places":{
      "a":{"id":"a","n":"Museum","c":"sight","la":52.5,"lo":13.4,"addr":"Str. 1"},
      "a2":{"id":"a2","n":"Museum","of":"a","la":52.5,"lo":13.4},
      "b":{"id":"b","n":"Café","la":52.4,"lo":13.3},
      "h":{"id":"h","n":"Hotel","k":"hotel","la":52.4,"lo":13.3}},
     "done":{"a2":1},
     "photos":{"a":["f1","f2"],"a2":["f3"]},
     "privPh":{"f1":1},
     "notes":{"a":"Toll"},
     "rateU":{"ich":{"a":"2"}},
     "journal":{"2027-05-10":{"hl":"Museum"}}}
    """)

    /// Listen-Link: private Orte (auch weitere Besuche) kommen nie hinein
    @Test func linkOhnePrivateOrte() throws {
        var o = try #require(Self.reise.objekt)
        o["privP"] = .objekt(["a": .zahl(1)])
        let roh = JSONWert.objekt(o)
        let orte = Reise(id: "r", roh: roh).orte.values.sorted { $0.id < $1.id }
        #expect(Set(Sichtbarkeit.fuerLink(orte, roh).map(\.id)) == ["b", "h"])
        #expect(Sichtbarkeit.fuerLink(orte, Self.reise).count == orte.count)
    }

    @Test func stufenUndBesuche() {
        let r = Self.reise
        #expect(Sichtbarkeit.wurzel(r, "a2") == "a")
        #expect(Sichtbarkeit.besuche(r, "a2") == ["a", "a2"])
        #expect(Sichtbarkeit.stufe(r, ort: "a") == .reise)
        #expect(Sichtbarkeit.besucht(r, ort: "a"))
        #expect(!Sichtbarkeit.besucht(r, ort: "b"))
        #expect(Sichtbarkeit.fotosAlle(r, ort: "a2") == ["f1", "f2", "f3"])
        #expect(Sichtbarkeit.notiz(r, ort: "a2") == "Toll")
    }

    @Test func nachfragen() {
        let r = Self.reise
        #expect(Sichtbarkeit.nachfrage(r, ort: "b", neu: .freunde) == .nichtBesucht)
        #expect(Sichtbarkeit.nachfrage(r, ort: "a", neu: .freunde) == .auswaehlen(alle: false))
        #expect(Sichtbarkeit.nachfrage(r, ort: "a", neu: .alle) == .auswaehlen(alle: true))
        #expect(Sichtbarkeit.nachfrage(r, ort: "a", neu: .reise) == .keine)
        #expect(Sichtbarkeit.nachfrage(r, ort: "b", neu: .privat) == .keine)
        let p = Sichtbarkeit.setzen(r, ort: "b", neu: .privat, von: "ich")
        if case .bestaetigen(let t, _, _) = Sichtbarkeit.nachfrage(p, ort: "b", neu: .reise) { #expect(t == "Privat aufheben?") }
        else { Issue.record("Rückfrage fehlt") }
        let f = Sichtbarkeit.setzen(r, ort: "a", neu: .freunde, von: "ich")
        if case .bestaetigen(let t, _, _) = Sichtbarkeit.nachfrage(f, ort: "a", neu: .alle) { #expect(t == "Öffentlich zeigen?") }
        else { Issue.record("Rückfrage fehlt") }
    }

    @Test func veroeffentlichenMitAuswahl() {
        let r = Self.reise
        var a = Sichtbarkeit.auswahl(r, ort: "a2")
        #expect(a.fotos == ["f2", "f3"])
        #expect(a.privateAusgeblendet)
        #expect(a.notiz == "Toll" && !a.notizAn)
        a.gewaehlt = ["f3"]; a.notizAn = true
        let v = Sichtbarkeit.setzen(r, ort: "a2", neu: .alle, von: "ich", auswahl: a)
        #expect(Sichtbarkeit.stufe(v, ort: "a2") == .alle)
        #expect(v["pubP"]?["a"]?.text == "ich")
        #expect(v["pubItem"]?["ph:f3"] != nil && v["pubItem"]?["ph:f2"] == nil && v["pubItem"]?["n:a"] != nil)
        // privat räumt die Veröffentlichung ab (auch an Besuchen)
        let p = Sichtbarkeit.setzen(v, ort: "a", neu: .privat, von: "ich")
        #expect(Sichtbarkeit.stufe(p, ort: "a2") == .privat)
        #expect(p["pubP"]?["a"] == nil && p["pubA"]?["a"] == nil && p["privP"]?["a"] != nil)
        #expect(Sichtbarkeit.fotoPrivat(p, foto: "f2"))
        #expect(Sichtbarkeit.kommentarSammlung(p, pid: "a2") == "pcomments")
        #expect(Sichtbarkeit.kommentarSammlung(p, pid: "ph:f3") == "pcomments")
        #expect(Sichtbarkeit.kommentarSammlung(r, pid: "ph:f1") == "pcomments")
        #expect(Sichtbarkeit.kommentarSammlung(r, pid: "ph:f2") == "comments")
    }

    @Test func inhalteNieSichtbarerAlsDerOrt() {
        let r = Self.reise
        #expect(Sichtbarkeit.inhaltSperre(r, ort: "a", neu: .freunde) != nil)
        #expect(Sichtbarkeit.inhaltSetzen(r, .foto("f2"), ort: "a", neu: .freunde) == r)
        let p = Sichtbarkeit.inhaltSetzen(r, .notiz, ort: "a2", neu: .privat)
        #expect(p["privN"]?["a"] != nil)
        #expect(Sichtbarkeit.inhaltStufe(p, .notiz, ort: "a") == .privat)
        let f = Sichtbarkeit.setzen(r, ort: "a", neu: .alle, von: "ich")
        let g = Sichtbarkeit.inhaltSetzen(f, .foto("f2"), ort: "a", neu: .freunde)
        #expect(Sichtbarkeit.inhaltStufe(g, .foto("f2"), ort: "a") == .freunde)
        #expect(Sichtbarkeit.inhaltStufe(Sichtbarkeit.setzen(g, ort: "a", neu: .reise, von: "ich"), .foto("f2"), ort: "a") == .reise)
    }

    @Test func teilenMitBeobachtern() {
        var o = Self.reise.objekt!
        o["privTo"] = .objekt(["ph:f1": .liste([.text("bea")]), "p:b": .liste([.text("bob")])])
        o["photos"] = .objekt(["a": .liste([.text("f1"), .text("f2")]), "b": .liste([.text("f9")])])
        o["privP"] = .objekt(["b": .zahl(1)])
        let r = JSONWert.objekt(o)
        #expect(Sichtbarkeit.fotoTeilenMit(r, foto: "f1") == ["bea"])
        #expect(Sichtbarkeit.fotoTeilenMit(r, foto: "f9") == ["bob"])
        #expect(Sichtbarkeit.fotoTeilenMit(r, foto: "f2") == [])
    }

    @Test func kommentarKopien() {
        let r = Sichtbarkeit.setzen(Self.reise, ort: "a", neu: .freunde, von: "ich")
        let k = [
            Sichtbarkeit.Kommentar(id: "k2", pid: "a2", text: "Zwei", at: 20, by: "ich", sammlung: "comments", teilen: true),
            Sichtbarkeit.Kommentar(id: "k1", pid: "a", text: "Eins", at: 10, by: "du", sammlung: "comments", teilen: true),
            Sichtbarkeit.Kommentar(id: "k3", pid: "a", text: "Nein", at: 5, by: "du", sammlung: "comments", teilen: false),
            Sichtbarkeit.Kommentar(id: "k4", pid: "ph:f2", text: "Foto", at: 5, by: "du", sammlung: "comments", teilen: true),
            Sichtbarkeit.Kommentar(id: "k5", pid: "b", text: "Café", at: 5, by: "du", sammlung: "comments", teilen: true),
        ]
        let cm = Sichtbarkeit.pubCm(r, kommentare: k) { $0 == "ich" ? "Ich" : "Du" }
        #expect(cm.objekt?.keys.sorted() == ["a"])
        #expect(cm["a"]?.liste?.compactMap { $0["id"]?.text } == ["k1", "k2"])
        #expect(cm["a"]?.liste?.first?["name"]?.text == "Du")
        let neu = Sichtbarkeit.mitPubCm(r, cm)
        #expect(Sichtbarkeit.mitPubCm(neu, cm) == neu)
    }

    @Test func empfehlungNurBesuchtUndSelbstVeroeffentlicht() {
        let r = Self.reise
        #expect(Sichtbarkeit.empfehlung(r, reise: "t-1!", ort: "a", ich: "ich", besitzer: "ich") == nil)
        var a = Sichtbarkeit.auswahl(r, ort: "a"); a.gewaehlt = ["f2", "f3"]; a.notizAn = true
        let v = Sichtbarkeit.setzen(r, ort: "a", neu: .alle, von: "ich", auswahl: a)
        let e = Sichtbarkeit.empfehlung(v, reise: "t-1!", ort: "a2", ich: "ich", besitzer: "ich")
        #expect(e?.schluessel == "t-1_a")
        #expect(e?.fotos == ["f2", "f3"])
        #expect(e?.note == "Toll")
        #expect(e?.hl == true && e?.alle == true)
        #expect(e?.rating == .text("2"))
        // von jemand anderem veröffentlicht → nicht meine Empfehlung
        #expect(Sichtbarkeit.empfehlung(v, reise: "t", ort: "a", ich: "du", besitzer: "ich") == nil)
        #expect(Sichtbarkeit.empfehlung(Sichtbarkeit.setzen(r, ort: "b", neu: .freunde, von: "ich"), reise: "t", ort: "b", ich: "ich", besitzer: "ich") == nil)
        let d = Sichtbarkeit.oeffentlichDok(e!, ich: "ich", name: "Ich", bilder: ["st:1", "st:2", "st:3", "st:4", "st:5"], jetzt: 1)
        #expect(d["photos"]?.liste?.count == 4)
        #expect(Set(d.keys).isSubset(of: ["by", "name", "n", "c", "la", "lo", "gh", "addr", "rating", "hl", "note", "photos", "at"]))
        #expect(Sichtbarkeit.bildOrdner(ich: "ich", schluessel: "t-1_a", alle: true) == "pub/ich/t-1_a_")
    }

    @Test func geohashWieWeb() {
        #expect(Sichtbarkeit.geohash(52.52, 13.405) == "u33dc0c")
        #expect(Sichtbarkeit.geohash(-33.8688, 151.2093) == "r3gx2f7")
        #expect(Sichtbarkeit.geohash(40.7128, -74.006) == "dr5regw")
    }

    @Test func highlightNieSichtbarerAlsOriginal() {
        let r = Self.reise
        #expect(Sichtbarkeit.highlightStufe(r, ort: "a", foto: "f2", ich: "ich", besitzer: "ich") == 0)
        var a = Sichtbarkeit.auswahl(r, ort: "a"); a.gewaehlt = ["f2"]
        let f = Sichtbarkeit.setzen(r, ort: "a", neu: .freunde, von: "ich", auswahl: a)
        #expect(Sichtbarkeit.highlightStufe(f, ort: "a", foto: "f2", ich: "ich", besitzer: "ich") == 1)
        #expect(Sichtbarkeit.highlightStufe(f, ort: "a2", foto: "f3", ich: "ich", besitzer: "ich") == 0)
        #expect(Sichtbarkeit.highlightStufe(f, ort: "a", foto: "f2", ich: "du", besitzer: "ich") == 0)
        let g = Sichtbarkeit.setzen(r, ort: "a", neu: .alle, von: "ich", auswahl: a)
        #expect(Sichtbarkeit.highlightStufe(g, ort: "a", foto: "f2", ich: "ich", besitzer: "ich") == 2)
        let l = Sichtbarkeit.reiseFotos(r, ich: "ich", besitzer: "ich")
        #expect(l.count == 3 && l.allSatisfy { $0.name == "Museum" } && l.allSatisfy(\.top))
    }

    @Test func entdeckenGebiet() {
        let z = EntdeckenListe.zellen(52.52, 13.405)
        #expect(z.count == 9 && z.contains("u33d"))
        let m = EntdeckenListe.reiseMitte(Self.reise)
        #expect(m != nil && abs(m!.0 - 52.46) < 0.05)
        #expect(EntdeckenListe.reiseMitte(.objekt([:])) == nil)
    }
}

@Suite("Spot-Kennung wie die Web-App")
struct SpotTests {
    @Test func hashWieJavaScript() {
        // Werte aus Node: hash53(...) der Web-App
        #expect(Spot.hash53("dr5rsp|katzde") == "1i0dtois4ej")
        #expect(Spot.hash53("u33dc0|kioskz") == "176o7rjdeqh")
        #expect(Spot.hash53("äb") == "s2bhnlp95s")
        #expect(Spot.schluessel("Café Zé’s Bar") == "cafeze")
    }
}

@Suite("Durchschnitt der Bewertungen wie dcAvg")
struct BewertungDurchschnittTests {
    @Test func naechsteStufe() {
        #expect(Bewertung.durchschnitt([nil, nil]) == nil)
        let a = Bewertung.durchschnitt([1, 1, nil])
        #expect(a?.code == 1)
        #expect(a?.anzahl == 2)
        // Outstanding (7) + Okay (3) = 5 → Very Good
        #expect(Bewertung.durchschnitt([1, 4])?.code == 6)
        #expect(Bewertung.farbe(8) == 0xFF3B30)
    }
}
