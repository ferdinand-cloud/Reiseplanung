import Testing
@testable import YovamoKern

@Suite("Rollen und Einladungen")
struct ReiseRollenTests {
    let r = ReiseRollen(besitzer: "o", mitglieder: ["o", "a", "m", "v"], beobachter: ["v"], admins: ["a"],
                        einladungen: ["x@y.de", "b@y.de"], beobachterEinladungen: ["b@y.de"], emails: ["m": "M@Y.de"])

    @Test func rollenUndRechte() {
        #expect(r.rolle("o") == .besitzer && r.rolle("a") == .admin && r.rolle("m") == .mitreisend && r.rolle("v") == .beobachter)
        #expect(r.darfVerwalten("o") && r.darfVerwalten("a") && !r.darfVerwalten("m") && !r.darfVerwalten("v"))
        #expect(r.darfBeobachterEinladen("m") && !r.darfBeobachterEinladen("v"))
        #expect(r.darfAendern("o", an: "a") && r.darfAendern("a", an: "m") && !r.darfAendern("a", an: "o"))
        #expect(!r.darfAendern("m", an: "v") && !r.darfAendern("o", an: "o"))
        #expect(!r.darfAdminSetzen("o", an: "v") && r.darfAdminSetzen("o", an: "m"))
        #expect(!r.darfVerlassen("o") && r.darfVerlassen("v"))
    }

    @Test func einladungPruefen() {
        #expect(r.einladungPruefen("neu@mail.de", meineMail: "o@mail.de") == nil)
        #expect(r.einladungPruefen("kein-at", meineMail: nil) != nil)
        #expect(r.einladungPruefen("a b@c.de", meineMail: nil) != nil)
        #expect(r.einladungPruefen(" O@mail.de ", meineMail: "o@mail.de") == "Das bist du selbst.")
        #expect(r.einladungPruefen("X@y.de", meineMail: nil) == "Schon eingeladen.")
        #expect(r.einladungPruefen("m@y.de", meineMail: nil) == "Diese Person ist schon in der Reise.")
    }
}

@Suite("Was Beobachter sehen")
struct BeobachterSichtTests {
    @Test func obsVSetzen() throws {
        let r = try JSONWert(jsonText: #"{"obsV":{"akt":false}}"#)
        let n = ReiseAenderung.beobachterSicht(schluessel: "plan", wert: .text("all")).anwenden(auf: r)
        #expect(n["obsV"]?["plan"]?.text == "all")
        #expect(n["obsV"]?["akt"] == .wahr(false))
        #expect(ReiseAenderung.beobachterSicht(schluessel: "plan", wert: .text("alles")).anwenden(auf: r) == r)
        #expect(ReiseAenderung.beobachterSicht(schluessel: "x", wert: .wahr(true)).anwenden(auf: r) == r)
        let o = ReiseAenderung.beobachterSicht(schluessel: "ort", wert: .wahr(false)).anwenden(auf: n)
        #expect(Reise(id: "t", roh: o).beobachterSieht("ort") == false)
        #expect(Reise(id: "t", roh: o).beobachterPlan == "all")
    }
}

@Suite("Reise abschließen")
struct StatusTests {
    @Test func abschliessenUndWiederOeffnen() throws {
        let laufend = try JSONWert(jsonText: #"{"start":"2026-12-01","end":"2026-12-20"}"#)
        let f = ReiseAenderung.statusUmschalten(heute: "2026-12-13").anwenden(auf: laufend)
        #expect(f["fin"]?.zahl == 1)
        let o = ReiseAenderung.statusUmschalten(heute: "2026-12-13").anwenden(auf: f)
        #expect(o["fin"] == nil && o["reo"] == nil)
        let vorbei = try JSONWert(jsonText: #"{"start":"2026-11-01","end":"2026-11-05"}"#)
        let w = ReiseAenderung.statusUmschalten(heute: "2026-12-13").anwenden(auf: vorbei)
        #expect(w["reo"]?.zahl == 1 && w["fin"] == nil)
        #expect(!ReiseBearbeiten.istAbgeschlossen(w.objekt ?? [:], heute: "2026-12-13"))
    }
}
