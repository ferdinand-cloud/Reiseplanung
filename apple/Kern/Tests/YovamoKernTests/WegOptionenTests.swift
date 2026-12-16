import Foundation
import Testing
@testable import YovamoKern

@Suite("Routenoptionen je Etappe")
struct WegOptionenTests {
    func reise(_ extra: String = "") throws -> Reise {
        try Reise(id: "t", jsonText: """
        {"name":"T","start":"2026-12-10","end":"2026-12-11",
         "places":{"a":{"n":"A","la":52.5,"lo":13.4},"b":{"n":"B","la":52.51,"lo":13.4}},
         "order":{"2026-12-10":["a","b"]}\(extra)}
        """)
    }

    @Test func lesenMitAltemSchluessel() throws {
        let r = try reise(#","legOpt":{"2026-12-10|a>b":{"t":"arr","tm":"10:30","p":["sub"],"av":"toll"}}"#)
        let o = r.wegOptionen(tag: "2026-12-10", nach: "b")
        #expect(o.zeit == .ankunft && o.uhr == "10:30" && o.bevorzugt == ["sub"] && o.meiden == "toll")
        #expect(o.text(auto: false, heute: false) == "Optionen: Ankunft bis 10:30 · U-Bahn bevorzugt")
        #expect(o.text(auto: true, heute: false) == "Optionen: Mautstraßen meiden")
        #expect(WegOptionen().text(auto: false, heute: true) == "Optionen: Abfahrt jetzt")
        #expect(WegOptionen().text(auto: false, heute: false) == "Optionen: Abfahrt wie geplant")
    }

    @Test func speichernBehaeltAndereArt() throws {
        let alt = WegOptionen(zeit: .abfahrt, uhr: "09:00", bevorzugt: ["bus"], meiden: "")
        let auto = WegOptionen.uebernehmen(alt: alt, neu: WegOptionen(meiden: "motorway"), auto: true)
        #expect(auto.bevorzugt == ["bus"] && auto.uhr == "09:00" && auto.meiden == "motorway")
        let oe = WegOptionen.uebernehmen(alt: auto, neu: WegOptionen(zeit: .abfahrt, uhr: ""), auto: false)
        #expect(oe.zeit == .jetzt && oe.bevorzugt.isEmpty && oe.meiden == "motorway")
    }

    @Test func schreibenFussWirdOepnvUndLegAltFaelltWeg() throws {
        let r = try reise(#","legMode":{"2026-12-10|>b":"walk"},"legAlt":{"2026-12-10|>b":1}"#)
        let n = ReiseAenderung.wegOptionen(tag: "2026-12-10", nach: "b", optionen: WegOptionen(bevorzugt: ["ferry"])).anwenden(auf: r.roh)
        #expect(n["legMode"]?.objekt?["2026-12-10|>b"]?.text == "oepnv")
        #expect(n["legAlt"]?.objekt?.isEmpty == true)
        #expect(n["legOpt"]?.objekt?["2026-12-10|>b"]?.objekt?["p"]?.liste?.count == 1)
        let leer = ReiseAenderung.wegOptionen(tag: "2026-12-10", nach: "b", optionen: WegOptionen()).anwenden(auf: n)
        #expect(leer["legOpt"]?.objekt?.isEmpty == true)
    }

    @Test func autoMeidenInValhalla() throws {
        let u = try #require(Navigation.valhallaAdresse(art: .auto, punkte: [Lage(breite: 1, laenge: 1), Lage(breite: 2, laenge: 2)],
                                                         optionen: .init(), meiden: "toll"))
        #expect(u.absoluteString.removingPercentEncoding?.contains("\"use_tolls\":0") == true)
    }
}
