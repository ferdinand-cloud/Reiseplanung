import Foundation
import Testing
@testable import YovamoKern

@Suite("Reise ankündigen und Tipps wie 09e-ankuendigen.js")
struct AnkuendigenTests {
    @Test func wannWieAnWhen() {
        #expect(Ankuendigen.wann("2026-12-03", "2026-12-07") == "3.–7. Dez.")
        #expect(Ankuendigen.wann("2026-11-28", "2026-12-02") == "28.11.–2.12.")
        #expect(Ankuendigen.wann("2026-12-03", "") == "ab 3.12.")
        #expect(Ankuendigen.wann("", "") == "ohne Datum")
    }

    @Test func aktivBisLetzterTag() {
        var a = Ankuendigung(id: "an1", jetzt: 1)
        a.endetAm = "2026-12-10"
        #expect(a.aktiv(heute: "2026-12-10"))
        #expect(!a.aktiv(heute: "2026-12-11"))
        a.endetAm = ""
        #expect(a.aktiv(heute: "2030-01-01"))
        a.beendet = true
        #expect(!a.aktiv(heute: "2026-12-01"))
    }

    @Test func kopieNurZielZeitraumNachricht() {
        var a = Ankuendigung(id: "an1", felder: ["at": .zahl(5), "src": .text("t1"), "rcp": .liste([.text("x")]), "geheim": .text("bleibt")])
        a.ziel = "Lissabon"
        a.nachricht = String(repeating: "a", count: 400)
        a.orte = (0..<7).map { .objekt(["n": .text("O\($0)")]) }
        a.mitteilung = false
        let k = a.kopie(ich: "ich", name: "Ferdinand")
        #expect(Set(k.keys) == ["by", "byn", "pid", "z", "o", "from", "to", "msg", "until", "at", "nt"])
        #expect(k["msg"]?.text?.count == 300)
        #expect(k["o"]?.liste?.count == 5)
        #expect(k["nt"] == .wahr(false))
        #expect(k["pid"]?.text == "an1")
        // unbekannte Schlüssel bleiben in der eigenen Ankündigung
        #expect(a.roh["geheim"]?.text == "bleibt")
        #expect(a.roh["id"] == nil)
    }

    /// Weiterleiten (Ferdinand 16.12.2026, Regeln 23): Schalter fw, Kopie für Freunde mit via, nur eine Stufe
    @Test func weiterleitenWieAnFwDoc() {
        var a = Ankuendigung(id: "an1", felder: ["at": .zahl(5)])
        #expect(a.teilen)
        #expect(a.kopie(ich: "ich", name: "F")["fw"] == nil)
        a.teilen = false
        #expect(a.kopie(ich: "ich", name: "F")["fw"] == .wahr(false))
        let x = FremdeAnkuendigung(schluessel: "r_an1", felder: ["by": .text("r"), "byn": .text("Rita"), "pid": .text("an1"), "z": .text("Lissabon"),
                                                                "o": .liste([]), "from": .text(""), "to": .text(""), "msg": .text("Tipps?"), "until": .text(""), "at": .zahl(5)])
        #expect(x.teilbar && x.ueber.isEmpty)
        let k = x.weiterleitKopie(ich: "ich", name: "Ferdinand")
        #expect(Set(k.keys) == ["by", "byn", "pid", "z", "o", "from", "to", "msg", "until", "at", "via", "vian", "fw"])
        #expect(k["via"]?.text == "ich" && k["fw"] == .wahr(false) && k["by"]?.text == "r")
        let y = FremdeAnkuendigung(schluessel: "r_an1", felder: k)
        #expect(!y.teilbar && y.ueber == "ich" && y.ueberName == "Ferdinand")
        #expect(!FremdeAnkuendigung(schluessel: "r_an2", felder: ["fw": .wahr(false)]).teilbar)
    }

