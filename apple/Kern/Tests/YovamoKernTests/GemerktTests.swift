import Foundation
import Testing
@testable import YovamoKern

/// Gemerkt wie die Web-App (wishes/parkedWishes/gmAll, setPark, placePurge, dsPlan/dsApply)
@Suite("Gemerkt")
struct GemerktTests {
    static func j(_ s: String) throws -> JSONWert { try JSONWert(jsonText: s) }

    /// Lissabon 3 Tage; Belém eingeplant, zwei offene in der Stadt, einer zurückgestellt, ein Hotel, ein Platzhalter, ein Besuch
    static func reise() throws -> JSONWert {
        try j(#"""
        {"id":"t","name":"Lissabon","start":"2026-05-01","end":"2026-05-03",
         "orte":[{"id":"a","n":"Lissabon","from":"2026-05-01","to":"2026-05-03","la":38.72,"lo":-9.14}],
         "lists":[{"id":"l_main","name":"Wunschliste"}],
         "places":{"p1":{"id":"p1","n":"Belém","c":"sight","la":38.6916,"lo":-9.2160},
                   "w1":{"id":"w1","n":"Time Out Market","c":"essen","la":38.7069,"lo":-9.1458,"note":"Mittag"},
                   "w2":{"id":"w2","n":"Miradouro da Graça","c":"aussicht","la":38.7167,"lo":-9.1310},
                   "w3":{"id":"w3","n":"Pastéis","c":"cafe","la":38.6975,"lo":-9.2065,"park":1},
                   "h":{"id":"h","n":"Hotel","c":"hotel","la":38.71,"lo":-9.14},
                   "s":{"id":"s","n":"Abendessen","k":"slot"},
                   "v":{"id":"v","n":"Belém","of":"p1"}},
         "order":{"2026-05-01":["p1"],"2026-05-02":["v"]},
         "done":{"p1":true},"photos":{"p1":["f1"]},"capt":{"f1":"Turm"},"cover":{"ph":"f1"},
         "rateU":{"u1":{"p1":1,"w1":2}},
         "legMode":{"2026-05-01|>p1":"walk","p1>w1":"car","w1>w2":"walk"},
         "zz":1}
        """#)
    }

    @Test func standJeListe() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        #expect(r.gemerkt(.offen).map(\.id) == ["w2", "w1"])           // Miradouro vor Time Out (Name)
        #expect(r.gemerkt(.eingeplant).map(\.id) == ["p1"])
        #expect(r.gemerkt(.zurueckgestellt).map(\.id) == ["w3"])
        #expect(Gemerkt.passt(r.orte["w1"]!, suche: "mittag"))
        #expect(Gemerkt.passt(r.orte["w3"]!, suche: "pasteis"))         // ohne Akzent
        #expect(!Gemerkt.passt(r.orte["w2"]!, suche: "market"))
    }

    @Test func zurueckstellenUndZurueck() throws {
        let roh = try Self.reise()
        let a = ReiseAenderung.gemerkt(.zurueckstellen(ort: "w1", an: true)).anwenden(auf: roh)
        #expect(a["places"]?["w1"]?["park"]?.zahl == 1)
        let b = ReiseAenderung.gemerkt(.zurueckstellen(ort: "w3", an: false)).anwenden(auf: roh)
        #expect(b["places"]?["w3"]?["park"] == nil)
        #expect(b["zz"]?.zahl == 1)
    }

    @Test func loeschenRaeumtAllesAuf() throws {
        let n = ReiseAenderung.gemerkt(.loeschen(ort: "p1")).anwenden(auf: try Self.reise())
        #expect(n["places"]?["p1"] == nil)
        #expect(n["order"]?["2026-05-01"]?.textListe == [])
        #expect(n["done"]?["p1"] == nil)
        #expect(n["photos"]?["p1"] == nil)
        #expect(n["capt"]?["f1"] == nil)
        #expect(n["cover"] == nil)
        #expect(n["rateU"]?["u1"]?["p1"] == nil)
        #expect(n["rateU"]?["u1"]?["w1"]?.zahl == 2)
        #expect(n["legMode"]?["2026-05-01|>p1"] == nil)
        #expect(n["legMode"]?["p1>w1"] == nil)
        #expect(n["legMode"]?["w1>w2"]?.text == "walk")
        #expect(n["zz"]?.zahl == 1)
    }

    /// „Rückgängig“ nach dem Löschen (Ferdinand 20.12.2026: Löschen ohne Nachfrage wie im Web)
    @Test func zurueckholenNachLoeschen() throws {
        let roh = try Self.reise()
        let weg = ReiseAenderung.gemerkt(.loeschen(ort: "p1")).anwenden(auf: roh)
        #expect(ReiseAenderung.gemerkt(.zurueckholen(ort: "p1", aus: roh)).anwenden(auf: weg) == roh)
        // was inzwischen dazukam, bleibt; der Ort steht wieder hinter seinem Vorgänger
        var o = try #require(roh.objekt)
        o["order"] = try Self.j(#"{"2026-05-01":["w1","p1","w2"],"2026-05-02":["v"]}"#)
        let vorher = JSONWert.objekt(o)
        let ohne = ReiseAenderung.gemerkt(.loeschen(ort: "p1")).anwenden(auf: vorher)
        let dazu = ReiseAenderung.einplanen(ort: "w3", tag: "2026-05-01").anwenden(auf: ohne)
        let z = ReiseAenderung.gemerkt(.zurueckholen(ort: "p1", aus: vorher)).anwenden(auf: dazu)
        let folge = z["order"]?["2026-05-01"]?.textListe ?? []
        #expect(Set(folge) == ["w1", "p1", "w2", "w3"])
        #expect(folge.firstIndex(of: "p1") == (folge.firstIndex(of: "w1") ?? -9) + 1)
        #expect(z["places"]?["p1"]?["n"]?.text == "Belém")
        #expect(z["legMode"]?["p1>w1"]?.text == "car")
        // zweimal zurückholen ändert nichts mehr
        #expect(ReiseAenderung.gemerkt(.zurueckholen(ort: "p1", aus: vorher)).anwenden(auf: z) == z)
    }

    @Test func zurueckholenPlatzhalter() throws {
        var o = try #require(try Self.reise().objekt)
        o["order"] = try Self.j(#"{"2026-05-01":["p1","s"],"2026-05-02":["v"]}"#)
        o["times"] = try Self.j(#"{"s":"19:00"}"#)
        let vorher = JSONWert.objekt(o)
        let weg = ReiseAenderung.platzhalterLoeschen(platzhalter: "s").anwenden(auf: vorher)
        #expect(weg["places"]?["s"] == nil)
        #expect(ReiseAenderung.gemerkt(.zurueckholen(ort: "s", aus: vorher)).anwenden(auf: weg) == vorher)
    }

    @Test func verteilenNachNaehe() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let pool = r.gemerkt(.offen) + r.gemerkt(.zurueckgestellt)
        let v = r.gemerktVerteilen(pool, heute: "2026-04-01")
        #expect(v.flatMap(\.orte).count == 3)
        #expect(Set(v.flatMap(\.orte).map(\.id)) == ["w1", "w2", "w3"])
        // Pastéis liegt bei Belém (Tag 1)
        #expect(v.first { $0.orte.contains { $0.id == "w3" } }?.tag.schluessel == "2026-05-01")
        let n = ReiseAenderung.gemerkt(v.alsAenderung).anwenden(auf: r.roh)
        let r2 = Reise(id: "t", roh: n)
        #expect(r2.gemerkt(.offen).isEmpty)
        #expect(r2.gemerkt(.zurueckgestellt).isEmpty)                   // park fällt beim Einplanen weg
        #expect(r2.gemerkt(.eingeplant).count == 4)
        #expect(n["order"]?["2026-05-01"]?.textListe.first == "p1")      // vorhandene Stopps bleiben vorn
    }

    @Test func verteilenNurAbHeute() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let v = r.gemerktVerteilen(r.gemerkt(.offen), heute: "2026-05-03")
        #expect(v.map(\.tag.schluessel) == ["2026-05-03"])
        #expect(r.gemerktVerteilen(r.gemerkt(.offen), heute: "2026-06-01").isEmpty)
    }

    @Test func anlegenMitListeUndOhneDoppelte() throws {
        let neu = [GemerktNeu(id: "n1", eintrag: try Self.j(#"{"n":"Neu","c":"bar","la":38.7,"lo":-9.1,"zl":"z/w"}"#)),
                   GemerktNeu(id: "w1", eintrag: try Self.j(#"{"n":"Überschreiben"}"#))]
        let n = ReiseAenderung.gemerkt(.anlegen(neu)).anwenden(auf: try Self.reise())
        #expect(n["places"]?["n1"]?["list"]?.text == "l_main")
        #expect(n["places"]?["n1"]?["zl"]?.text == "z/w")
        #expect(n["places"]?["n1"]?["note"]?.text == "")
        #expect(n["places"]?["w1"]?["n"]?.text == "Time Out Market")
    }

    @Test func abschnitteNachKategorieUndZiel() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let k = r.gemerktAbschnitte(r.gemerkt(.offen), ordnung: .kategorie, tag: nil)
        #expect(k.map(\.titel) == ["essen", "aussicht"])
        let z = r.gemerktAbschnitte(r.gemerkt(.offen), ordnung: .ziel, tag: nil)
        #expect(z.map(\.titel) == ["Lissabon"])
        // Entfernung zum Tag 1 (Belém): Time Out näher als Graça
        let e = r.gemerktAbschnitte(r.gemerkt(.offen), ordnung: .entfernung, tag: "2026-05-01")
        #expect(e.first?.orte.map(\.id) == ["w1", "w2"])
    }

    /// Ordnen nach Tag (Ferdinand 20.12.2026): eingeplant unter „Tag n“, offen unter „Nah an Tag n“
    @Test func abschnitteNachTag() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let e = r.gemerktAbschnitte(r.gemerkt(.eingeplant), ordnung: .tag, tag: nil)
        #expect(e.map(\.titel) == ["Tag 1"])
        #expect(e.first?.id == "t:2026-05-01")
        #expect(e.first?.orte.map(\.id) == ["p1"])
        let o = r.gemerktAbschnitte(r.gemerkt(.offen), ordnung: .tag, tag: nil)
        #expect(o.allSatisfy { $0.titel.hasPrefix("Nah an Tag ") && $0.id.hasPrefix("n:") })
        #expect(o.flatMap { $0.orte.map(\.id) }.sorted() == ["w1", "w2"])
        #expect(GemerktOrdnung.tag.titel == "Tag")
    }

    @Test func abschnitteNachBezirk() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let offen = r.gemerkt(.offen)
        // w2 ohne Bezirk → „Ohne Bezirk“ zuletzt
        let b = r.gemerktAbschnitte(offen, ordnung: .bezirk, tag: "2026-05-01") { $0.id == "w1" ? "Cais do Sodré" : nil }
        #expect(b.map(\.titel) == ["Cais do Sodré", "Ohne Bezirk"])
        #expect(b.first?.orte.map(\.id) == ["w1"])
    }

    @Test func wegSchluessel() {
        #expect(GemerktAenderung.wegTeile("2026-05-01|>p1") == ["2026-05-01", "p1"])
        #expect(GemerktAenderung.wegTeile("a>b") == ["a", "b"])
    }

    // MARK: Ziele

    static func ziel() throws -> Reise {
        Reise(id: "z1", roh: try j(#"""
        {"id":"z1","name":"Lissabon","ziel":1,"start":"","end":"",
         "orte":[{"id":"o1","n":"Lissabon","la":38.72,"lo":-9.14,"r":30000}],
         "lists":[{"id":"l_main","name":"Wunschliste"}],
         "places":{"z1w":{"id":"z1w","n":"LX Factory","c":"shop","la":38.7033,"lo":-9.1786},
                   "z2w":{"id":"z2w","n":"Time Out Market","c":"essen","la":38.70691,"lo":-9.14581}}}
        """#))
    }

    @Test func zielGebietUndGleich() throws {
        let z = try Self.ziel()
        #expect(GemerktZiele.zielFuer([z], Lage(breite: 38.75, laenge: -9.2))?.id == "z1")
        #expect(GemerktZiele.zielFuer([z], Lage(breite: 41.15, laenge: -8.61)) == nil)
        let bb = try Self.j(#"{"bb":[-9.3,38.6,-9.0,38.8]}"#)
        #expect(GemerktZiele.imGebiet(bb, Lage(breite: 38.81, laenge: -9.01)))   // Rand 0,02
        #expect(!GemerktZiele.imGebiet(bb, Lage(breite: 38.9, laenge: -9.01)))
        #expect(GemerktZiele.schluessel("Pastéis de Belém") == "pastei")
        #expect(GemerktZiele.finden([z], try Self.j(#"{"n":"Time Out Market Lisboa","la":38.7069,"lo":-9.1458}"#))?.ort == "z2w")
    }

    @Test func angebotOhneSchonVorhandene() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let a = GemerktZiele.angebot(fuer: r, ziele: [try Self.ziel()])
        #expect(a.map(\.ort.id) == ["z1w"])                                  // Time Out ist schon in der Reise
        var n = 0
        let neu = ReiseAenderung.gemerkt(GemerktZiele.uebernehmen(a, neueId: { n += 1; return "x\(n)" })).anwenden(auf: r.roh)
        #expect(neu["places"]?["x1"]?["zl"]?.text == "z1/z1w")
        #expect(neu["places"]?["x1"]?["c"]?.text == "shop")
        #expect(Reise(id: "t", roh: neu).gemerkt(.offen).count == 3)
    }

    @Test func neuesZielUndEintrag() throws {
        let g = GemerktZiele.gebiet(id: "o9", name: "Porto", Lage(breite: 41.1579, laenge: -8.6291))
        let z = GemerktZiele.neuesZiel(id: "z9", name: "Porto", gebiet: g)
        #expect(z["ziel"]?.zahl == 1)
        #expect(z["start"]?.text == "")
        #expect(z["opt"] == nil)
        #expect(z["orte"]?.liste?.first?["r"]?.zahl == 30000)
        #expect(z["lists"]?.liste?.first?["id"]?.text == "l_main")
        let e = GemerktZiele.eintrag(try Self.j(#"{"n":"Livraria Lello","c":"kultur","la":41.14692,"lo":-8.61484,"gid":"g1","src":"javascript:x"}"#),
                                     uid: "u1", nutzerName: "Ferdinand", jetzt: 5.7)
        #expect(e["by"]?.text == "u1")
        #expect(e["gid"]?.text == "g1")
        #expect(e["src"] == nil)
        #expect(e["at"]?.zahl == 5)
        let v = ReiseAenderung.gemerkt(.verknuepfen(ort: "w1", ziel: "z9/a")).anwenden(auf: try Self.reise())
        #expect(v["places"]?["w1"]?["zl"]?.text == "z9/a")
    }

    @Test func linkWieWebApp() throws {
        let r = Reise(id: "t", roh: try Self.reise())
        let u = try #require(GemerktTeilen.link(name: "Lissabon", von: "Ferdinand", orte: r.gemerkt(.offen)))
        let s = u.absoluteString
        #expect(s.hasPrefix("https://ferdinand-cloud.github.io/Reiseplanung/#liste=j"))
        var b = String(s.split(separator: "=", maxSplits: 1)[1].dropFirst())
            .replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        let d = try JSONWert(jsonText: String(decoding: try #require(Data(base64Encoded: b)), as: UTF8.self))
        #expect(d["v"]?.zahl == 1)
        #expect(d["by"]?.text == "Ferdinand")
        #expect(d["p"]?.liste?.count == 2)
        #expect(d["p"]?.liste?[1].liste?[0].text == "Time Out Market")
        #expect(d["p"]?.liste?[1].liste?[5].text == "Mittag")
        #expect(GemerktTeilen.link(name: "x", von: "", orte: []) == nil)
    }
}
