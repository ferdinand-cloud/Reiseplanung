import Foundation
import Testing
@testable import YovamoKern

struct NavigationTests {
    @Test func texte() {
        #expect(Navigation.text(typ: "depart") == "Losgehen")
        #expect(Navigation.text(typ: "depart", name: "Hauptstraße") == "Los auf Hauptstraße")
        #expect(Navigation.text(typ: "turn", modifier: "left", name: "Ringstraße") == "Links abbiegen auf Ringstraße")
        #expect(Navigation.text(typ: "turn", modifier: "slight right") == "Leicht rechts abbiegen")
        #expect(Navigation.text(typ: "roundabout", ausfahrt: 2) == "Im Kreisverkehr die 2. Ausfahrt")
        #expect(Navigation.text(typ: "new name", name: "Allee") == "Weiter auf Allee")
        #expect(Navigation.text(typ: "end of road", modifier: "right") == "Am Ende der Straße rechts abbiegen")
        #expect(Navigation.text(typ: "arrive") == "Ziel erreicht")
    }

    @Test func linie6() {
        let p = Navigation.polyline6("_p~iF~ps|U_ulLnnqC_mqNvxq`@")
        #expect(p.count == 3)
        #expect(abs(p[0].breite - 3.85) < 1e-9 && abs(p[0].laenge + 12.02) < 1e-9)
        #expect(abs(p[2].breite - 4.3252) < 1e-9 && abs(p[2].laenge + 12.6453) < 1e-9)
    }

    @Test func valhallaAnfrage() throws {
        var o = Navigation.Optionen(); o.setzen("ws", true)
        let u = try #require(Navigation.valhallaAdresse(art: .zuFuss, punkte: [Lage(breite: 52.5, laenge: 13.4), Lage(breite: 52.51, laenge: 13.41)], optionen: o))
        let q = try #require(URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first?.value)
        #expect(q.contains("\"costing\":\"pedestrian\""))
        #expect(q.contains("\"step_penalty\":600"))
        #expect(q.contains("\"alternates\":2"))
        #expect(q.contains("\"language\":\"de-DE\""))
    }

    @Test func valhallaAntwort() throws {
        let j = """
        {"trip":{"legs":[{"shape":"_p~iF~ps|U_ulLnnqC_mqNvxq`@","maneuvers":[
          {"type":1,"begin_shape_index":0,"street_names":["Hauptstraße"],"verbal_pre_transition_instruction":"Gehen Sie los."},
          {"type":15,"begin_shape_index":1,"street_names":["Ring"],"verbal_transition_alert_instruction":"Gleich links."},
          {"type":4,"begin_shape_index":2}]}],"summary":{"length":1.2,"time":900}},
         "alternates":[{"trip":{"legs":[{"shape":"_p~iF~ps|U_ulLnnqC","maneuvers":[{"type":1,"begin_shape_index":0},{"type":4,"begin_shape_index":1}]}],"summary":{"length":1.5,"time":1100}}}]}
        """
        let w = Navigation.valhallaLesen(Data(j.utf8))
        #expect(w.count == 2)
        #expect(w[0].meter == 1200 && w[0].sekunden == 900)
        #expect(w[0].schritte.map(\.text) == ["Los auf Hauptstraße", "Links abbiegen auf Ring", "Ziel erreicht"])
        #expect(w[0].schritte[1].winkel == -90 && w[0].schritte[1].abbiegen)
        #expect(w[0].schritte[1].ansageVorab == "Gleich links.")
        #expect(w[0].schritte[2].winkel == nil)
    }

    @Test func osrmAntwort() {
        let j = """
        {"routes":[{"distance":800,"duration":600,"geometry":{"coordinates":[[13.4,52.5],[13.41,52.51]]},
          "legs":[{"steps":[{"name":"Weg","maneuver":{"type":"depart","location":[13.4,52.5]}},
                            {"name":"","maneuver":{"type":"arrive","location":[13.41,52.51]}}]}]}]}
        """
        let w = Navigation.osrmLesen(Data(j.utf8))
        #expect(w?.punkte.count == 2)
        #expect(w?.schritte.map(\.text) == ["Los auf Weg", "Ziel erreicht"])
    }

    @Test func anzeige() {
        #expect(Navigation.dauer(720) == "12 Min.")
        #expect(Navigation.dauer(3900) == "1 Std. 5 Min.")
        #expect(Navigation.strecke(846) == "850 m")
        #expect(Navigation.strecke(2440) == "2,4 km")
    }

    @Test func fortschrittAufDemWeg() {
        // gerader Weg nach Norden, ~111 m je Punkt, Abbiegen am 3. Punkt
        let p = (0..<6).map { Lage(breite: 52.0 + Double($0) * 0.001, laenge: 13.0) }
        let w = Navigation.Weg(punkte: p, schritte: [
            .init(lage: p[0], text: "Losgehen", winkel: 0, start: true, ankunft: false, abbiegen: false),
            .init(lage: p[3], text: "Links abbiegen", winkel: -90, start: false, ankunft: false, abbiegen: true),
            .init(lage: p[5], text: "Ziel erreicht", winkel: nil, start: false, ankunft: true, abbiegen: false)], meter: 556, sekunden: 400)
        let f = Navigation.fortschritt(w, lage: Lage(breite: 52.0011, laenge: 13.0001))
        #expect(f.index == 1)
        #expect(f.schritt == 1)
        #expect(abs(f.meterBisSchritt - 211) < 15)
        #expect(abs(f.restMeter - 433) < 20)
        #expect(f.abseits < 15)
        let g = Navigation.fortschritt(w, lage: Lage(breite: 52.00401, laenge: 13.0), ab: f.index)
        #expect(g.schritt == 2)
        let h = Navigation.fortschritt(w, lage: Lage(breite: 52.005, laenge: 13.0), ab: g.index)
        #expect(h.angekommen)
        let weit = Navigation.fortschritt(w, lage: Lage(breite: 52.002, laenge: 13.01), ab: 0)
        #expect(weit.abseits > 600)
    }

