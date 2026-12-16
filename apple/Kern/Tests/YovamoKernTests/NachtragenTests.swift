import Testing
@testable import YovamoKern

@Suite("Reise nachtragen")
struct NachtragenTests {
    typealias Z = Nachtragen.Zeit

    @Test func anzeigeWieWebApp() {
        #expect(Z(jahr: 2015).text == "2015")
        #expect(Z(jahr: 2015, jahreszeit: "so").text == "Sommer 2015")
        #expect(Z(jahr: 2015, monate: [7]).text == "Juli 2015")
        #expect(Z(jahr: 2015, monate: [8, 7]).text == "Juli – Aug. 2015")
        #expect(Z(jahr: 2015, monate: [1, 7]).text == "Jan., Juli 2015")
        #expect(Z(von: "2015-07-12", bis: "2015-07-19").text == "12.–19. Juli 2015")
        #expect(Z(von: "2015-07-12", bis: "2015-08-02").text == "12. Juli – 2. Aug. 2015")
        #expect(Z(von: "2015-12-28", bis: "2016-01-03").text == "28.12.2015 – 3.1.2016")
        #expect(Z(jahr: 2014, jahrBis: 2015).text == "2014–2015")
        #expect(Z(monate: [5]).text == "Mai")
    }

    @Test func ganzeReiseAusDenZielen() {
        let sommer = Nachtragen.ableiten([.init(name: "A", zeit: Z(jahreszeit: "so")), .init(name: "B", zeit: Z(jahreszeit: "so"))], basisJahr: 2015)
        #expect(sommer?.jahreszeit == "so" && sommer?.jahr == 2015)
        let monate = Nachtragen.ableiten([.init(name: "A", zeit: Z(monate: [7])), .init(name: "B", zeit: Z(jahreszeit: "he"))], basisJahr: 2015)
        #expect(monate?.monate == [7, 9, 10, 11])
        let genau = Nachtragen.ableiten([.init(name: "A", zeit: Z(von: "2015-07-01", bis: "2015-07-05")),
                                         .init(name: "B", zeit: Z(von: "2015-07-05", bis: "2015-07-09"))], basisJahr: nil)
        #expect(genau?.von == "2015-07-01" && genau?.bis == "2015-07-09" && genau?.jahr == 2015)
        let jahre = Nachtragen.ableiten([.init(name: "A", zeit: Z(jahr: 2014)), .init(name: "B")], basisJahr: 2016)
        #expect(jahre?.jahr == 2014 && jahre?.jahrBis == 2016)
        #expect(Nachtragen.ableiten([.init(name: "A")], basisJahr: 2015) == nil)
        // von Hand genauer gewählt schlägt die Ziele
        #expect(Nachtragen.reiseZeit(handZeit: Z(jahr: 2015, monate: [5]), ziele: [.init(name: "A", zeit: Z(monate: [7]))])?.monate == [5])
        #expect(Nachtragen.reiseZeit(handZeit: Z(jahr: 2015), ziele: [.init(name: "A")]) == Z(jahr: 2015))
    }

    @Test func pruefen() {
        #expect(Nachtragen.fehler(name: "  ") != nil)
        #expect(Nachtragen.zeitFehler(Z(jahreszeit: "wi"), reiseJahr: nil)?.contains("die Jahreszeit") == true)
        #expect(Nachtragen.zeitFehler(Z(monate: [1, 2]), reiseJahr: nil)?.contains("die Monate") == true)
        #expect(Nachtragen.zeitFehler(Z(monate: [1]), reiseJahr: 2015) == nil)
    }

    @Test func reiseWieRnMake() {
        let r = Nachtragen.reise(id: "t9", name: "Roadtrip USA", ziele: [
            .init(name: "Boston", breite: 42.3, laenge: -71.0, zeit: Z(monate: [7])),
            .init(name: "New York")
        ], handZeit: Z(jahr: 2015), zielIds: ["a", "b"])
        #expect(r["nach"] == .zahl(1))
        #expect(r["fin"] == .wahr(true))
        #expect(r["start"]?.text == "")
        #expect(r["pz"]?["y"] == .zahl(2015))
        #expect(r["orte"]?.liste?.first?["pz"]?["y"] == .zahl(2015))
        #expect(r["orte"]?.liste?.first?["pz"]?["m"] == .liste([.zahl(7)]))
        #expect(r["orte"]?.liste?.last?["pz"] == nil)
        #expect(Nachtragen.listenText(r) == "ca. 2015")
        // genauer Zeitraum ≤ 60 Tage wird zum echten Zeitraum
        let g = Nachtragen.reise(id: "t8", name: "Rom", ziele: [], handZeit: Z(von: "2019-04-10", bis: "2019-04-17"))
        #expect(g["start"]?.text == "2019-04-10" && g["end"]?.text == "2019-04-17")
        #expect(Nachtragen.listenText(g) == "ca. 10.–17. April 2019")
        #expect(Nachtragen.listenText(.objekt(["nach": .zahl(1)])) == "Nachgetragen")
        #expect(Nachtragen.listenText(.objekt([:])) == nil)
    }

