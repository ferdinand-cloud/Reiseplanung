import Testing
import Foundation
@testable import YovamoKern

@Suite("Standort mit Freunden")
struct FreundeStandortTests {
    @Test func einstellungLesen() {
        let e = StandortEinstellung(felder: ["on": true, "dur": "1h", "bis": 2000.0, "nf": "c",
                                             "je": ["a": "e", "b": "off", "x": "quatsch"], "show": false, "hid": ["a": true, "b": false]])
        #expect(e.an && e.dauer == .stunde && e.bis == 2000)
        #expect(e.aktiv(jetzt: 1000) && !e.aktiv(jetzt: 3000))
        #expect(e.genauigkeit("a") == .genau && e.genauigkeit("b") == .aus && e.genauigkeit("c") == .stadt)
        #expect(e.genauigkeit("x") == .stadt)       // unbekannter Wert → Standard für neue Freunde
        #expect(!e.zeigen && e.ausgeblendet == ["a"])
        #expect(e.empfaenger(freunde: ["a", "b", "c"]) == ["a": .genau, "c": .stadt])
    }

    /// Ferdinand 20.12.2026: Ausblenden mit Dauer – hid[uid] = true (bis man es ändert) oder Zeitpunkt in ms
    @Test func ausblendenMitDauer() {
        let e = StandortEinstellung(felder: ["hid": ["a": true, "b": false, "c": 5000.0, "d": 900.0]])
        #expect(e.ausgeblendet == ["a"] && e.ausgeblendetBis == ["c": 5000, "d": 900])
        #expect(e.istAusgeblendet("a", jetzt: 1000) && !e.istAusgeblendet("b", jetzt: 1000))
        #expect(e.istAusgeblendet("c", jetzt: 1000) && !e.istAusgeblendet("c", jetzt: 6000))   // nach Ablauf wieder sichtbar
        #expect(!e.istAusgeblendet("d", jetzt: 1000))
        #expect(e.ausgeblendete(jetzt: 1000) == ["a", "c"] && e.ausgeblendete(jetzt: 6000) == ["a"])
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "UTC")!
        let jetzt = Date(timeIntervalSince1970: 86_400 * 10 + 3600 * 15)   // Tag 10, 15 Uhr UTC
        #expect(AusblendDauer.stunde.bis(jetzt: jetzt, kalender: k) == (86_400 * 10 + 3600 * 16) * 1000)
        #expect(AusblendDauer.heute.bis(jetzt: jetzt, kalender: k) == (86_400 * 11 - 1) * 1000)
        #expect(AusblendDauer.woche.bis(jetzt: jetzt, kalender: k) == (86_400 * 17 + 3600 * 15) * 1000)
        #expect(AusblendDauer.immer.bis(jetzt: jetzt, kalender: k) == nil)
        #expect(AusblendDauer.allCases.map(\.titel) == ["1 Stunde", "Bis heute Abend", "1 Woche", "Bis ich es ändere"])
    }

    /// Menü einer Person: Kapsel „Du teilst: …“, „Gerade auf Reise“ mit „Tag n von m“
    @Test func menueEinerPerson() {
        let e = StandortEinstellung(felder: ["on": true, "je": ["a": "e", "b": "c", "x": "off"], "pause": 5000.0])
        #expect(StandortLogik.teilenText(e, fuer: "a", jetzt: 6000).text == "Du teilst: Genau" && StandortLogik.teilenText(e, fuer: "a", jetzt: 6000).an)
        #expect(StandortLogik.teilenText(e, fuer: "b", jetzt: 6000).text == "Du teilst: Stadt")
        #expect(StandortLogik.teilenText(e, fuer: "a", jetzt: 4000).text == "Du teilst: Genau · pausiert" && !StandortLogik.teilenText(e, fuer: "a", jetzt: 4000).an)
        #expect(StandortLogik.teilenText(e, fuer: "a", jetzt: 6000, verborgen: true).text == "Du teilst: Genau · pausiert")
        #expect(StandortLogik.teilenText(e, fuer: "x", jetzt: 6000).text == "Du teilst nicht")
        #expect(StandortLogik.teilenText(StandortEinstellung(felder: [:]), fuer: "a", jetzt: 0).text == "Du teilst nicht")
        let mitte = StandortLogik.tagVon(start: "2026-12-18", ende: "2026-12-23", heute: "2026-12-20")
        #expect(mitte?.tag == 3 && mitte?.von == 6)
        let danach = StandortLogik.tagVon(start: "2026-12-18", ende: "2026-12-23", heute: "2026-12-30")
        #expect(danach?.tag == 6 && danach?.von == 6)
        let davor = StandortLogik.tagVon(start: "2026-12-18", ende: "2026-12-23", heute: "2026-12-01")
        #expect(davor?.tag == 1 && davor?.von == 6)
        #expect(StandortLogik.tagVon(start: "", ende: "2026-12-23", heute: "2026-12-20") == nil)
        let laeuft = ReiseKopf(id: "t1", felder: ["members": ["a", "ich"], "json": #"{"name":"New York","start":"2026-12-18","end":"2026-12-23"}"#])
        let vorbei = ReiseKopf(id: "t2", felder: ["members": ["a"], "json": #"{"name":"Rom","start":"2026-11-01","end":"2026-11-05"}"#])
        #expect(StandortLogik.reiseVon("a", reisen: [vorbei, laeuft], heute: "2026-12-20")?.id == "t1")
        #expect(StandortLogik.reiseVon("b", reisen: [vorbei, laeuft], heute: "2026-12-20") == nil)
        #expect(StandortLogik.reiseVon("a", reisen: [vorbei, laeuft], heute: "2026-12-30") == nil)
    }

    @Test func standardIstAus() {
        let e = StandortEinstellung(felder: [:])
        #expect(!e.aktiv(jetzt: 0) && e.zeigen && e.neueFreunde == .aus)
        #expect(e.empfaenger(freunde: ["a"]).isEmpty)
    }

    @Test func pause() {
        let e = StandortEinstellung(felder: ["on": true, "pause": 5000.0])
        #expect(e.pausiertBis(jetzt: 4000) == 5000 && e.pausiertBis(jetzt: 6000) == nil)
    }

    @Test func stadtRundungErfuelltRegel() {
        // Regel okPos: |la*20 - round(la*20)| < 0.001
        for x in [52.5243, 13.40111, -33.86, 151.2093, 0.024, -0.026] {
            let r = StandortLogik.runden(x)
            #expect(abs(r * 20 - (r * 20).rounded()) < 0.001)
            #expect(abs(r - x) <= 0.025 + 1e-9)
        }
    }

    @Test func eintragStadtOhneGenauenWert() throws {
        let c = try #require(StandortLogik.eintrag(breite: 52.5243, laenge: 13.4011, genauigkeit: .stadt, stadt: "Berlin", bezirk: "Mitte"))
        #expect(c.breite == 52.5 && c.laenge == 13.4 && c.stadt == "Berlin" && c.genauigkeit == .stadt)
        let g = try #require(StandortLogik.eintrag(breite: 52.524312345, laenge: 13.4011, genauigkeit: .genau, stadt: "Berlin", bezirk: "Mitte"))
        #expect(g.breite == 52.52431 && g.stadt == "Berlin, Mitte")
        #expect(StandortLogik.eintrag(breite: 1, laenge: 1, genauigkeit: .aus, stadt: "", bezirk: "") == nil)
        // nur ungefährer Standort erlaubt → höchstens Stadt
        let u = try #require(StandortLogik.eintrag(breite: 52.5243, laenge: 13.4011, genauigkeit: .genau, stadt: "Berlin", bezirk: "Mitte", nurUngefaehr: true))
        #expect(u.genauigkeit == .stadt && u.breite == 52.5)
    }

    @Test func sendenTakt() {
        var s = StandortLogik.Sendestand()
        let e: [String: StandortGenauigkeit] = ["a": .genau]
        #expect(StandortLogik.senden(stand: s, empfaenger: e, breite: 52.5, laenge: 13.4, jetzt: 0))     // erstes Mal
        s.zeit = 1_000_000; s.signatur = StandortLogik.signatur(e); s.breite = 52.5; s.laenge = 13.4
        // innerhalb 2 Min. nie, auch nicht bei Bewegung
        #expect(!StandortLogik.senden(stand: s, empfaenger: e, breite: 52.6, laenge: 13.4, jetzt: 1_060_000))
        // nach 2 Min.: nur bei > 300 m
        #expect(!StandortLogik.senden(stand: s, empfaenger: e, breite: 52.501, laenge: 13.4, jetzt: 1_200_000))
        #expect(StandortLogik.senden(stand: s, empfaenger: e, breite: 52.505, laenge: 13.4, jetzt: 1_200_000))
        // spätestens alle 15 Min.
        #expect(StandortLogik.senden(stand: s, empfaenger: e, breite: 52.5, laenge: 13.4, jetzt: 1_000_000 + 15 * 60_000))
        // geänderte Empfänger sofort
        #expect(StandortLogik.senden(stand: s, empfaenger: ["a": .stadt], breite: 52.5, laenge: 13.4, jetzt: 1_010_000))
        // nur Stadt: Bewegung innerhalb der Zelle zählt nicht
        let c: [String: StandortGenauigkeit] = ["a": .stadt]
        s.signatur = StandortLogik.signatur(c)
        #expect(!StandortLogik.senden(stand: s, empfaenger: c, breite: 52.51, laenge: 13.41, jetzt: 1_200_000))
        #expect(StandortLogik.senden(stand: s, empfaenger: c, breite: 52.6, laenge: 13.4, jetzt: 1_200_000))
        #expect(!StandortLogik.senden(stand: s, empfaenger: [:], breite: 0, laenge: 0, jetzt: 9e12))
    }

    @Test func sichtbarUndBuendeln() {
        let jetzt = 100_000_000.0
        let l = [
            FreundPosition(uid: "a", breite: 52.5, laenge: 13.4, genauigkeit: .genau, stadt: "", um: jetzt - 1000, ablauf: 0),
            FreundPosition(uid: "b", breite: 52.5005, laenge: 13.4, genauigkeit: .genau, stadt: "", um: jetzt - 500, ablauf: 0),
            FreundPosition(uid: "c", breite: 48.1, laenge: 11.5, genauigkeit: .stadt, stadt: "", um: jetzt, ablauf: jetzt - 1),   // abgelaufen
            FreundPosition(uid: "d", breite: 48.1, laenge: 11.5, genauigkeit: .stadt, stadt: "", um: jetzt - 90_000_000, ablauf: 0),  // älter als 24 Std.
            FreundPosition(uid: "e", breite: 48.1, laenge: 11.5, genauigkeit: .stadt, stadt: "", um: jetzt, ablauf: 0),  // kein Freund mehr
            FreundPosition(uid: "f", breite: 48.1, laenge: 11.5, genauigkeit: .stadt, stadt: "", um: jetzt, ablauf: 0)   // ausgeblendet
        ]
        let v = StandortLogik.sichtbar(l, freunde: ["a", "b", "c", "d", "f"], ausgeblendet: ["f"], jetzt: jetzt)
        #expect(v.map(\.uid) == ["a", "b"])
        #expect(StandortLogik.sichtbar(l, freunde: ["f"], ausgeblendet: ["f"], jetzt: jetzt, alle: true).map(\.uid) == ["f"])
        let g = StandortLogik.buendeln(v, abstand: 100)
        #expect(g.count == 1 && g[0].mitglieder.map(\.uid) == ["b", "a"])   // neueste vorn
        #expect(StandortLogik.buendeln(v, abstand: 10).count == 2)
    }

    @Test func texte() {
        #expect(StandortLogik.vorZeit(0, jetzt: 10_000) == "gerade eben")
        #expect(StandortLogik.vorZeit(0, jetzt: 5 * 60_000) == "vor 5 Min.")
        #expect(StandortLogik.vorZeit(0, jetzt: 2 * 3_600_000) == "vor 2 Std.")
        #expect(StandortLogik.kmText(400) == "< 1 km")
        #expect(StandortLogik.kmText(3400) == "3,4 km")
        #expect(StandortLogik.kmText(120_400) == "120 km")
        var e = StandortEinstellung(felder: ["on": true, "nf": "c"])
        #expect(StandortLogik.zusammenfassung(e, freunde: ["a", "b"], jetzt: 0, uhr: { _ in "x" }) == "An · 2 Freunde · immer")
        e.pause = 10
        #expect(StandortLogik.zusammenfassung(e, freunde: ["a"], jetzt: 0, uhr: { _ in "14:05" }) == "Pausiert bis 14:05")
        #expect(StandortLogik.zusammenfassung(StandortEinstellung(), freunde: [], jetzt: 0, uhr: { _ in "" }) == "Aus")
    }

    @Test func bisHeuteAbend() throws {
        var k = Calendar(identifier: .gregorian); k.timeZone = TimeZone(identifier: "Europe/Berlin")!
        let jetzt = try #require(k.date(from: DateComponents(year: 2026, month: 12, day: 13, hour: 10)))
        let b = try #require(StandortLogik.bis(.heute, jetzt: jetzt, kalender: k))
        #expect(k.component(.hour, from: b) == 23 && k.component(.day, from: b) == 13)
        #expect(StandortLogik.bis(.immer, jetzt: jetzt) == nil)
        #expect(StandortLogik.bis(.stunde, jetzt: jetzt) == jetzt.addingTimeInterval(3600))
    }
}

@Suite("Startseite je nach Lage")
struct StartLageTests {
    func kopf(_ id: String, _ a: String, _ b: String, beobachter: [String] = []) -> ReiseKopf {
        ReiseKopf(id: id, felder: ["json": #"{"name":"\#(id)","start":"\#(a)","end":"\#(b)"}"#, "viewers": beobachter])
    }

    @Test func eigeneLaufendeReise() {
        let r = [kopf("alt", "2026-11-01", "2026-11-05"), kopf("jetzt", "2026-12-10", "2026-12-20")]
        #expect(StartLage.waehlen(r, ich: "me", heute: "2026-12-13") == StartWahl(modus: .tag, id: "jetzt"))
    }

    @Test func reiseInZweiWochen() {
        let r = [kopf("bald", "2026-12-27", "2026-12-30"), kopf("spaeter", "2027-03-01", "2027-03-05")]
        #expect(StartLage.waehlen(r, ich: "me", heute: "2026-12-13") == StartWahl(modus: .reise, id: "bald"))
        #expect(StartLage.waehlen(r, ich: "me", heute: "2026-12-12") == StartWahl(modus: .welt, id: "bald"))
    }

    @Test func beobachteteReise() {
        let r = [kopf("eigen", "2026-12-20", "2026-12-22"), kopf("hannah", "2026-12-10", "2026-12-20", beobachter: ["me"])]
        // beobachtete laufende Reise vor eigener in ≤ 14 Tagen (F1), eigene als kleine Zeile
        #expect(StartLage.waehlen(r, ich: "me", heute: "2026-12-13") == StartWahl(modus: .folge, id: "hannah", eigene: "eigen"))
        // beobachtete zählt nie als eigene laufende Reise
        #expect(StartLage.waehlen([r[1]], ich: "me", heute: "2026-12-13")?.modus == .folge)
        let bald = [kopf("x", "2026-12-15", "2026-12-18", beobachter: ["me"])]
        #expect(StartLage.waehlen(bald, ich: "me", heute: "2026-12-13")?.modus == .bald)
        let zurueck = [kopf("y", "2026-12-01", "2026-12-11", beobachter: ["me"])]
        #expect(StartLage.waehlen(zurueck, ich: "me", heute: "2026-12-13")?.modus == .zurueck)
        #expect(StartLage.waehlen(zurueck, ich: "me", heute: "2026-12-14")?.modus == .welt)
    }

    @Test func mehrNeuesZuerst() {
        let r = [kopf("a", "2026-12-12", "2026-12-20", beobachter: ["me"]), kopf("b", "2026-12-10", "2026-12-20", beobachter: ["me"])]
        #expect(StartLage.waehlen(r, ich: "me", heute: "2026-12-13")?.id == "a")
        #expect(StartLage.waehlen(r, ich: "me", heute: "2026-12-13", neu: { $0 == "b" ? 3 : 0 })?.id == "b")
    }

    @Test func ohneReiseNichts() {
        #expect(StartLage.waehlen([], ich: "me", heute: "2026-12-13") == nil)
    }

    @Test func weltReihenfolge() {
        let r = [kopf("vorbei", "2026-01-01", "2026-01-05"), kopf("ohne", "", ""), kopf("kommt", "2027-02-01", "2027-02-05"),
                 kopf("fremd", "2026-12-01", "2026-12-30", beobachter: ["me"]), kopf("laeuft", "2026-12-01", "2026-12-30")]
        #expect(StartLage.weltReisen(r, ich: "me", heute: "2026-12-13").map(\.id) == ["laeuft", "kommt", "vorbei", "ohne", "fremd"])
        #expect(StartLage.kapsel(r[2], heute: "2026-11-01") == "Februar 2027")
        #expect(StartLage.kapsel(r[2], heute: "2027-01-31") == "Morgen")
        #expect(StartLage.kapsel(r[1], heute: "2026-12-13") == "Ohne Datum")
    }

    @Test func pauseFuenfStunden() {
        #expect(StartLage.nachPause(verlassen: nil, jetzt: 0))
        #expect(!StartLage.nachPause(verlassen: 0 + 1, jetzt: 4 * 3_600_000))
        #expect(StartLage.nachPause(verlassen: 1, jetzt: 6 * 3_600_000))
    }

    @Test func zeitraumText() {
        #expect(StartLage.zeitraum("2026-12-03", "2026-12-09", heute: "2026-12-01") == "3.–9. Dez")
        #expect(StartLage.zeitraum("2026-12-28", "2027-01-04", heute: "2026-12-01") == "28. Dez – 4. Jan 2027")
        #expect(StartLage.wochentag("2026-12-13") == "So")
        #expect(StartLage.tage("2026-12-13", "2026-12-27") == 14)
    }

    @Test func tagUndReise() throws {
        let r = try Reise(id: "t", jsonText: """
        {"start":"2026-12-13","end":"2026-12-15","places":{"h":{"n":"Hotel","k":"hotel"},"a":{"n":"A"},"b":{"n":"B"}},
         "order":{"2026-12-13":["h","a","b"],"2026-12-14":["h"]},"done":{"a":true}}
        """)
        #expect(StartLage.geplanteTage(r) == ["2026-12-13"])
        let n = try #require(StartLage.alsNaechstes(r, tag: "2026-12-13"))
        #expect(n.ort.id == "b" && !n.erster)
        #expect(StartLage.alsNaechstes(r, tag: "2026-12-14") == nil)
    }
}

@Suite("Beobachter-Start und Wetter")
struct BeobachtenTests {
    @Test func neuesUndAktiv() throws {
        let jetzt = 1_797_150_000_000.0   // 13.12.2026 ~08:20 UTC
        let r = try Reise(id: "t", jsonText: """
        {"start":"2026-12-10","end":"2026-12-20","places":{"p":{"n":"P","la":40.7,"lo":-74}},
         "photos":{"p":["f1","f2"]},
         "akt":{"ph_f1":{"t":"ph","p":"p","ph":"f1","by":"hannah","at":\(jetzt - 3_600_000)},"ph_f2":{"t":"ph","p":"p","ph":"f2","by":"me","at":\(jetzt - 100 * 3_600_000)}},
         "journal":{"2026-12-13":{"text":"Schön"},"2026-12-01":{"text":"alt"}},
         "orte":[{"n":"Boston","from":"2026-12-10","to":"2026-12-12","la":42.3,"lo":-71},{"n":"New York","from":"2026-12-13","to":"2026-12-20","la":40.7,"lo":-74}],
         "obsV":{"akt":false}}
        """)
        let n = Beobachten.neu(r, gesehen: nil, heute: "2026-12-13", jetzt: jetzt)
        #expect(n.fotos.map(\.foto) == ["f1"] && n.erstes)
        #expect(n.tagebuch == ["2026-12-13"])
        #expect(Beobachten.zuletztAktiv(r, ich: "me", jetzt: jetzt) == jetzt - 3_600_000)
        #expect(Beobachten.ziel(r, heute: "2026-12-13", jetzt: jetzt)?.name == "New York")
        let t = Beobachten.tag(r, heute: "2026-12-13")
        #expect(t.nummer == 4 && t.von == 11)
        #expect(Beobachten.sicht(r) == Beobachten.Sicht(aktiv: false, ort: true))
        #expect(Beobachten.aktivText(jetzt - 3 * 3_600_000, jetzt: jetzt) == "vor 3 Std. aktiv")
    }

    @Test func wetterLesen() throws {
        let j = #"{"properties":{"timeseries":[{"time":"x","data":{"instant":{"details":{"air_temperature":-2.6}},"next_1_hours":{"summary":{"symbol_code":"lightsnowshowers_night"}}}}]}}"#
        let w = try #require(MetWetter.lesen(Data(j.utf8)))
        #expect(w.temperatur == -3 && w.text == "Schneeschauer")
        #expect(MetWetter.text("clearsky_day") == "klar")
        #expect(MetWetter.text("heavyrainandthunder") == "Gewitter")
        #expect(MetWetter.sfSymbol("clearsky_night") == "moon.stars")
        #expect(MetWetter.vier(52.123456) == "52.1235")
        #expect(MetWetter.lesen(Data("{}".utf8)) == nil)
    }
}