    @Test func ansagen() {
        let s = Navigation.Schritt(lage: Lage(breite: 0, laenge: 0), text: "Links abbiegen auf Ring", winkel: -90, start: false, ankunft: false, abbiegen: true)
        #expect(Navigation.ansage(s, meterBis: 200, art: .zuFuss, gesagt: 0) == nil)
        #expect(Navigation.ansage(s, meterBis: 76, art: .zuFuss, gesagt: 0)?.text == "In 80 Metern links abbiegen auf Ring")
        #expect(Navigation.ansage(s, meterBis: 60, art: .zuFuss, gesagt: 1) == nil)
        #expect(Navigation.ansage(s, meterBis: 10, art: .zuFuss, gesagt: 1)?.text == "Jetzt links abbiegen auf Ring")
        #expect(Navigation.ansage(s, meterBis: 280, art: .auto, gesagt: 0)?.stufe == 1)
        #expect(Navigation.entfernungGesprochen(1240) == "In 1,2 Kilometern")
        #expect(Navigation.entfernungGesprochen(2000) == "In 2 Kilometern")
        #expect(Navigation.entfernungGesprochen(320) == "In 300 Metern")
    }

    @Test func gemerktesAmWeg() {
        let p = (0..<6).map { Lage(breite: 52.0 + Double($0) * 0.001, laenge: 13.0) }
        let w = Navigation.Weg(punkte: p, schritte: [], meter: 556, sekunden: 400)
        let orte = [Navigation.AmWeg(id: "a", name: "Café", lage: Lage(breite: 52.002, laenge: 13.002), abstand: 0),
                    Navigation.AmWeg(id: "b", name: "Weit", lage: Lage(breite: 52.002, laenge: 13.02), abstand: 0),
                    Navigation.AmWeg(id: "z", name: "Ziel", lage: p[5], abstand: 0)]
        let n = Navigation.amWeg(w, orte: orte, art: .zuFuss, ziel: p[5])
        #expect(n.map(\.id) == ["a"])
        #expect(Navigation.amWeg(w, orte: orte, art: .auto, ziel: p[5]).count == 1)
    }

    @Test func oepnvAlsWeg() {
        func h(_ n: String, _ la: Double) -> OEPNV.Halt { OEPNV.Halt(name: n, breite: la, laenge: 13, zeit: nil, gleis: n == "Hbf" ? "3" : nil) }
        func ab(_ art: String, _ a: OEPNV.Halt, _ b: OEPNV.Halt) -> OEPNV.Abschnitt {
            OEPNV.Abschnitt(art: art, linie: art == "WALK" ? "" : "S1", farbe: nil, textFarbe: nil, richtung: art == "WALK" ? "" : "Wannsee",
                            betreiber: "", von: a, nach: b, dauer: 300, strecke: 0, zwischenhalte: [], verlauf: [])
        }
        let v = OEPNV.Verbindung(id: "v", dauer: 1500, start: nil, ende: nil, umstiege: 0, abschnitte: [
            ab("WALK", h("Start", 52.0), h("Hbf", 52.001)), ab("SUBURBAN", h("Hbf", 52.001), h("Zoo", 52.02)), ab("WALK", h("Zoo", 52.02), h("Ziel", 52.021))])
        let w = Navigation.ausVerbindung(v)
        #expect(w.schritte.map(\.text) == ["Zu Fuß zu Hbf", "Einsteigen: S-Bahn S1 Richtung Wannsee an Hbf · Gleis 3", "Aussteigen an Zoo", "Zu Fuß zum Ziel", "Ziel erreicht"])
        #expect(w.sekunden == 1500)
        #expect(w.punkte.count == 6)
        #expect(w.meter > 2000)
    }

    @Test func glaettung() {
        let p = [Lage(breite: 52.0, laenge: 13.0), Lage(breite: 52.001, laenge: 13.0), Lage(breite: 52.002, laenge: 13.0)]
        let w = Navigation.Weg(punkte: p, schritte: [], meter: 222, sekunden: 160)
        let g = Navigation.aufWeg(w, lage: Lage(breite: 52.0005, laenge: 13.0001), index: 0)
        #expect(abs(g.laenge - 13.0) < 1e-9 && abs(g.breite - 52.0005) < 1e-6)
        let weit = Lage(breite: 52.0005, laenge: 13.001)
        #expect(Navigation.aufWeg(w, lage: weit, index: 0) == weit)
    }

    /// Geteilte Ankunft entlang einer Bahnverbindung stand beim Empfänger als „zu Fuß“ (31.12.2026)
    @Test func geteilteAnkunftNenntBahn() {
        #expect(Navigation.geteilteArt(.zuFuss, verbindung: true) == "oepnv")
        #expect(Navigation.geteilteArt(.rad, verbindung: false) == "bike")
    }
}
