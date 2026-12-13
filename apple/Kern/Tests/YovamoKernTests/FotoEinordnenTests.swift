import Foundation
import Testing
@testable import YovamoKern

@Suite("Fotos einordnen wie addPhotos/libApply/camTarget")
struct FotoEinordnenTests {
    @Test func gruppenNachTagUndNaehe() {
        let a = [
            FotoEinordnen.Aufnahme(breite: 52.5200, laenge: 13.4050, tag: "2027-05-10", wann: 2000),
            FotoEinordnen.Aufnahme(breite: 52.5203, laenge: 13.4052, tag: "2027-05-10", wann: 1000), // ~35 m → gleiche Gruppe
            FotoEinordnen.Aufnahme(breite: 52.5203, laenge: 13.4052, tag: "2027-05-11", wann: 3000), // anderer Tag
            FotoEinordnen.Aufnahme(breite: 52.5300, laenge: 13.4050, tag: "2027-05-10", wann: 4000), // > 1 km
            FotoEinordnen.Aufnahme(breite: nil, laenge: nil, tag: "", wann: nil),
        ]
        let g = FotoEinordnen.gruppen(a, mitMetadaten: true)
        #expect(g.map(\.indizes) == [[0, 1], [2], [3], [4]])
        #expect(g[0].wann == 1000)
        #expect(g.last?.aktuell == true)
        let ohne = FotoEinordnen.gruppen(a, mitMetadaten: false)
        #expect(ohne.count == 1 && ohne[0].aktuell && ohne[0].indizes == [0, 1, 2, 3, 4])
    }

    @Test func anhaengenUndPrivat() throws {
        let r = try JSONWert(jsonText: #"{"photos":{"p1":["a"]}}"#)
        let n = FotoEinordnen.anhaengen(r, ort: "p1", fotos: ["a", "b"], privat: true)
        #expect(n["photos"]?["p1"]?.textListe == ["a", "b"])
        #expect(n["privPh"]?["b"]?.istWahr == true)
        #expect(FotoEinordnen.anhaengen(r, ort: "p2", fotos: ["c"], privat: false)["privPh"] == nil)
    }

    @Test func fotospotImTagesplanBesucht() throws {
        let r = try JSONWert(jsonText: #"{"places":{"x":{"n":"Café"}},"order":{"2027-05-10":["x","y"]},"done":{"x":true},"lists":[{"id":"L1"}]}"#)
        let n = FotoEinordnen.fotospot(r, id: "w1", breite: 52.1234567, laenge: 13.7654321, name: "Fotospot", notiz: "Foto vom 10.5., 14:05 Uhr",
                                       tag: "2027-05-10", reiseTage: ["2027-05-10"], zeit: "14:05")
        #expect(n["places"]?["w1"]?["k"]?.text == "photo")
        #expect(n["places"]?["w1"]?["list"]?.text == "L1")
        #expect(n["places"]?["w1"]?["la"]?.zahl == 52.123457)
        #expect(n["order"]?["2027-05-10"]?.textListe == ["x", "w1", "y"], "hinter den erledigten")
        #expect(n["done"]?["w1"]?.istWahr == true)
        #expect(n["times"]?["w1"]?.text == "14:05")
        #expect(n["places"]?["x"]?["n"]?.text == "Café")
    }

    @Test func fotospotAusserhalbDerReiseNurGemerkt() throws {
        let r = try JSONWert(jsonText: #"{"places":{},"order":{}}"#)
        let n = FotoEinordnen.fotospot(r, id: "w2", breite: nil, laenge: nil, name: "Fotospot", notiz: "", tag: "2027-06-01",
                                       reiseTage: ["2027-05-10"], zeit: "09:00")
        #expect(n["places"]?["w2"] != nil)
        #expect(n["places"]?["w2"]?["la"] == nil)
        #expect(n["order"]?["2027-06-01"] == nil)
        #expect(n["done"]?["w2"] == nil)
    }

    @Test func kennungWieWebApp() {
        let k = FotoEinordnen.kennung("ph", jetzt: 1_765_000_000_000)
        #expect(k.hasPrefix("ph" + String(Int64(1_765_000_000_000), radix: 36)))
        #expect(k.count == 2 + String(Int64(1_765_000_000_000), radix: 36).count + 4)
        #expect(k.range(of: "^[A-Za-z0-9_-]{1,80}$", options: .regularExpression) != nil, "Storage-Regel okFile")
    }
}
