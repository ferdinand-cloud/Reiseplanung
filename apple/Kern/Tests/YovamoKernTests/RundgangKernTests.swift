import Foundation
import Testing
@testable import YovamoKern

@Suite("Rundgang (Skript 24.12.2026)")
struct RundgangKernTests {
    @Test func kartenVollstaendig() {
        #expect(Rundgang.karten.count == 34)
        #expect(Set(Rundgang.karten.map(\.id)).count == 34)
        #expect((1...6).map { k in Rundgang.karten.filter { $0.kapitel == k }.count } == [4, 5, 4, 4, 4, 4])
        #expect(Rundgang.karten.filter { $0.kapitel == Rundgang.beobachter }.count == 6)
        // jede Stelle der App hat genau eine Karte, jede Karte in 1–6 eine Stelle
        let ziele = Rundgang.karten.compactMap(\.ziel)
        #expect(Set(ziele) == Set(Rundgang.Ziel.allCases) && ziele.count == Rundgang.Ziel.allCases.count)
        #expect(Rundgang.karten.filter { (1...6).contains($0.kapitel) }.allSatisfy { $0.ziel != nil })
        #expect(Rundgang.karte("B3")?.bild == "rundgang-b3" && Rundgang.karte("1.1")?.bild == "rundgang-1-1")
    }

    @Test func kurzfassungHatNeunKarten() {
        for w in [Rundgang.Weg.planen, .unterwegs, .alles] {
            var s = Rundgang.Stand()
            s.waehlen(w)
            #expect(s.reihe.count == 9)
        }
        var s = Rundgang.Stand()
        s.waehlen(.planen)
        #expect(s.karte == "1.1")
        #expect(s.reihe.map(\.id) == ["0.1", "0.2", "1.1", "2.1", "4.1", "6.1", "3.1", "5.1", "7.1"])
        s.waehlen(.unterwegs)
        #expect(s.reihe.map(\.id) == ["0.1", "0.2", "3.1", "4.1", "5.1", "1.1", "2.1", "6.1", "7.1"])
    }

    @Test func vorDerWahlGehtEsNichtWeiter() {
        var s = Rundgang.Stand()
        #expect(s.weiter() && s.karte == "0.2")
        #expect(!s.weiter() && s.karte == "0.2")
        #expect(s.zurueck() && !s.zurueck())
    }

    @Test func mehrDazuOeffnetDasKapitel() {
        var s = Rundgang.Stand()
        s.waehlen(.planen)
        #expect(Rundgang.mehr(s.aktuell) == 3)
        s.vertiefen()
        #expect(s.karte == "1.2" && s.reihe.count == 12)
        #expect(Rundgang.mehr(s.aktuell) == 0)
        #expect(s.zurueck() && s.karte == "1.1")
        for _ in 0..<4 { s.weiter() }
        #expect(s.karte == "2.1")
    }

    @Test func balkenJeKapitel() {
        var s = Rundgang.Stand()
        let vorher = s.balken.count
        #expect(s.balken.first == 0.5)
        s.waehlen(.planen)
        #expect(s.balken.count == vorher && vorher == 8)
        #expect(s.balken.prefix(3) == [1, 1, 0])
        s.vertiefen()
        #expect(s.balken[1] == 0.5)
        while s.weiter() {}
        #expect(s.amEnde && s.balken.allSatisfy { $0 == 1 })
        s.neuWennFertig()
        #expect(s.karte == "0.1" && s.weg == nil)
    }

    @Test func einladungFuehrtInDenBeobachterWeg() {
        var s = Rundgang.Stand(einladung: .init(reise: "t1", name: "Lena", ziel: "Lissabon"))
        #expect(s.reihe.map(\.id) == ["0.1", "B1", "B2", "B3", "B4", "B5", "B6", "7.1"])
        s.weiter()
        #expect(Rundgang.text(s.aktuell, einladung: s.einladung).hasPrefix("Lena nimmt dich mit nach Lissabon."))
        #expect(Rundgang.text(s.aktuell, einladung: .init(reise: "t", name: "Lena", ziel: "")).hasPrefix("Lena nimmt dich mit auf die Reise."))
        #expect(Rundgang.text(s.aktuell, einladung: nil).hasPrefix("Hannah nimmt dich mit nach New York."))
    }

    @Test func standUeberlebtNeustart() {
        var s = Rundgang.Stand()
        s.waehlen(.unterwegs); s.vertiefen()
        #expect(Rundgang.Stand.lesen(s.daten) == s)
        #expect(Rundgang.Stand.lesen(Data("{}".utf8)) == nil)
        let alt = String(decoding: s.daten ?? Data(), as: UTF8.self).replacingOccurrences(of: "\"3.2\"", with: "\"9.9\"")
        #expect(Rundgang.Stand.lesen(Data(alt.utf8)) == nil)
    }

    @Test func frageNurFuerNeueKonten() {
        let j = Date()
        #expect(Rundgang.fragen(erstellt: j.addingTimeInterval(-3600), jetzt: j, schonGefragt: false, schonGesehen: false))
        #expect(!Rundgang.fragen(erstellt: j.addingTimeInterval(-3600), jetzt: j, schonGefragt: true, schonGesehen: false))
        #expect(!Rundgang.fragen(erstellt: j.addingTimeInterval(-3600), jetzt: j, schonGefragt: false, schonGesehen: true))
        #expect(!Rundgang.fragen(erstellt: j.addingTimeInterval(-8 * 86_400), jetzt: j, schonGefragt: false, schonGesehen: false))
        #expect(!Rundgang.fragen(erstellt: nil, jetzt: j, schonGefragt: false, schonGesehen: false))
    }
}

@Suite("Beispielreise New York")
struct BeispielNewYorkTests {
    let heute = "2027-05-12"
    var r: Reise { BeispielNewYork.reise(heute: heute) }

    @Test func hatAllesWasDerRundgangZeigt() {
        #expect(r.name == "New York und Boston")
        #expect(r.tage.count == 7)
        #expect(r.ziele.map(\.name) == ["New York", "Boston"])
        #expect(r.fluege.first?.von?.code == "FRA" && r.fluege.first?.nach?.code == "JFK")
        #expect(r.orte["bsp_s1"]?.istPlatzhalter == true)
        #expect(r.alternativen("bsp_s1").count == 3)
        #expect(r.echteStopps(heute).count >= 3)
        #expect(!r.fotos("bsp_p1").isEmpty)
        #expect(r.offlineGebiet != nil)
        #expect(r.orte.values.filter { $0.hatLage }.count >= 13)
    }

    @Test func eineNachtIstOffen() {
        let belegt = r.hotels.reduce(0) { $0 + Datum.naechte($1.von, $1.bis) }
        #expect(Datum.naechte(r.start, r.ende) - belegt == 1)
    }

    @Test func abrechnungGehtAuf() {
        let s = Abrechnung.stand(BeispielNewYork.ausgaben(jetzt: 1_800_000_000_000), personen: [BeispielNewYork.ich, BeispielNewYork.hannah, BeispielNewYork.jonas],
                                 konfig: BeispielNewYork.abrechnung, ich: BeispielNewYork.ich)
        #expect(s.salden.reduce(0) { $0 + $1.cent } == 0)
        #expect(s.gesamt > 50_000)
        #expect(Abrechnung.fehlendeKurse(BeispielNewYork.ausgaben(jetzt: 1), konfig: BeispielNewYork.abrechnung).isEmpty)
    }

    @Test func zielLissabon() {
        #expect(BeispielNewYork.ziel.name == "Lissabon")
        #expect(BeispielNewYork.ziel.orte.count == 3)
    }
}
