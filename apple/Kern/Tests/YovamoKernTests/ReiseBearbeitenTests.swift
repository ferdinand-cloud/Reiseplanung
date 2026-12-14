import Foundation
import Testing
@testable import YovamoKern

/// Bearbeiten wie die Web-App (saveTrip/ortStep/ortMovePlan, plan/moveToDay/unplan, rateSet, journal)
@Suite("Reise bearbeiten")
struct ReiseBearbeitenTests {
    static func j(_ s: String) throws -> JSONWert { try JSONWert(jsonText: s) }

    /// Zwei Ziele à 3 Nächte, je eine Unterkunft, Pläne am 2. und 5., Tagebuch am 5., unbekannter Schlüssel
    static func roadtrip() throws -> JSONWert {
        try j(#"""
        {"id":"t","name":"Portugal","start":"2026-05-01","end":"2026-05-07",
         "orte":[{"id":"a","n":"Lissabon","from":"2026-05-01","to":"2026-05-04","la":38.7,"lo":-9.1,"x":1},
                 {"id":"b","n":"Porto","from":"2026-05-04","to":"2026-05-07","la":41.1,"lo":-8.6}],
         "hotels":[{"id":"h1","n":"Casa","from":"2026-05-01","to":"2026-05-04"},{"id":"h2","n":"Ribeira","from":"2026-05-04","to":"2026-05-07"}],
         "places":{"p1":{"id":"p1","n":"Belém"},"p2":{"id":"p2","n":"Livraria"}},
         "order":{"2026-05-02":["p1"],"2026-05-05":["p2"]},
         "journal":{"2026-05-05":{"text":"B-Tag"}},
         "zz":{"bleibt":true},"updatedAt":1}
        """#)
    }

    @Test func nachtAbziehenZiehtPlaeneUndUnterkuenfteMit() throws {
        let r = try Self.roadtrip()
        let a = ReiseAenderung.naechte(index: 0, delta: -1)
        #expect(ReiseBearbeiten.fehler(a, in: r) == nil)
        let frage = try #require(ReiseBearbeiten.rueckfrage(a, in: r))
        #expect(frage.contains("Die Unterkünfte „Casa“, „Ribeira“ ziehen mit (1.5.–3.5., 3.5.–6.5.)"))
        let n = a.anwenden(auf: r)
        #expect(n["orte"]?.liste?[0]["to"]?.text == "2026-05-03")
        #expect(n["orte"]?.liste?[1]["from"]?.text == "2026-05-03")
        #expect(n["orte"]?.liste?[1]["to"]?.text == "2026-05-06")
        #expect(n["orte"]?.liste?[0]["x"]?.zahl == 1)               // unbekanntes Feld am Ziel bleibt
        #expect(n["order"]?["2026-05-02"]?.textListe == ["p1"])
        #expect(n["order"]?["2026-05-04"]?.textListe == ["p2"])       // Porto-Tag wandert mit
        #expect(n["order"]?["2026-05-05"] == nil)
        #expect(n["journal"]?["2026-05-04"]?["text"]?.text == "B-Tag")
        #expect(n["hotels"]?.liste?[1]["from"]?.text == "2026-05-03")
        #expect(n["hotels"]?.liste?[1]["to"]?.text == "2026-05-06")
        #expect(n["zz"]?["bleibt"]?.istWahr == true)
        #expect(Reise(id: "t", roh: n).naechteJeZiel == [2, 3])
    }

    @Test func nachtDazuNurWennFrei() throws {
        let r = try Self.roadtrip()
        #expect(ReiseBearbeiten.fehler(.naechte(index: 1, delta: 1), in: r) != nil)
        #expect(ReiseAenderung.naechte(index: 1, delta: 1).anwenden(auf: r) == r)
        let weniger = ReiseAenderung.naechte(index: 0, delta: -1).anwenden(auf: r)
        let mehr = ReiseAenderung.naechte(index: 1, delta: 1).anwenden(auf: weniger)
        #expect(mehr["orte"]?.liste?[1]["to"]?.text == "2026-05-07")
    }

    @Test func zieleTauschen() throws {
        let n = ReiseAenderung.zielVerschieben(von: 0, nach: 1).anwenden(auf: try Self.roadtrip())
        #expect(n["orte"]?.liste?.map { $0["id"]?.text } == ["b", "a"])
        #expect(n["orte"]?.liste?[0]["from"]?.text == "2026-05-01")
        #expect(n["orte"]?.liste?[1]["from"]?.text == "2026-05-04")
        #expect(n["order"]?["2026-05-05"]?.textListe == ["p1"])
        #expect(n["order"]?["2026-05-02"]?.textListe == ["p2"])
        #expect(n["hotels"]?.liste?[0]["from"]?.text == "2026-05-04")
        #expect(n["hotels"]?.liste?[1]["to"]?.text == "2026-05-04")
    }

    @Test func zeitraumKuerzenRaeumtTageAusserhalb() throws {
        let r = try Self.j(#"""
        {"name":"X","start":"2026-05-01","end":"2026-05-03","orte":[{"id":"a","n":"Rom","from":"2026-05-01","to":"2026-05-03"}],
         "hotels":[{"id":"h","n":"H","from":"2026-05-01","to":"2026-05-03"}],"places":{"p":{"n":"P"}},"order":{"2026-05-03":["p"],"2026-05-01":["p"]}}
        """#)
        #expect(ReiseBearbeiten.fehler(.zeitraum(start: "2026-05-03", ende: "2026-05-01"), in: r) == "Die Abreise liegt vor der Anreise.")
        let n = ReiseAenderung.zeitraum(start: "2026-05-01", ende: "2026-05-02").anwenden(auf: r)
        #expect(n["end"]?.text == "2026-05-02")
        #expect(n["orte"]?.liste?[0]["to"]?.text == "2026-05-02")
        #expect(n["hotels"]?.liste?[0]["to"]?.text == "2026-05-02")
        #expect(n["order"]?["2026-05-03"] == nil)
        #expect(n["order"]?["2026-05-01"]?.textListe == ["p"])
    }

    @Test func nameNurMitText() throws {
        let r = try Self.roadtrip()
        #expect(ReiseAenderung.name("  ").anwenden(auf: r) == r)
        #expect(ReiseAenderung.name(" Nordportugal ").anwenden(auf: r)["name"]?.text == "Nordportugal")
    }

    @Test func einplanenVorDasEndHotelAmFreienTag() throws {
        let r = try Self.j(#"""
        {"places":{"w":{"n":"W","park":1},"hs":{"n":"Hotel","k":"hotel"},"x":{"n":"X"}},
         "order":{"d":["x","hs"]},"hfree":{"d":1}}
        """#)
        let n = ReiseAenderung.einplanen(ort: "w", tag: "d").anwenden(auf: r)
        #expect(n["order"]?["d"]?.textListe == ["x", "w", "hs"])
        #expect(n["places"]?["w"]?["park"] == nil)
        #expect(ReiseBearbeiten.fehler(.einplanen(ort: "x", tag: "d"), in: r) != nil)
    }

    @Test func verschiebenEntfernenReihenfolge() throws {
        let r = try Self.j(#"""
        {"places":{"a":{"n":"A"},"b":{"n":"B"},"c":{"n":"C"},"a2":{"n":"A","of":"a"}},
         "order":{"d1":["a","b"],"d2":["c","a2"]},"done":{"b":true,"a2":true},"times":{"a2":"10:00"},"notes":{"a2":"x"}}
        """#)
        // a ist am 2. Tag schon als weiterer Besuch eingeplant
        #expect(ReiseBearbeiten.fehler(.stoppAufTag(ort: "a", tag: "d2"), in: r) != nil)
        let m = ReiseAenderung.stoppAufTag(ort: "b", tag: "d2").anwenden(auf: r)
        #expect(m["order"]?["d1"]?.textListe == ["a"])
        #expect(m["order"]?["d2"]?.textListe == ["c", "a2", "b"])
        let e = ReiseAenderung.stoppEntfernen(ort: "a2").anwenden(auf: r)
        #expect(e["order"]?["d2"]?.textListe == ["c"])
        #expect(e["places"]?["a2"] == nil)
        #expect(e["times"]?["a2"] == nil)
        #expect(e["notes"]?["a2"] == nil)
        #expect(e["done"]?["a2"] == nil)
        let g = ReiseAenderung.stoppEntfernen(ort: "b").anwenden(auf: r)
        #expect(g["places"]?["b"] != nil)                             // bleibt gemerkt
        #expect(g["done"]?["b"] == nil)
        let s = ReiseAenderung.reihenfolge(tag: "d1", ids: ["b", "a"]).anwenden(auf: r)
        #expect(s["order"]?["d1"]?.textListe == ["b", "a"])
        #expect(ReiseAenderung.reihenfolge(tag: "d1", ids: ["b"]).anwenden(auf: r) == r)
    }

    @Test func uhrzeitNotiz() throws {
        let r = try Self.j(#"{"places":{"a":{"n":"A"}},"times":{},"notes":{"a":"alt"}}"#)
        let n = ReiseAenderung.uhrzeit(ort: "a", zeit: "09:30").anwenden(auf: r)
        #expect(n["times"]?["a"]?.text == "09:30")
        #expect(ReiseAenderung.uhrzeit(ort: "a", zeit: nil).anwenden(auf: n)["times"]?["a"] == nil)
        #expect(ReiseAenderung.notiz(ort: "a", text: " ").anwenden(auf: r)["notes"]?["a"] == nil)
        #expect(ReiseAenderung.notiz(ort: "a", text: "neu").anwenden(auf: r)["notes"]?["a"]?.text == "neu")
    }

    @Test func bewertenJePersonAmHauptort() throws {
        let r = try Self.j(#"""
        {"places":{"a":{"n":"A"},"a2":{"n":"A","of":"a"},"b":{"n":"B"}},"rating":{"b":3},"pubP":{"b":"u2"},"rateU":{"u2":{"x":1}}}
        """#)
        let n = ReiseAenderung.bewertung(ort: "a2", uid: "u1", stufe: 2).anwenden(auf: r)
        #expect(n["rateU"]?["u1"]?["a"]?.zahl == 2)
        #expect(n["rateU"]?["u2"]?["x"]?.zahl == 1)                   // andere Person unberührt
        let reise = Reise(id: "t", roh: n)
        #expect(reise.bewertung("a2", von: "u1", besitzer: "u0") == 2)
        // alte gemeinsame Bewertung gehört dem Veröffentlicher
        #expect(reise.bewertung("b", von: "u2", besitzer: "u0") == 3)
        #expect(reise.bewertung("b", von: "u0", besitzer: "u0") == 0)
        let o = ReiseAenderung.overrated(ort: "a", uid: "u1", an: true).anwenden(auf: n)
        #expect(Reise(id: "t", roh: o).overrated("a", von: "u1", besitzer: "u0"))
        let z = ReiseAenderung.bewertung(ort: "a", uid: "u1", stufe: 0).anwenden(auf: n)
        #expect(Reise(id: "t", roh: z).bewertung("a", von: "u1", besitzer: "u0") == 0)
    }

    @Test func tagebuchUndHighlight() throws {
        let r = try Self.j(#"{"journal":{"d":{"text":"alt","x":1}}}"#)
        let n = ReiseAenderung.tagebuch(tag: "d", text: "Schöner Tag").anwenden(auf: r, jetzt: 5)
        #expect(n["journal"]?["d"]?["text"]?.text == "Schöner Tag")
        #expect(n["journal"]?["d"]?["x"]?.zahl == 1)
        #expect(n["journal"]?["d"]?["at"]?.zahl == 5)
        let h = ReiseAenderung.tagesHighlight(tag: "d", name: "Belém").anwenden(auf: n)
        #expect(Reise(id: "t", roh: h).tagesHighlight("d") == "Belém")
        let w = ReiseAenderung.tagesHighlight(tag: "d", name: "Belém").anwenden(auf: h)
        #expect(Reise(id: "t", roh: w).tagesHighlight("d") == nil)
    }

    @Test func ortAnlegenWieGesuchterOrt() throws {
        let r = try Self.j(#"{"lists":[{"id":"l1","n":"Wunschliste"}],"places":{},"order":{}}"#)
        let id = ReiseBearbeiten.neueId()
        #expect(id.hasPrefix("w") && id.count >= 10)
        let e = try Self.j(#"{"n":"Café A Brasileira","la":38.71,"lo":-9.14,"c":"cafe","addr":"Rua Garrett 120"}"#)
        let n = ReiseAenderung.ortAnlegen(id: id, eintrag: e, tag: "d").anwenden(auf: r)
        let p = try #require(n["places"]?[id])
        #expect(p["id"]?.text == id)
        #expect(p["list"]?.text == "l1")
        #expect(p["k"] == nil)
        #expect(p["note"]?.text == "")
        #expect(n["order"]?["d"]?.textListe == [id])
        // zweites Mal mit gleicher ID: nichts doppelt
        #expect(ReiseAenderung.ortAnlegen(id: id, eintrag: e, tag: "d").anwenden(auf: n) == n)
    }
}

@Suite("Platzhalter wählen")
struct PlatzhalterWaehlenTests {
    @Test func waehlenTauschenZurueck() throws {
        let r = try JSONWert(jsonText: #"""
        {"places":{"s":{"id":"s","k":"slot","n":"Mittagessen","alt":["a","b"]},"a":{"id":"a","n":"A","park":1},"b":{"id":"b","n":"B","la":1,"lo":2},"x":{"id":"x","n":"X"}},
         "order":{"d1":["x","s"],"d2":["b"]},"times":{"s":"12:30"}}
        """#)
        let w = ReiseAenderung.platzhalterWaehlen(platzhalter: "s", ort: "a", neueId: "v1").anwenden(auf: r)
        #expect(w["order"]?["d1"]?.textListe == ["x", "a"])
        #expect(w["places"]?["s"]?["pick"]?.text == "a")
        #expect(w["places"]?["a"]?["phx"]?.text == "s")
        #expect(w["places"]?["a"]?["park"] == nil)
        #expect(w["times"]?["a"]?.text == "12:30")
        #expect(w["times"]?["s"] == nil)
        // tauschen auf b: b steht schon an Tag 2 → weiterer Besuch v1
        let t = ReiseAenderung.platzhalterWaehlen(platzhalter: "s", ort: "b", neueId: "v1").anwenden(auf: w)
        #expect(t["order"]?["d1"]?.textListe == ["x", "v1"])
        #expect(t["places"]?["v1"]?["of"]?.text == "b")
        #expect(t["places"]?["v1"]?["la"]?.zahl == 1)
        #expect(t["places"]?["v1"]?["phx"]?.text == "s")
        #expect(t["places"]?["a"]?["phx"] == nil)
        #expect(t["times"]?["v1"]?.text == "12:30")
        // zurück: Kopie verschwindet, Platzhalter steht wieder da
        let z = ReiseAenderung.platzhalterZurueck(ort: "v1").anwenden(auf: t)
        #expect(z["order"]?["d1"]?.textListe == ["x", "s"])
        #expect(z["places"]?["v1"] == nil)
        #expect(z["places"]?["s"]?["pick"] == nil)
        #expect(z["times"]?["s"]?.text == "12:30")
    }
}

@Suite("Reiseziele hinzufügen und entfernen")
struct ZielHinzuTests {
    @Test func alleNaechteVergebenFragt() throws {
        let r = try ReisePlanTests.reise()
        let f = ReiseBearbeiten.zielNachtFrage(r.roh, index: 2)
        #expect(f.frage && f.geber == 1)
        let a = ReiseAenderung.zielHinzu(index: 2, id: "z3", name: "Coimbra", breite: 40.2, laenge: -8.4, naechte: .abgeben(1)).anwenden(auf: r.roh)
        let orte = a["orte"]?.liste ?? []
        #expect(orte.map { $0["n"]?.text } == ["Lissabon", "Porto", "Coimbra"])
        #expect(orte.map { $0["from"]?.text } == ["2027-05-01", "2027-05-03", "2027-05-04"])
        #expect(orte.last?["to"]?.text == "2027-05-05")
        #expect(orte.last?["la"] == .zahl(40.2))
    }

    @Test func verlaengernUndOhneNaechte() throws {
        let r = try ReisePlanTests.reise()
        let v = ReiseAenderung.zielHinzu(index: 2, id: "z3", name: "Coimbra", breite: nil, laenge: nil, naechte: .verlaengern).anwenden(auf: r.roh)
        #expect(v["end"]?.text == "2027-05-06")
        #expect(v["orte"]?.liste?.last?["from"]?.text == "2027-05-05")
        let k = ReiseAenderung.zielHinzu(index: 1, id: "z3", name: "Sintra", breite: nil, laenge: nil, naechte: .keine).anwenden(auf: r.roh)
        #expect(k["orte"]?.liste?.map { $0["n"]?.text } == ["Lissabon", "Sintra", "Porto"])
        #expect(k["orte"]?.liste?[1]["from"]?.text == k["orte"]?.liste?[1]["to"]?.text)
        #expect(ReiseBearbeiten.fehler(.zielHinzu(index: 0, id: "", name: " ", breite: nil, laenge: nil, naechte: .frei), in: r.roh) != nil)
    }

    @Test func ersteZielOhneZeitraumUndEntfernen() throws {
        let opt = try JSONWert(jsonText: #"{"id":"t","name":"X","start":"","end":"","opt":true,"orte":[]}"#)
        #expect(!ReiseBearbeiten.zielNachtFrage(opt, index: 0).frage)
        let a = ReiseAenderung.zielHinzu(index: 0, id: "z1", name: "Rom", breite: nil, laenge: nil, naechte: .frei).anwenden(auf: opt)
        #expect(a["orte"]?.liste?.first?["n"] == .text("Rom"))
        let r = try ReisePlanTests.reise()
        let e = ReiseAenderung.zielEntfernen(index: 0).anwenden(auf: r.roh)
        #expect(e["orte"]?.liste?.map { $0["n"]?.text } == ["Porto"])
        #expect(e["orte"]?.liste?.first?["v"] == nil)      // Verkehrsmittel vom alten Vorgänger fällt weg
        #expect(ReiseBearbeiten.fehler(.zielEntfernen(index: 5), in: r.roh) != nil)
    }
}


@Suite("Platzhalter anlegen")
struct PlatzhalterAnlegenTests {
    @Test func anlegenAlternativenLoeschen() throws {
        let r = try JSONWert(jsonText: #"""
        {"start":"2026-05-01","end":"2026-05-03","hfree":{"2026-05-01":1},
         "places":{"h":{"id":"h","k":"hotel","n":"Hotel"},"a":{"id":"a","n":"A"},"b":{"id":"b","n":"B"},"v":{"id":"v","of":"a","n":"A"}},
         "order":{"2026-05-01":["a","h"]}}
        """#)
        // freier Tag: vor das End-Hotel; Vorlage gibt Name und Kategorie, Doppelte/Unbekannte fallen weg
        let n = ReiseAenderung.platzhalterNeu(id: "s1", tag: "2026-05-01", vorlage: "mi", name: " ", uhrzeit: "12:30", alternativen: ["v", "a", "zz"]).anwenden(auf: r)
        #expect(n["order"]?["2026-05-01"]?.textListe == ["a", "s1", "h"])
        #expect(n["places"]?["s1"]?["n"]?.text == "Mittagessen")
        #expect(n["places"]?["s1"]?["c"]?.text == "essen")
        #expect(n["places"]?["s1"]?["k"]?.text == "slot")
        #expect(n["places"]?["s1"]?["alt"]?.textListe == ["a"])
        #expect(n["times"]?["s1"]?.text == "12:30")
        // eigener Name behält das Symbol der Vorlage
        let e = ReiseAenderung.platzhalterNeu(id: "s2", tag: "2026-05-02", vorlage: "pr", name: "Konzert", uhrzeit: nil, alternativen: []).anwenden(auf: n)
        #expect(e["places"]?["s2"]?["n"]?.text == "Konzert")
        #expect(e["places"]?["s2"]?["st"]?.text == "pr")
        #expect(e["order"]?["2026-05-02"]?.textListe == ["s2"])
        // Tag außerhalb der Reise: nichts
        #expect(ReiseAenderung.platzhalterNeu(id: "s3", tag: "2026-06-01", vorlage: "", name: "X", uhrzeit: nil, alternativen: []).anwenden(auf: e) == e)
        // Alternative umschalten
        let t = ReiseAenderung.platzhalterAlternative(platzhalter: "s1", ort: "b").anwenden(auf: e)
        #expect(t["places"]?["s1"]?["alt"]?.textListe == ["a", "b"])
        let t2 = ReiseAenderung.platzhalterAlternative(platzhalter: "s1", ort: "v").anwenden(auf: t)
        #expect(t2["places"]?["s1"]?["alt"]?.textListe == ["b"])
        // Platzhalter selbst ist keine Alternative
        #expect(ReiseAenderung.platzhalterAlternative(platzhalter: "s1", ort: "s2").anwenden(auf: t2) == t2)
        // löschen: Orte bleiben
        let d = ReiseAenderung.platzhalterLoeschen(platzhalter: "s1").anwenden(auf: t2)
        #expect(d["places"]?["s1"] == nil)
        #expect(d["times"]?["s1"] == nil)
        #expect(d["order"]?["2026-05-01"]?.textListe == ["a", "h"])
        #expect(d["places"]?["b"] != nil)
    }
}

@Suite("Platzhalter-Abstimmung")
struct PlatzhalterAbstimmungTests {
    @Test func standUndSortierung() throws {
        let d: [String: Any] = ["from": "u1", "poll": ["q": "Mittagessen", "v": 2, "mu": true,
                                                      "o": [["t": "A", "pid": "a"], ["t": "B", "pid": "b"], ["t": "C", "pid": "c"]]],
                                "pv": ["u1": ["b"], "u2": ["b", "c"], "u3": ["x"]]]
        let s = try #require(PlatzhalterAbstimmung(nachricht: d, alternativen: ["a", "b", "c"], gewaehlt: false))
        #expect(s.stimmen["b"] == 2)
        #expect(s.stimmen["c"] == 1)
        #expect(s.fuehrend == "b")
        #expect(s.laeuft)
        #expect(s.abgestimmt == 2)
        #expect(s.sortiert(["a", "b", "c"]) == ["b", "c", "a"])
        // Gleichstand: nichts führt
        let g: [String: Any] = ["poll": d["poll"]!, "pv": ["u1": ["a"], "u2": ["b"]]]
        #expect(PlatzhalterAbstimmung(nachricht: g, alternativen: ["a", "b"], gewaehlt: false)?.fuehrend == nil)
        // gewählt oder beendet: läuft nicht
        #expect(PlatzhalterAbstimmung(nachricht: d, alternativen: ["a", "b"], gewaehlt: true)?.laeuft == false)
        let n = PlatzhalterAbstimmung.uebernommenNotiz(ich: "u1", platzhalter: "Mittagessen", auswahl: "B", at: 5)
        #expect(n.letzte == "„B“ für „Mittagessen“ übernommen")
        #expect((n.nachricht["sys"] as? [String: Any])?["k"] as? String == "slot")
    }

    @Test func verweis() throws {
        let o = Ort(id: "s", roh: try JSONWert(jsonText: #"{"id":"s","k":"slot","vote":{"c":"c1","m":"m1"}}"#))
        #expect(PlatzhalterAbstimmung.verweis(o)?.nachricht == "m1")
        let e = Ort(id: "s", roh: try JSONWert(jsonText: #"{"id":"s","k":"slot","vote":{"c":"c1","m":"m1","end":1}}"#))
        #expect(PlatzhalterAbstimmung.verweis(e) == nil)
    }
}

@Suite("Reise löschen, Titelbild, umbenennen")
struct ReiseLoeschenTitelbildTests {
    @Test func loeschenTitelbildUmbenennen() throws {
        let r = try JSONWert(jsonText: #"""
        {"cover":{"txt":1,"col":"#abc"},
         "places":{"a":{"id":"a","n":"Gesucht"},"b":{"id":"b","n":"Mein Ort","own":true},"v":{"id":"v","of":"b","n":"Mein Ort"},"f":{"id":"f","k":"photo","n":"Foto"}}}
        """#)
        let g = ReiseAenderung.loeschen.anwenden(auf: r, jetzt: 1234)
        #expect(g["arch"]?.zahl == 1234)
        #expect(Reise(id: "t", roh: g).geloescht)
        #expect(ReiseAenderung.loeschen.anwenden(auf: g, jetzt: 9999)["arch"]?.zahl == 1234)
        let f = ReiseAenderung.titelbild(foto: "p1", buchstaben: false).anwenden(auf: r)
        #expect(f["cover"]?["ph"]?.text == "p1")
        let b = ReiseAenderung.titelbild(foto: nil, buchstaben: true).anwenden(auf: f)
        #expect(b["cover"]?["txt"]?.zahl == 1)
        let b2 = ReiseAenderung.titelbild(foto: nil, buchstaben: true).anwenden(auf: r)
        #expect(b2["cover"]?["col"]?.text == "#abc")
        #expect(ReiseAenderung.titelbild(foto: nil, buchstaben: false).anwenden(auf: r)["cover"] == nil)
        let reise = Reise(id: "t", roh: r)
        #expect(!reise.kannUmbenennen("a"))
        #expect(reise.kannUmbenennen("b"))
        #expect(reise.kannUmbenennen("v"))
        #expect(reise.kannUmbenennen("f"))
        #expect(ReiseAenderung.ortUmbenennen(ort: "a", name: "X").anwenden(auf: r) == r)
        let u = ReiseAenderung.ortUmbenennen(ort: "b", name: "  Lieblingsbank ").anwenden(auf: r)
        #expect(u["places"]?["b"]?["n"]?.text == "Lieblingsbank")
        #expect(ReiseAenderung.ortUmbenennen(ort: "b", name: " ").anwenden(auf: r) == r)
    }

    @Test func verschieben() throws {
        let r = try JSONWert(jsonText: #"""
        {"places":{"a":{"id":"a","n":"Gesucht","la":1,"lo":2},"b":{"id":"b","n":"Mein Ort","own":true,"la":1,"lo":2},
                   "v":{"id":"v","of":"b","n":"Mein Ort","la":1,"lo":2},"f":{"id":"f","k":"photo","n":"Foto"}}}
        """#)
        let reise = Reise(id: "t", roh: r)
        #expect(!reise.kannVerschieben("a"))
        #expect(reise.kannVerschieben("b"))
        #expect(reise.kannVerschieben("v"))
        #expect(!reise.kannVerschieben("f"))   // ohne Lage
        #expect(ReiseAenderung.ortVerschieben(ort: "a", breite: 5, laenge: 6).anwenden(auf: r) == r)
        let u = ReiseAenderung.ortVerschieben(ort: "v", breite: 38.7123456789, laenge: -9.1).anwenden(auf: r)
        #expect(u["places"]?["b"]?["la"]?.zahl == 38.712346)
        #expect(u["places"]?["v"]?["la"]?.zahl == 38.712346)
        #expect(u["places"]?["v"]?["lo"]?.zahl == -9.1)
        #expect(u["places"]?["a"]?["la"]?.zahl == 1)
    }
}

@Suite("Titelbild anzeigen")
struct TitelbildAnzeigeTests {
    @Test func wieTripCover() throws {
        let auto = Reise(id: "t", roh: try JSONWert(jsonText: #"{"photos":{"a":["p1"],"b":["p2"]}}"#))
        #expect(auto.titelbildAnzeige == "p2")
        #expect(auto.titelbildArt == "auto")
        let foto = Reise(id: "t", roh: try JSONWert(jsonText: #"{"cover":{"ph":"p1"},"photos":{"a":["p1"],"b":["p2"]}}"#))
        #expect(foto.titelbildAnzeige == "p1")
        let weg = Reise(id: "t", roh: try JSONWert(jsonText: #"{"cover":{"ph":"x"},"photos":{"a":["p1"]}}"#))
        #expect(weg.titelbildAnzeige == "p1")
        let txt = Reise(id: "t", roh: try JSONWert(jsonText: #"{"cover":{"txt":1},"photos":{"a":["p1"]}}"#))
        #expect(txt.titelbildAnzeige == nil)
        #expect(txt.titelbildArt == "letters")
    }
}

@Suite("Beispielreise für die Vorschau")
struct BeispielreiseTests {
    @Test func wieWebBilder() {
        let r = Beispielreise.reise(heute: "2026-12-13")
        #expect(r.tage.count == 6)
        #expect(r.start == "2026-12-11")
        #expect(r.stopps("2026-12-13").map(\.id) == ["p1", "p3", "s1"])
        #expect(r.fluege.count == 1)
        #expect(r.planZiele.count == 2)
    }
}