    @Test func freigabeLaesstPrivatesPrivat() throws {
        let roh = try JSONWert(jsonText: """
        {"nach":1,"places":{"p1":{"n":"Café"},"p2":{"n":"Bar"},"h":{"n":"Hotel","k":"hotel"}},"privP":{"p2":1}}
        """)
        let f = ReiseAenderung.freigabe(wert: "a", uid: "u1").anwenden(auf: roh)
        #expect(f["frei"] == .text("a"))
        #expect(f["pubP"]?["p1"] == .text("u1") && f["pubA"]?["p1"] == .zahl(1))
        #expect(f["pubP"]?["p2"] == nil && f["pubP"]?["h"] == nil)
        let fr = ReiseAenderung.freigabe(wert: "f", uid: "u1").anwenden(auf: f)
        #expect(fr["pubA"]?["p1"] == nil && fr["pubP"]?["p1"] == .text("u1"))
        let p = ReiseAenderung.freigabe(wert: "p", uid: "u1").anwenden(auf: fr)
        #expect(p["frei"] == nil && p["pubP"]?["p1"] == nil)
    }

    /// `rnpEditSave`: Zeit ändern; genauer Zeitraum bis 59 Tage setzt Start/Ende, sonst bleiben sie leer
    @Test func zeitAendern() throws {
        let roh = try JSONWert(jsonText: #"{"nach":1,"name":"Rom","start":"","end":"","pz":{"y":2015,"auto":true}}"#)
        let m = ReiseAenderung.nachtragZeit(Nachtragen.Zeit(jahr: 2015, monate: [7])).anwenden(auf: roh)
        #expect(Nachtragen.Zeit(m["pz"])?.text == "Juli 2015")
        #expect(m["pz"]?["auto"] == nil && m["start"] == .text(""))
        let g = ReiseAenderung.nachtragZeit(Nachtragen.Zeit(von: "2015-07-03", bis: "2015-07-10")).anwenden(auf: roh)
        #expect(g["start"] == .text("2015-07-03") && g["end"] == .text("2015-07-10"))
        let weg = ReiseAenderung.nachtragZeit(nil).anwenden(auf: g)
        #expect(weg["pz"] == nil && weg["start"] == .text(""))
    }

    /// `rnpEditSave`: Name, Städte und Zeit ändern; vorhandene Städte behalten id und Land/Art
    @Test func bearbeiten() throws {
        let roh = try JSONWert(jsonText: #"{"nach":1,"name":"Alt","start":"","end":"","orte":[{"id":"o1","n":"Lissabon","la":38.7,"lo":-9.1,"cc":"PT","ty":"city","from":"","to":""}],"pz":{"y":2015}}"#)
        let a = ReiseAenderung.nachtragBearbeiten(name: "Portugal 2015", ziele: [
            .init(name: "Porto", breite: 41.1, laenge: -8.6),
            .init(name: "Lissabon", breite: 38.7, laenge: -9.1, zeit: Nachtragen.Zeit(monate: [7]))
        ], zielIds: ["o2", "o1"], handZeit: Nachtragen.Zeit(jahr: 2015))
        let m = a.anwenden(auf: roh)
        #expect(m["name"] == .text("Portugal 2015"))
        let orte = m["orte"]?.liste ?? []
        #expect(orte.map { $0["id"]?.text } == ["o2", "o1"])
        #expect(orte[1]["cc"] == .text("PT") && orte[1]["ty"] == .text("city"))
        #expect(Nachtragen.Zeit(orte[1]["pz"])?.text == "Juli 2015")
        #expect(Nachtragen.Zeit(m["pz"])?.jahr == 2015)
        #expect(ReiseBearbeiten.fehler(.nachtragBearbeiten(name: " ", ziele: [], zielIds: [], handZeit: nil), in: roh) != nil)
    }

    @Test func neueOrteFolgenDerFreigabe() throws {
        let roh = try JSONWert(jsonText: """
        {"nach":1,"frei":"f","freiS":{"p1":1},"places":{"p1":{"n":"Alt"},"p2":{"n":"Neu"}},"done":{}}
        """)
        let n = Nachtragen.freigabeBehalten(roh, uid: "u1")
        #expect(n["done"]?["p2"] == .wahr(true))
        #expect(n["done"]?["p1"] == nil)
        #expect(n["freiS"]?["p2"] == .zahl(1))
        #expect(n["pubP"]?["p2"] == .text("u1") && n["pubA"]?["p2"] == nil)
        // gewöhnliche Reise ohne Freigabe bleibt unverändert
        let g = try JSONWert(jsonText: #"{"places":{"p1":{"n":"X"}}}"#)
        #expect(Nachtragen.freigabeBehalten(g, uid: "u1") == g)
    }

    @Test func listeZeigtUngefaehreZeit() {
        let k = ReiseKopf(id: "t1", felder: ["json": #"{"name":"USA","start":"","end":"","fin":true,"nach":1,"pz":{"y":2015,"s":"so"}}"#])
        #expect(k.ungefaehr == "ca. Sommer 2015")
        #expect(k.ungefaehrJahr == "2015")
        #expect(k.status(heute: "2026-12-13") == .vorbei)
        let n = ReiseKopf(id: "t2", felder: ["json": #"{"name":"Rom","start":"2026-01-01","end":"2026-01-03"}"#])
        #expect(n.ungefaehr == nil && n.ungefaehrJahr == "")
    }
}
