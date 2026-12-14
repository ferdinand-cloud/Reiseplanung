import Foundation
import Testing
@testable import YovamoKern

/// Reiseseite einer nachgetragenen Reise wie die Web-App (rnpPlaces, rnpCityOf, rnpAll, rnpDup, rnpAddPlace)
@Suite("Nachgetragene Reise")
struct NachgetragenSeiteTests {
    /// Lissabon (mit Zeit) und Porto; ein Fotospot je Stadt, ein Unterort, ein Hotel, ein Ort weit weg
    static func reise() throws -> Reise {
        try Reise(id: "t", jsonText: #"""
        {"id":"t","name":"Portugal","nach":1,"fin":true,"pz":{"y":2015},
         "orte":[{"id":"a","n":"Lissabon","la":38.72,"lo":-9.14,"pz":{"m":[7]}},
                 {"id":"b","n":"Porto","la":41.15,"lo":-8.61}],
         "lists":[{"id":"l_main","name":"Wunschliste"}],
         "places":{"p1":{"id":"p1","n":"Belém","c":"sight","la":38.6916,"lo":-9.2160},
                   "p2":{"id":"p2","n":"Ribeira","c":"sight","la":41.1407,"lo":-8.6110},
                   "p3":{"id":"p3","n":"Sintra","c":"sight","rnc":"*"},
                   "f":{"id":"f","n":"Fotos aus Lissabon","k":"photo","rnc":"a"},
                   "u":{"id":"u","n":"Turm","of":"p1"},
                   "h":{"id":"h","n":"Hotel","k":"hotel","c":"hotel","la":38.71,"lo":-9.14}},
         "done":{"p1":true,"p2":true,"p3":true,"f":true},
         "photos":{"f":["x1","x2"],"p2":["x3"]},
         "rateU":{"u1":{"p1":1}}}
        """#)
    }

    @Test func orteUndStaedte() throws {
        let r = try Self.reise()
        #expect(NachgetragenSeite.orte(r).map(\.id) == ["p1", "p2", "p3"])
        #expect(NachgetragenSeite.stadt(r, r.orte["p1"]!) == "a")
        #expect(NachgetragenSeite.stadt(r, r.orte["p2"]!) == "b")
        #expect(NachgetragenSeite.stadt(r, r.orte["p3"]!) == "")
        let g = NachgetragenSeite.gruppen(r)
        #expect(g.map(\.id) == ["a", "b", ""])
        #expect(g[0].fotos == 2 && g[0].zeit == "Juli 2015")
        #expect(g[1].fotos == 1 && g[1].orte.map(\.id) == ["p2"])
        #expect(g[2].name == "Weitere Orte")
    }

    @Test func standDerCheckliste() throws {
        let r = try Self.reise()
        let s = NachgetragenSeite.stand(r, ich: "u1", besitzer: "u1")
        #expect(s.map(\.art) == [.staedte, .orte, .fotos])
        #expect(s.allSatisfy { $0.ok })
        let a = NachgetragenSeite.alle(r, ich: "u1", besitzer: "u1")
        #expect(a[.bewertungen]?.anzahl == 1 && a[.bewertungen]?.von == 3 && a[.bewertungen]?.ok == false)
        #expect(a[.zeit]?.ok == false)   // Porto ohne genaue Zeit
        #expect(NachgetragenSeite.bewertenFolge(r, ich: "u1", besitzer: "u1") == ["p2", "p3"])
        #expect(NachgetragenSeite.bewertenFolge(r, ich: "u1", besitzer: "u1", ort: "p1") == ["p1"])
        let leer = try Reise(id: "n", jsonText: #"{"id":"n","name":"X","nach":1}"#)
        let leerStand = NachgetragenSeite.stand(leer, ich: "u1", besitzer: "u1")
        #expect(leerStand.allSatisfy { !$0.ok })
    }

    @Test func nachtragenUndDoppelte() throws {
        let r = try Self.reise()
        #expect(NachgetragenSeite.doppelt(r, name: "belem", lage: Lage(breite: 38.692, laenge: -9.216)))
        #expect(!NachgetragenSeite.doppelt(r, name: "Belém", lage: Lage(breite: 38.80, laenge: -9.216)))
        #expect(NachgetragenSeite.doppelt(r, name: "Sintra", lage: Lage(breite: 38.80, laenge: -9.38)))   // ohne Lage gilt der Name
        let e = NachgetragenSeite.eintrag(name: "Livraria Lello", kategorie: "", adresse: "Porto", lage: Lage(breite: 41.1469, laenge: -8.6149))
        let roh = ReiseAenderung.gemerkt(.nachtragen([GemerktNeu(id: "n1", eintrag: e)])).anwenden(auf: r.roh)
        #expect(roh["places"]?["n1"]?["c"]?.text == "sight")
        #expect(roh["places"]?["n1"]?["list"]?.text == "l_main")
        #expect(roh["done"]?["n1"]?.istWahr == true)
        let neu = Reise(id: "t", roh: roh)
        #expect(NachgetragenSeite.stadt(neu, neu.orte["n1"]!) == "b")
    }

    @Test func notizAusDatei() throws {
        let r = try Self.reise()
        let e = NachgetragenSeite.eintrag(name: "Lello", kategorie: "", adresse: "", lage: Lage(breite: 41.1469, laenge: -8.6149), notiz: " Früh kommen ")
        let roh = ReiseAenderung.gemerkt(.nachtragen([GemerktNeu(id: "n2", eintrag: e)])).anwenden(auf: r.roh)
        #expect(roh["notes"]?["n2"]?.text == "Früh kommen")
        #expect(roh["places"]?["n2"]?["note"]?.text == "")
    }

    @Test func linksUndNamen() {
        let z = NachgetragenSeite.zeilen("""
        Café A Brasileira
        https://www.google.com/maps/place/Livraria+Lello/@41.1469,-8.6149,17z
        https://maps.apple.com/?q=Torre%20de%20Bel%C3%A9m&ll=38.6916,-9.2160

        """)
        #expect(z.count == 3)
        #expect(z[0] == .init(name: "Café A Brasileira", lage: nil, link: nil))
        #expect(z[1].name == "Livraria Lello" && z[1].lage == Lage(breite: 41.1469, laenge: -8.6149))
        #expect(z[2].name == "Torre de Belém" && z[2].lage == Lage(breite: 38.6916, laenge: -9.2160))
    }
}
