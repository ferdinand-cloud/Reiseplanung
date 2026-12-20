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

    @Test func freundeEinladen() {
        let kreis = Freundeskreis(zuMir: [Folgen(von: "a", an: "ich", vonMail: "a@x.de"), Folgen(von: "b", an: "ich", vonMail: "B@x.de"),
                                          Folgen(von: "c", an: "ich", vonMail: "c@x.de"), Folgen(von: "d", an: "ich")],
                                  vonMir: [Folgen(von: "ich", an: "a"), Folgen(von: "ich", an: "b"), Folgen(von: "ich", an: "c"), Folgen(von: "ich", an: "d")])
        #expect(kreis.mails["b"] == "b@x.de")
        let r = ReiseRollen(besitzer: "ich", mitglieder: ["ich", "a"], einladungen: ["c@x.de"])
        let e = r.einladbareFreunde(kreis)
        #expect(e.map(\.uid) == ["b"])     // a ist dabei, c eingeladen, d ohne E-Mail
        #expect(e.first?.mail == "b@x.de")
    }

    @Test func einladenSucheUndAdresse() {
        let kreis = Freundeskreis(zuMir: [Folgen(von: "a", an: "ich", vonMail: "a@x.de"), Folgen(von: "b", an: "ich", vonMail: "b@x.de"),
                                          Folgen(von: "c", an: "ich", vonMail: "c@x.de")],
                                  vonMir: [Folgen(von: "ich", an: "a"), Folgen(von: "ich", an: "b"), Folgen(von: "ich", an: "c")])
        let r = ReiseRollen(besitzer: "ich", mitglieder: ["ich"], einladungen: ["c@x.de"], emails: ["ich": "ich@x.de"])
        let n: (String) -> String = { ["a": "Zoë", "b": "anna"][$0] ?? $0 }
        #expect(r.einladenTreffer(kreis, suche: "", name: n).map(\.uid) == ["b", "a"])          // nach Name, c ist eingeladen
        #expect(r.einladenTreffer(kreis, suche: "zoe", name: n).map(\.uid) == ["a"])            // ohne Akzent
        #expect(r.einladenTreffer(kreis, suche: "", ohne: ["b@x.de"], name: n).map(\.uid) == ["a"])  // Gewählte stehen oben, nicht doppelt
        #expect(r.einladenAdresse("neu@test.de", kreis: kreis, meineMail: "ich@x.de")?.gesperrt == nil)
        #expect(r.einladenAdresse("B@x.de", kreis: kreis, meineMail: nil) == nil)                // Freund steht in der Liste
        #expect(r.einladenAdresse("c@x.de", kreis: kreis, meineMail: nil)?.gesperrt == "Schon eingeladen.")
        #expect(r.einladenAdresse("ich@x.de", kreis: kreis, meineMail: "ich@x.de")?.gesperrt == "Das bist du selbst.")
        #expect(r.einladenAdresse("anna", kreis: kreis, meineMail: nil) == nil)
    }
}
