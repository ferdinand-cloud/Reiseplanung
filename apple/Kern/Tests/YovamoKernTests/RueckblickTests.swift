import Foundation
import Testing
@testable import YovamoKern

@Suite("Tagesrückblick")
struct RueckblickTests {
    @Test func geplanteTageMitUnterkunft() throws {
        let r = try ReisePlanTests.reise()
        let rb = try #require(TagesRueckblick(reise: r, tag: "2027-05-02"))
        #expect(rb.geplant)
        #expect(rb.stationen.map(\.ort.id) == ["p1", "p3"])   // Platzhalter zählt nicht
        #expect(rb.stationen.map(\.nummer) == [1, 2])
        #expect(rb.route.count == 4)                           // Unterkunft, 2 Stationen, Unterkunft
        #expect(rb.ersteStation == 1)
        #expect(rb.route.first == Lage(breite: 38.71, laenge: -9.13))
        #expect(rb.meter > 10_000 && rb.meter < 30_000)
        #expect(rb.kicker(heute: "2027-05-02") == "Heute bisher")
        #expect(rb.kicker(heute: "2027-05-09") == "Rückblick")
        #expect(TagesRueckblick(reise: r, tag: "2030-01-01") == nil)
    }

    @Test func nurBesuchteWennAbgehakt() throws {
        var o = try ReisePlanTests.reise().roh.objekt ?? [:]
        o["done"] = .objekt(["p3": .wahr(true)])
        o["photos"] = .objekt(["p3": .liste([.text("f1"), .text("f2")])])
        o["journal"] = .objekt(["2027-05-02": .objekt(["text": .text("Schön"), "hl": .text("Mosteiro")])])
        let rb = try #require(TagesRueckblick(reise: Reise(id: "t2", roh: .objekt(o)), tag: "2027-05-02"))
        #expect(!rb.geplant)
        #expect(rb.stationen.map(\.ort.id) == ["p3"])
        #expect(rb.stationen.first?.highlight == true)
        #expect(rb.titelFoto == "f1")
        #expect(rb.fotos.map(\.foto) == ["f1", "f2"])
        #expect(rb.tagebuch == "Schön")
    }

    @Test func routeZeichnetGleichmaessig() {
        let l = [Lage(breite: 0, laenge: 0), Lage(breite: 0, laenge: 1), Lage(breite: 0, laenge: 3)]
        let halb = TagesRueckblick.teilRoute(l, anteil: 0.5)
        #expect(halb.abschnitt == 1)
        #expect(abs((halb.punkte.last?.laenge ?? 0) - 1.5) < 0.01)
        #expect(TagesRueckblick.teilRoute(l, anteil: 0).punkte.count == 2)
        #expect(abs((TagesRueckblick.teilRoute(l, anteil: 1).punkte.last?.laenge ?? 0) - 3) < 1e-9)   // Gleitkomma
        #expect(TagesRueckblick.kurve(0.5) == 0.5)
        #expect(TagesRueckblick.dauer(punkte: 100) == 4.2)
        #expect(TagesRueckblick.zukunft("2027-05-03", heute: "2027-05-02"))
        #expect(!TagesRueckblick.zukunft("2027-05-02", heute: "2027-05-02"))
    }
}
