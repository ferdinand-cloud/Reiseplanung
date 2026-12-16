import Testing
@testable import YovamoKern

@Suite("Wegpunkte und Vorschläge auf dem Weg")
struct WegpunkteTests {
    func reise(_ via: String = "{}") throws -> Reise {
        try Reise(id: "t", jsonText: """
        {"name":"T","start":"2026-12-10","end":"2026-12-11",
         "places":{"a":{"n":"A","la":52.5,"lo":13.4},"b":{"n":"B","la":52.51,"lo":13.4},
                   "w":{"n":"Café Weg","c":"cafe","la":52.505,"lo":13.401},"f":{"n":"Fern","c":"bar","la":52.6,"lo":13.6}},
         "order":{"2026-12-10":["a","b"]},"via":\(via)}
        """)
    }

    @Test func schreibenUndLesen() throws {
        let r = try reise(#"{"2026-12-10|a>b":[[52.1,13.1]]}"#)
        #expect(r.wegpunkte(tag: "2026-12-10", nach: "b") == [Lage(breite: 52.1, laenge: 13.1)])   // alter Schlüssel
        let n = ReiseAenderung.wegpunkte(tag: "2026-12-10", nach: "b", punkte: [Lage(breite: 52.5051234567, laenge: 13.4)]).anwenden(auf: r.roh)
        #expect(n["via"]?.objekt?.keys.sorted() == ["2026-12-10|>b"])
        let neu = Reise(id: "t", roh: n)
        #expect(neu.wegpunkte(tag: "2026-12-10", nach: "b") == [Lage(breite: 52.505123, laenge: 13.4)])
        #expect(neu.kartenWege(tag: "2026-12-10", beobachter: false).first?.wegpunkte.count == 1)
        let leer = ReiseAenderung.wegpunkte(tag: "2026-12-10", nach: "b", punkte: []).anwenden(auf: n)
        #expect(leer["via"]?.objekt?.isEmpty == true)
    }

    @Test func idAendertSichMitWegpunkt() throws {
        let r = try reise()
        let ohne = r.kartenWege(tag: "2026-12-10", beobachter: false)[0].id
        let n = Reise(id: "t", roh: ReiseAenderung.wegpunkte(tag: "2026-12-10", nach: "b", punkte: [Lage(breite: 52.505, laenge: 13.41)]).anwenden(auf: r.roh))
        #expect(n.kartenWege(tag: "2026-12-10", beobachter: false)[0].id != ohne)
    }

    @Test func einfuegenAnGuenstigsterStelle() {
        let a = Lage(breite: 0, laenge: 0), b = Lage(breite: 0, laenge: 0.03)
        let v = [Lage(breite: 0, laenge: 0.01), Lage(breite: 0, laenge: 0.02)]
        let neu = Reise.wegpunktEinfuegen(Lage(breite: 0.001, laenge: 0.025), in: v, von: a, nach: b)
        #expect(neu.count == 3)
        #expect(neu[2].laenge == 0.025)
        let vorn = Reise.wegpunktEinfuegen(Lage(breite: 0.001, laenge: 0.005), in: v, von: a, nach: b)
        #expect(vorn[0].laenge == 0.005)
    }

    @Test func gemerktNahAmWeg() throws {
        let r = try reise()
        let w = r.kartenWege(tag: "2026-12-10", beobachter: false)[0]
        let g = WegVorschlaege.gemerkt(r, weg: w)
        #expect(g.map(\.ortId) == ["w"])                     // „Fern“ liegt weit weg
        #expect(g[0].abstand < 100)
    }

    @Test func inZielenNahAmWeg() throws {
        let r = try reise()
        let z = try Reise(id: "z1", jsonText: #"""
        {"name":"Berlin","ziel":1,"places":{"p":{"n":"Bäckerei","c":"cafe","la":52.506,"lo":13.4005},
          "q":{"n":"Café Weg","c":"cafe","la":52.5051,"lo":13.401},"x":{"n":"Weit","la":52.7,"lo":13.4},"v":{"n":"Bäckerei","of":"p","la":52.506,"lo":13.4005}}}
        """#)
        let l = WegVorschlaege.inZielen([z], reise: r, pfad: WegVorschlaege.pfad(r.kartenWege(tag: "2026-12-10", beobachter: false)[0]))
        #expect(l.map(\.name).sorted() == ["Bäckerei", "Café Weg"])
        #expect(l.first { $0.name == "Bäckerei" }?.unterzeile == "gemerkt in „Berlin“")
        #expect(l.first { $0.name == "Bäckerei" }?.ortId == nil)
        #expect(l.first { $0.name == "Café Weg" }?.inReise == true)
    }

    @Test func vonFreundenNahAmWeg() throws {
        let r = try reise()
        let b = [Beitrag(id: "b1", von: "u1", roh: try JSONWert(jsonText: #"{"n":"Eisdiele","c":"cafe","la":52.507,"lo":13.4004,"rating":1,"hl":true}"#)),
                 Beitrag(id: "b2", von: "u2", roh: try JSONWert(jsonText: #"{"n":"Fernbar","la":52.7,"lo":13.4}"#))]
        let l = WegVorschlaege.vonFreunden(b, name: { $0 == "u1" ? "anna" : "" }, reise: r,
                                           pfad: WegVorschlaege.pfad(r.kartenWege(tag: "2026-12-10", beobachter: false)[0]))
        #expect(l.map(\.name) == ["Eisdiele"])
        #expect(l[0].unterzeile == "@anna · Outstanding · ★ Highlight")
        #expect(l[0].id == "fr|b1")
    }

    @Test func oeffentlichLesen() throws {
        let r = try reise()
        let j = try JSONWert(jsonText: """
        {"elements":[
          {"type":"node","id":1,"lat":52.505,"lon":13.4005,"tags":{"name":"Museum X","tourism":"museum","addr:street":"Weg","addr:housenumber":"3"}},
          {"type":"node","id":2,"lat":52.5051,"lon":13.4005,"tags":{"name":"Museum X","tourism":"museum"}},
          {"type":"way","id":3,"center":{"lat":52.505,"lon":13.401},"tags":{"name":"Café Weg","amenity":"cafe"}},
          {"type":"node","id":4,"lat":52.7,"lon":13.4,"tags":{"name":"Zu weit","amenity":"bar"}}
        ]}
        """)
        let l = WegVorschlaege.oeffentlich(j, pfad: WegVorschlaege.pfad(r.kartenWege(tag: "2026-12-10", beobachter: false)[0]), reise: r)
        #expect(l.map(\.name).sorted() == ["Café Weg", "Museum X"])
        #expect(l.first { $0.name == "Museum X" }?.kategorie == "kultur")
        #expect(l.first { $0.name == "Museum X" }?.unterzeile == "museum · Weg 3")
        #expect(l.first { $0.name == "Café Weg" }?.inReise == true)
        #expect(WegVorschlaege.overpassAbfrage([Lage(breite: 1, laenge: 2), Lage(breite: 1, laenge: 3)]).contains("around:250,1.00000,2.00000,1.00000,3.00000,1.00000,3.00000"))
    }

    @Test func besteEtappeFuerPunkt() throws {
        let r = try Reise(id: "t", jsonText: """
        {"name":"T","start":"2026-12-10","end":"2026-12-11",
         "places":{"a":{"n":"A","la":52.5,"lo":13.4},"b":{"n":"B","la":52.51,"lo":13.4},"c":{"n":"C","la":52.51,"lo":13.42}},
         "order":{"2026-12-10":["a","b","c"]}}
        """)
        #expect(r.besteEtappe(fuer: Lage(breite: 52.505, laenge: 13.401), tag: "2026-12-10")?.nach.id == "b")
        #expect(r.besteEtappe(fuer: Lage(breite: 52.511, laenge: 13.41), tag: "2026-12-10")?.nach.id == "c")
        #expect(r.besteEtappe(fuer: Lage(breite: 52.5, laenge: 13.4), tag: "2026-12-11") == nil)
    }
}

