import Foundation
import Testing
@testable import YovamoKern

@Suite("Reise schreiben")
struct ReiseSchreibenTests {
    static func j(_ s: String) throws -> JSONWert { try JSONWert(jsonText: s) }

    @Test func dreiwegeBehaeltBeideSeitenUndUnbekanntes() throws {
        let b = try Self.j(#"{"name":"A","done":{"p1":true},"order":{"d1":["p1","p2"]},"x":{"y":1},"updatedAt":1}"#)
        // lokal: p2 abgehakt
        let l = try Self.j(#"{"name":"A","done":{"p1":true,"p2":true},"order":{"d1":["p1","p2"]},"x":{"y":1},"updatedAt":5}"#)
        // fern: Name geändert, p3 eingeplant, neuer unbekannter Schlüssel
        let r = try Self.j(#"{"name":"B","done":{"p1":true},"order":{"d1":["p1","p2","p3"]},"x":{"y":1},"neu":[1,2],"updatedAt":3}"#)
        let m = ReiseAbgleich.dreiwege(basis: b, lokal: l, fern: r)
        #expect(m["name"]?.text == "B")
        #expect(m["done"]?["p2"]?.istWahr == true)
        #expect(m["order"]?["d1"]?.textListe == ["p1", "p2", "p3"])
        #expect(m["neu"] == .liste([.zahl(1), .zahl(2)]))
        #expect(m["x"]?["y"]?.zahl == 1)
        #expect(m["updatedAt"]?.zahl == 5)
    }

    @Test func reihenfolgeBeiKonflikt() throws {
        let b = try Self.j(#"{"order":{"d":["a","b","c"]},"updatedAt":1}"#)
        let l = try Self.j(#"{"order":{"d":["c","a","b"]},"updatedAt":9}"#)      // umsortiert
        let r = try Self.j(#"{"order":{"d":["a","c","n"]},"updatedAt":2}"#)      // b entfernt, n neu
        let m = ReiseAbgleich.dreiwege(basis: b, lokal: l, fern: r)
        #expect(m["order"]?["d"]?.textListe == ["c", "a", "n"])
    }

    @Test func fernGewinntBeiGleichemEintragWennNeuer() throws {
        let b = try Self.j(#"{"times":{"p":"10:00"},"updatedAt":1}"#)
        let l = try Self.j(#"{"times":{"p":"11:00"},"updatedAt":2}"#)
        let r = try Self.j(#"{"times":{"p":"12:00"},"updatedAt":3}"#)
        #expect(ReiseAbgleich.dreiwege(basis: b, lokal: l, fern: r)["times"]?["p"]?.text == "12:00")
    }

    /// Wie der Web-Test „Gleichzeitig bearbeitet …“ (v1260): zwei Personen am selben Ort, Tag und an den Unterkünften
    @Test func gleichzeitigBearbeitetBleibtBeides() throws {
        let b = try Self.j(#"{"places":{"p1":{"n":"Katz","c":"essen"},"p2":{"n":"alt"},"p7":{"n":"weg"}},"journal":{"d":{"text":"Basis"}},"hotels":[{"id":"h","n":"Hotel"}],"pubItem":{"n":{"p1":1},"ph":{}}}"#)
        let l = try Self.j(#"{"places":{"p1":{"n":"Katz","c":"essen","addr":"Neu"},"p2":{"n":"links"}},"journal":{"d":{"text":"Basis","hl":"p1"}},"hotels":[{"id":"h","n":"Hotel"},{"id":"hA","n":"A"}],"pubP":{"p4":1},"pubItem":{"n":{"p1":1,"p2":1},"ph":{}},"updatedAt":2}"#)
        let r = try Self.j(#"{"places":{"p1":{"n":"Katz's","c":"cafe"},"p2":{"n":"rechts"},"p7":{"n":"weg"}},"journal":{"d":{"text":"Text von B"}},"hotels":[{"id":"h","n":"Hotel Neu"},{"id":"hB","n":"B"}],"pubP":{"p5":1},"pubItem":{"n":{},"ph":{"ph_a":1}},"updatedAt":1}"#)
        for m in [ReiseAbgleich.dreiwege(basis: b, lokal: l, fern: r), ReiseAbgleich.dreiwege(basis: b, lokal: r, fern: l)] {
            #expect(m["places"]?["p1"] == (try Self.j(#"{"n":"Katz's","c":"cafe","addr":"Neu"}"#)))
            #expect(m["places"]?["p2"]?["n"]?.text == "links")       // echter Konflikt: der jüngere Stand gewinnt
            #expect(m["places"]?["p7"] == nil)
            #expect(m["journal"]?["d"] == (try Self.j(#"{"text":"Text von B","hl":"p1"}"#)))
            #expect(Set((m["hotels"]?.liste ?? []).compactMap { $0["n"]?.text }) == ["Hotel Neu", "A", "B"])
            #expect(Set((m["pubP"]?.objekt ?? [:]).keys) == ["p4", "p5"])
            #expect(m["pubItem"] == (try Self.j(#"{"n":{"p2":1},"ph":{"ph_a":1}}"#)))
        }
    }

    @Test func fotosBeiderPersonenBleiben() throws {
        let b = try Self.j(#"{"photos":{"p":["a","b"]},"updatedAt":1}"#)
        let l = try Self.j(#"{"photos":{"p":["a","b","l"]},"updatedAt":3}"#)
        let r = try Self.j(#"{"photos":{"p":["b","r"]},"updatedAt":2}"#)     // a gelöscht, r neu
        #expect(ReiseAbgleich.dreiwege(basis: b, lokal: l, fern: r)["photos"]?["p"]?.textListe == ["b", "l", "r"])
    }

    @Test func zeitstempelImmerNeuer() {
        #expect(ReiseAbgleich.zeitstempel(jetzt: 1000.7, reise: 2000, privat: 1500) == 2001)
        #expect(ReiseAbgleich.zeitstempel(jetzt: 5000, reise: 2000, privat: 1500) == 5000)
    }

    @Test func fernStandNieOhnePrivates() throws {
        let p = try Self.j(#"{"a":1}"#), q = try Self.j(#"{"a":2}"#)
        #expect(ReiseAbgleich.fernStand(oeffentlich: p, oeffentlichZeit: 5, privat: q, privatZeit: 5, privatDa: true) == q)
        #expect(ReiseAbgleich.fernStand(oeffentlich: p, oeffentlichZeit: 6, privat: q, privatZeit: 5, privatDa: true) == nil)
        #expect(ReiseAbgleich.fernStand(oeffentlich: p, oeffentlichZeit: 6, privat: nil, privatZeit: 0, privatDa: false) == p)
    }

    @Test func ortszeitNurWaehrendDerReise() throws {
        let r = try Self.j(#"{"start":"2027-05-01","end":"2027-05-05"}"#)
        #expect(ReiseAbgleich.mitOrtszeit(r, heute: "2027-05-02", minutenOst: 60)["tzo"]?.zahl == 60)
        #expect(ReiseAbgleich.mitOrtszeit(r, heute: "2027-06-02", minutenOst: 60)["tzo"] == nil)
    }

    @Test func abhakenRueckt() throws {
        let r = try Self.j(#"{"done":{"a":true},"order":{"d":["a","b","c"]},"keep":"x"}"#)
        let n = ReiseAenderung.erledigt(ort: "c", an: true).anwenden(auf: r)
        #expect(n["order"]?["d"]?.textListe == ["a", "c", "b"])
        #expect(n["done"]?["c"]?.istWahr == true)
        #expect(n["keep"]?.text == "x")
        let z = ReiseAenderung.erledigt(ort: "c", an: false).anwenden(auf: n)
        #expect(z["done"]?["c"] == nil)
    }

    @Test func wegartErsetztAltenSchluessel() throws {
        let r = try Self.j(#"{"legMode":{"d|a>b":"car","d|>c":"walk"}}"#)
        let n = ReiseAenderung.wegart(tag: "d", nach: "b", art: .oepnv).anwenden(auf: r)
        #expect(n["legMode"]?.objekt == ["d|>b": .text("oepnv"), "d|>c": .text("walk")])
        #expect(Reise(id: "t", roh: n).wegart(tag: "d", nach: "b") == .oepnv)
    }

    @Test func zielVerkehr() throws {
        let r = try Self.j(#"{"orte":[{"id":"z1","n":"A"},{"id":"z2","n":"B","nn":2}]}"#)
        let n = ReiseAenderung.zielVerkehr(index: 1, verkehr: .bus).anwenden(auf: r)
        #expect(n["orte"]?.liste?[1]["v"]?.text == "bus")
        #expect(n["orte"]?.liste?[1]["nn"]?.zahl == 2)
        #expect(ReiseAenderung.zielVerkehr(index: 5, verkehr: .bus).anwenden(auf: r) == r)
    }

    /// Hinreise/Abreise (Planer „Reisefaden“, 20.12.2026): eigene Felder der Reise, Ziele bleiben unberührt
    @Test func anAbreiseVerkehr() throws {
        let r = try Self.j(#"{"orte":[{"id":"z1","n":"A"},{"id":"z2","n":"B","v":"car"}]}"#)
        let n = ReiseAenderung.anAbreiseVerkehr(abreise: false, verkehr: .zug).anwenden(auf: r)
        #expect(n["hinv"]?.text == "train" && n["abv"] == nil)
        #expect(n["orte"] == r["orte"])
        let m = ReiseAenderung.anAbreiseVerkehr(abreise: true, verkehr: .flug).anwenden(auf: n)
        #expect(m["hinv"]?.text == "train" && m["abv"]?.text == "plane")
        let reise = Reise(id: "t", roh: m)
        #expect(reise.hinVerkehr == .zug && reise.abVerkehr == .flug)
        #expect(Reise(id: "t", roh: r).hinVerkehr == nil)
    }

    /// Web-App und iPhone ändern gleichzeitig: Web setzt Uhrzeit von p1, hakt p2 ab, ergänzt einen neuen Schlüssel;
    /// iPhone hakt p3 ab und wählt ÖPNV. Alles bleibt erhalten, privates (`privP`, `stayB`) und Unbekanntes auch.
    @Test func gleichzeitigWebUndIphone() throws {
        let basis = try Self.j(#"{"name":"R","places":{"p1":{"n":"A"},"p2":{"n":"B"},"p3":{"n":"C"}},"order":{"d":["p1","p2","p3"]},"done":{},"times":{},"privP":{"p2":1},"stayB":{"h1":{"pr":"120 €"}},"zukunft":{"k":[1,{"x":null}]},"updatedAt":10}"#)
        let iphone = ReiseAenderung.wegart(tag: "d", nach: "p3", art: .oepnv)
            .anwenden(auf: ReiseAenderung.erledigt(ort: "p3", an: true).anwenden(auf: basis))
        let web = try Self.j(#"{"name":"R","places":{"p1":{"n":"A"},"p2":{"n":"B"},"p3":{"n":"C"}},"order":{"d":["p2","p1","p3"]},"done":{"p2":true},"times":{"p1":"09:30"},"privP":{"p2":1},"stayB":{"h1":{"pr":"120 €"}},"zukunft":{"k":[1,{"x":null}]},"neuWeb":"ja","updatedAt":20}"#)
        var lokal = iphone
        if case .objekt(var o) = lokal { o["updatedAt"] = .zahl(30); lokal = .objekt(o) }
        let m = ReiseAbgleich.dreiwege(basis: basis, lokal: lokal, fern: web)
        #expect(m["done"]?["p2"]?.istWahr == true)
        #expect(m["done"]?["p3"]?.istWahr == true)
        #expect(m["times"]?["p1"]?.text == "09:30")
        #expect(m["legMode"]?["d|>p3"]?.text == "oepnv")
        #expect(m["neuWeb"]?.text == "ja")
        #expect(m["privP"]?["p2"]?.zahl == 1)
        #expect(m["stayB"]?["h1"]?["pr"]?.text == "120 €")
        #expect(m["zukunft"] == basis["zukunft"])
        // beide haben die Reihenfolge geändert: iPhone ist neuer, Web-Reihenfolge verliert, aber nichts fehlt
        #expect(Set(m["order"]?["d"]?.textListe ?? []) == ["p1", "p2", "p3"])
        // Text hin und zurück verlustfrei
        #expect(try JSONWert(jsonText: m.jsonText()) == m)
    }

    /// Nur der öffentliche Teil ist neuer als priv/data → nicht schreiben (private Teile wären weg)
    @Test func nurReiseNeuerWirdNichtGeschrieben() throws {
        let pub = try Self.j(#"{"name":"R","updatedAt":50}"#)
        let priv = try Self.j(#"{"name":"R","privP":{"p":1},"updatedAt":40}"#)
        #expect(ReiseAbgleich.fernStand(oeffentlich: pub, oeffentlichZeit: 50, privat: priv, privatZeit: 40, privatDa: true) == nil)
        // priv/data da, aber leer/kaputt → ebenfalls nicht schreiben
        #expect(ReiseAbgleich.fernStand(oeffentlich: pub, oeffentlichZeit: 50, privat: nil, privatZeit: 60, privatDa: true) == nil)
    }

    /// D1: Firestore nimmt höchstens 1 MiB je Dokument; gezählt werden Bytes, nicht Zeichen
    @Test func zuGrosseReiseWirdNichtGeschrieben() throws {
        let klein = try Self.j(#"{"name":"R"}"#)
        #expect(try ReiseGroesse.geprueft(klein) == klein)
        let gross = JSONWert.objekt(["name": .text("R"), "notes": .objekt(["x": .text(String(repeating: "ü", count: 480_000))])])
        #expect(throws: ReiseSchreibFehler.zuGross) { try ReiseGroesse.geprueft(gross) }
        #expect(ReiseSchreibFehler.zuGross.errorDescription?.contains("zu groß") == true)
    }
}
