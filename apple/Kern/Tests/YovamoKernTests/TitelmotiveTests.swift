import Foundation
import Testing
@testable import YovamoKern

/// Gleiche Fälle wie der Klicktest „… Titelbild in den Reise-Einstellungen …“ der Web-App (Entwurf A, 20.12.2026)
@Suite("Titelbild: Motive, Mediathek, Wahl")
struct TitelmotiveTests {
    @Test func motiveWieWeb() {
        #expect(Titelmotive.alle.count == 12)
        #expect(Titelmotive.staedte.map(\.id) == ["paris", "newyork", "rom", "london", "barcelona", "lissabon"])
        #expect(Titelmotive.allgemein.map(\.id) == ["strand", "stadt", "berge", "roadtrip", "insel", "winter"])
        #expect(Titelmotive.farben.first == "#8DA4D0")
        #expect(Titelmotive.farben.count == 8)
    }

    @Test func passendeStadt() {
        #expect(Titelmotive.passend(name: "Frühling", ziele: ["Paris"]) == "paris")
        #expect(Titelmotive.passend(name: "NYC-Trip", ziele: []) == "newyork")
        #expect(Titelmotive.passend(name: "Städtereise", ziele: ["Lisboa", "Porto"]) == "lissabon")
        #expect(Titelmotive.passend(name: "Romantik pur", ziele: []) == nil)   // „rom“ nur als ganzes Wort
        #expect(Titelmotive.passend(name: "Ostsee", ziele: ["Rostock"]) == nil)
        #expect(Titelmotive.passend(name: "", ziele: ["New York"]) == "newyork")
    }

    /// Reise ohne Foto bekommt ein Motiv (`tmoAuto`, Ferdinand 21.12.2026) – gleiche Fälle wie der Klicktest „Titelbild automatisch …“
    @Test func automatischesMotiv() throws {
        #expect(Titelmotive.automatisch(name: "New York", ziele: []) == "newyork")
        #expect(Titelmotive.automatisch(name: "Sommer", ziele: ["Mallorca"]) == "insel")
        #expect(Titelmotive.automatisch(name: "Ostsee mit Oma", ziele: []) == "strand")
        #expect(Titelmotive.automatisch(name: "Wandern in Südtirol", ziele: []) == "berge")
        #expect(Titelmotive.automatisch(name: "Skiurlaub Tirol", ziele: []) == "winter")
        #expect(Titelmotive.automatisch(name: "Roadtrip", ziele: ["Porto", "Faro"]) == "roadtrip")
        #expect(Titelmotive.automatisch(name: "Tokio", ziele: ["Tokio"]) == "stadt")
        #expect(Titelmotive.automatisch(name: "", ziele: []) == "stadt")
        func r(_ j: String) throws -> Reise { try Reise(id: "t", jsonText: j) }
        #expect(try r(#"{"name":"Rom"}"#).titelbildAnzeige == "mo:rom")
        #expect(try r(#"{"name":"Rom","ziel":1}"#).titelbildAnzeige == nil)
        #expect(try r(#"{"name":"Rom","cover":{"txt":1}}"#).titelbildAnzeige == nil)
        #expect(try r(#"{"name":"Rom","photos":{"a":["p1"]}}"#).titelbildAnzeige == "p1")
        #expect(ReiseKopf(id: "t", felder: ["json": #"{"name":"X","orte":[{"n":"Lissabon"}]}"#]).titelbild == "mo:lissabon")
        #expect(ReiseKopf(id: "t", felder: ["json": #"{"name":"Rom","ziel":1}"#]).titelbild == nil)
    }

    @Test func anzeigeWieCoverSrc() throws {
        let fotos = ["p1", "p2"]
        func c(_ j: String) throws -> JSONWert { try JSONWert(jsonText: j) }
        #expect(Titelmotive.anzeige(cover: nil, fotos: fotos, reise: "t") == "p2")
        #expect(Titelmotive.anzeige(cover: try c(#"{"mo":"strand"}"#), fotos: fotos, reise: "t") == "mo:strand")
        #expect(Titelmotive.anzeige(cover: try c(#"{"mo":"atlantis"}"#), fotos: fotos, reise: "t") == "p2")
        #expect(Titelmotive.anzeige(cover: try c(#"{"st":"st:trips/t/titel/abc123"}"#), fotos: [], reise: "t") == "st:trips/t/titel/abc123")
        #expect(Titelmotive.anzeige(cover: try c(#"{"st":"st:trips/x/titel/abc123"}"#), fotos: fotos, reise: "t") == "p2")   // fremde Reise
        #expect(Titelmotive.anzeige(cover: try c(#"{"st":"st:trips/t/titel/../fotos/p1"}"#), fotos: fotos, reise: "t") == "p2")
        #expect(Titelmotive.anzeige(cover: try c(#"{"ph":"p1"}"#), fotos: fotos, reise: "t") == "p1")
        #expect(Titelmotive.anzeige(cover: try c(##"{"txt":1,"col":"#D69189"}"##), fotos: fotos, reise: "t") == nil)
        #expect(Titelmotive.art(cover: try c(#"{"mo":"paris"}"#)) == "motif")
        #expect(Titelmotive.art(cover: try c(#"{"st":"st:trips/t/titel/a"}"#)) == "library")
        #expect(Titelmotive.art(cover: nil) == "auto")
    }

    @Test func wahlSchreibtCover() throws {
        let r = try JSONWert(jsonText: #"{"cover":{"ph":"p1"},"photos":{"a":["p1","p2"]}}"#)
        let mo = ReiseAenderung.titelWahl(.motiv("strand")).anwenden(auf: r)
        #expect(mo["cover"] == .objekt(["mo": .text("strand")]))
        #expect(Reise(id: "t", roh: mo).titelbildAnzeige == "mo:strand")
        #expect(Reise(id: "t", roh: mo).titelWahl == .motiv("strand"))
        let st = ReiseAenderung.titelWahl(.speicher("st:trips/t/titel/ab12")).anwenden(auf: r)
        #expect(st["cover"]?["st"]?.text == "st:trips/t/titel/ab12")
        #expect(Reise(id: "t", roh: st).titelbildAnzeige == "st:trips/t/titel/ab12")
        let bu = ReiseAenderung.titelWahl(.buchstaben(farbe: "#AC98D0")).anwenden(auf: r)
        #expect(bu["cover"]?["txt"]?.zahl == 1)
        #expect(bu["cover"]?["col"]?.text == "#AC98D0")
        #expect(Reise(id: "t", roh: bu).titelbildAnzeige == nil)
        #expect(ReiseAenderung.titelWahl(.automatisch).anwenden(auf: r)["cover"] == nil)
        #expect(ReiseAenderung.titelWahl(.foto("p2")).anwenden(auf: r)["cover"]?["ph"]?.text == "p2")
        #expect(ReiseAenderung.titelWahl(.motiv("atlantis")).anwenden(auf: r)["cover"] == nil)
    }

    @Test func kopfKenntNeueArten() {
        let mo = ReiseKopf(id: "t1", felder: ["json": #"{"name":"Paris","photos":{"a":["p1"]},"cover":{"mo":"paris"}}"#])
        #expect(mo.titelbild == "mo:paris")
        let st = ReiseKopf(id: "t1", felder: ["json": #"{"name":"X","cover":{"st":"st:trips/t1/titel/ff00"}}"#])
        #expect(st.titelbild == "st:trips/t1/titel/ff00")
    }
}