    @Test func empfaengerWieAnRcp() {
        let fr = ["a", "b", "c"]
        let g = ["g1": ["b", "z"]]
        #expect(Ankuendigen.empfaenger(wer: "fr", auswahl: [], gruppen: [], mitAbonnenten: false, freunde: fr,
                                       gruppenMitglieder: g, abonnenten: nil, ich: "ich") == ["a", "b", "c"])
        // Auswahl: nur aktuelle Freunde, Gruppenmitglieder ohne Freundschaft fallen weg
        #expect(Ankuendigen.empfaenger(wer: "sel", auswahl: ["a", "q"], gruppen: ["g1"], mitAbonnenten: false, freunde: fr,
                                       gruppenMitglieder: g, abonnenten: nil, ich: "ich") == ["a", "b"])
        // Abonnenten neu geladen bzw. aus der bisherigen Liste behalten
        #expect(Ankuendigen.empfaenger(wer: "sel", auswahl: [], gruppen: [], mitAbonnenten: true, freunde: fr,
                                       gruppenMitglieder: g, abonnenten: ["s1", "ich"], ich: "ich") == ["s1"])
        #expect(Ankuendigen.empfaenger(wer: "sel", auswahl: ["c"], gruppen: [], mitAbonnenten: true, freunde: fr,
                                       gruppenMitglieder: g, abonnenten: nil, bisher: ["c", "s2"], ich: "ich") == ["c", "s2"])
    }

    @Test func gebietRahmenUndUmkreis() {
        let rahmen = JSONWert.objekt(["bb": .liste([.zahl(-9.3), .zahl(38.6), .zahl(-9.0), .zahl(38.8)])])
        #expect(Ankuendigen.imGebiet(rahmen, breite: 38.7, laenge: -9.1))
        #expect(!Ankuendigen.imGebiet(rahmen, breite: 41.1, laenge: -8.6))
        let kreis = JSONWert.objekt(["la": .zahl(52.52), "lo": .zahl(13.40)])
        #expect(Ankuendigen.imGebiet(kreis, breite: 52.40, laenge: 13.06)) // Potsdam ~ 26 km
        #expect(!Ankuendigen.imGebiet(kreis, breite: 51.34, laenge: 12.37)) // Leipzig
    }

    @Test func eigeneOrteNurBesuchtImGebietBesteZuerst() throws {
        let r = try Reise(id: "t1", jsonText: """
        {"name":"Lissabon","places":{
          "p1":{"n":"Café A","la":38.71,"lo":-9.14,"c":"cafe"},
          "p2":{"n":"Turm","la":38.69,"lo":-9.21,"c":"sight"},
          "p3":{"n":"Nicht besucht","la":38.70,"lo":-9.15},
          "p4":{"n":"Porto","la":41.15,"lo":-8.61},
          "h1":{"n":"Hotel","la":38.71,"lo":-9.14,"k":"hotel"}},
         "done":{"p1":true,"p2":true,"p4":true,"h1":true},
         "rateU":{"ich":{"p1":4,"p2":2}}}
        """)
        let geb = [JSONWert.objekt(["n": .text("Lissabon"), "la": .zahl(38.72), "lo": .zahl(-9.14), "r": .zahl(30000)])]
        let l = Ankuendigen.eigeneOrte([("t1", r, "ich")], gebiete: geb, ich: "ich")
        #expect(l.map(\.name) == ["Turm", "Café A"])
        #expect(l.first?.bewertung == "Must Have")
        #expect(l.first?.id == "o:t1:p2")
    }

    @Test func gebieteAusReise() throws {
        let r = try Reise(id: "t1", jsonText: """
        {"name":"Portugal","orte":[{"n":"Lissabon","la":38.7,"lo":-9.1},{"n":"Porto","bb":[-8.7,41.1,-8.5,41.2]},{"n":"ohne Lage"}]}
        """)
        let g = Ankuendigen.gebiete(r, istZiel: false)
        #expect(g.name == "Lissabon · Porto")
        #expect(g.orte.count == 2)
        #expect(g.orte[0]["r"]?.zahl == 30000)
        #expect(g.orte[1]["bb"] != nil && g.orte[1]["r"] == nil)
    }

    @Test func tippsUndMerken() {
        let o = TippOrt(id: "s:x", name: "Time Out Market", kategorie: "essen", breite: 38.7069, laenge: -9.1459, adresse: "Av. 24 de Julho")
        let d = Ankuendigen.tippOrt(o, notiz: "  unbedingt mittags  ", ich: "u1", name: "Hannah", pid: "an1", jetzt: 10.7)
        #expect(d["kind"]?.text == "p" && d["note"]?.text == "unbedingt mittags" && d["st"]?.text == "" && d["at"]?.zahl == 10)
        let t = Tipp(id: "x", felder: d)
        let m = Ankuendigen.merkEintrag(t, vonName: "Hannah")
        #expect(m?["note"]?.text == "Tipp von Hannah: unbedingt mittags")
        #expect(m?["rec"]?["by"]?.text == "u1")
        let tx = Tipp(id: "y", felder: Ankuendigen.tippText("Tickets vorher kaufen", ich: "u1", name: "H", pid: "an1", jetzt: 1))
        #expect(tx.istText && Ankuendigen.merkEintrag(tx, vonName: "H") == nil)
    }
}

@Suite("Ankündigen: Datumshilfen")
struct AnkuendigenDatumTests {
    @Test func tageUndTeile() {
        #expect(Ankuendigen.tage("2026-12-03", "2026-12-07") == 5)
        #expect(Ankuendigen.tage("", "2026-12-07") == 0)
        #expect(Ankuendigen.teile("2026-03-29")?.day == 29)
        #expect(Ankuendigen.teile("2026-03-29")?.month == 3)
    }
}
