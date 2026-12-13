import Foundation
import Testing
@testable import YovamoKern

@Suite("Fotos zuordnen")
struct FotoZuordnenTests {
    let zone = TimeZone(identifier: "Europe/Berlin")!

    func tag(_ j: Int, _ m: Int, _ t: Int, _ h: Int = 12) -> Date {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = zone
        return k.date(from: DateComponents(year: j, month: m, day: t, hour: h))!
    }

    /// Reise 2015 mit Rom (Juli) und Neapel (August)
    var reise: JSONWert {
        .objekt([
            "pz": .objekt(["y": .zahl(2015)]),
            "lists": .liste([.objekt(["id": .text("l_main")])]),
            "places": .objekt([:]),
            "orte": .liste([
                .objekt(["id": .text("o1"), "n": .text("Rom"), "la": .zahl(41.9), "lo": .zahl(12.5),
                         "pz": .objekt(["m": .liste([.zahl(7)])])]),
                .objekt(["id": .text("o2"), "n": .text("Neapel"), "la": .zahl(40.85), "lo": .zahl(14.27),
                         "pz": .objekt(["m": .liste([.zahl(8)])])]),
            ]),
        ])
    }

    @Test func zeitfensterWieWebApp() {
        let f = FotoZuordnen.fenster(.init(jahr: 2015, jahreszeit: "wi"), basisJahr: nil, zone: zone)
        #expect(FotoZuordnen.passt(f, tag(2016, 1, 10), zone: zone) == true)   // Winter 2015 reicht bis Feb. 2016
        #expect(FotoZuordnen.passt(f, tag(2015, 1, 10), zone: zone) == false)
        #expect(FotoZuordnen.passt(f, nil, zone: zone) == nil)
        let g = FotoZuordnen.fenster(.init(von: "2015-07-12", bis: "2015-07-19"), basisJahr: nil, zone: zone)
        #expect(FotoZuordnen.passt(g, tag(2015, 7, 10, 1), zone: zone) == true)   // 2 Tage vorher
        #expect(FotoZuordnen.passt(g, tag(2015, 7, 21, 23), zone: zone) == true)  // bis Ende 2 Tage danach
        #expect(FotoZuordnen.passt(g, tag(2015, 7, 23), zone: zone) == false)
        #expect(FotoZuordnen.passt(nil, tag(1999, 1, 1), zone: zone) == true)
    }

    @Test func vorsortierenNachOrtUndZeit() {
        let fotos = [
            FotoZuordnen.Foto(index: 0, wann: tag(2015, 8, 3), breite: nil, laenge: nil),          // Zeit → Neapel
            FotoZuordnen.Foto(index: 1, wann: tag(2015, 7, 2), breite: 41.89, laenge: 12.49),      // Ort → Rom
            FotoZuordnen.Foto(index: 2, wann: tag(2018, 7, 2), breite: nil, laenge: nil),          // passt nicht
            FotoZuordnen.Foto(index: 3, wann: nil, breite: nil, laenge: nil),                      // Reise allgemein
            FotoZuordnen.Foto(index: 4, wann: tag(2019, 5, 5), breite: 40.86, laenge: 14.26),      // am Ort, Zeit anders
        ]
        let s = FotoZuordnen.sortieren(reise, fotos, zone: zone)
        #expect(s.map(\.index) == [1, 0, 2, 4, 3])   // nach Aufnahmezeit, ohne Zeit zuletzt
        let g = Dictionary(uniqueKeysWithValues: s.map { ($0.index, $0.gruppe) })
        #expect(g[0] == "o2" && g[1] == "o1" && g[2] == "x" && g[3] == "*" && g[4] == "o2")
        #expect(s.first { $0.index == 2 }?.an == false)
        let a = FotoZuordnen.abschnitte(reise, s)
        #expect(a.map(\.schluessel) == ["o1", "o2", "*", "x"])
        #expect(a[0].unter == "Juli 2015")
        #expect(a[2].titel == "Weitere Fotos der Reise")
    }

    @Test func zieleUndFotospots() {
        var s = FotoZuordnen.sortieren(reise, [
            FotoZuordnen.Foto(index: 0, wann: tag(2015, 7, 2, 10), breite: 41.89, laenge: 12.49),
            FotoZuordnen.Foto(index: 1, wann: tag(2015, 7, 2, 11), breite: 41.8901, laenge: 12.4901),   // < 75 m, gleicher Tag
            FotoZuordnen.Foto(index: 2, wann: tag(2015, 8, 3), breite: nil, laenge: nil),
            FotoZuordnen.Foto(index: 3, wann: tag(2015, 8, 4), breite: nil, laenge: nil),
            FotoZuordnen.Foto(index: 4, wann: tag(2018, 1, 1), breite: nil, laenge: nil),
        ], zone: zone)
        s[s.firstIndex { $0.index == 4 }!].an = true   // „trotzdem übernehmen“ → Fotos der Reise
        let z = FotoZuordnen.ziele(s, zone: zone)
        #expect(z.count == 3)
        #expect(z[0].stadt == nil && z[0].fotos.count == 2 && z[0].tag == "2015-07-02")
        #expect(z[1].stadt == "o2" && z[1].fotos.count == 2)
        #expect(z[2].stadt == "*")

        var r = FotoZuordnen.stadtSpotAnlegen(reise, id: "w1", stadt: "o2")
        #expect(r["places"]?["w1"]?["n"]?.text == "Fotos aus Neapel")
        #expect(r["places"]?["w1"]?["rnc"]?.text == "o2")
        #expect(r["places"]?["w1"]?["list"]?.text == "l_main")
        #expect(r["done"]?["w1"]?.istWahr == true)
        #expect(FotoZuordnen.stadtSpot(r, stadt: "o2") == "w1")
        #expect(FotoZuordnen.stadtSpotAnlegen(r, id: "w1", stadt: "o2") == r)   // gibt es schon
        r = FotoZuordnen.ortSpotAnlegen(r, id: "w2", breite: 41.123456789, laenge: 12.5, name: "Fotospot", notiz: "Foto vom 2.7.2015, 10:00 Uhr")
        #expect(r["places"]?["w2"]?["la"]?.zahl == 41.123457)
        #expect(FotoZuordnen.stadtSpot(r, stadt: "*") == nil)
        r = FotoZuordnen.spotEntfernen(r, id: "w2")
        #expect(r["places"]?["w2"] == nil && r["done"]?["w2"] == nil)
    }
}
