import Foundation
import Testing
@testable import YovamoKern

/// Story teilen: nie doppelt, nie verloren (Ferdinand 25.12.2026)
@Suite struct StoryPostausgangTests {
    private func auftrag(_ id: String = "s1", ich: String = "u", um: Double = 1000) -> StoryAuftrag { StoryAuftrag(id: id, ich: ich, um: um) }

    @Test func doppeltippLegtNurEineAn() {
        var p = StoryPostausgang()
        let erster = p.aufnehmen(auftrag()), zweiter = p.aufnehmen(auftrag())
        #expect(erster && !zweiter)
        #expect(p.auftraege.count == 1)
    }

    @Test func laufenderVersuchStartetNichtNochmal() {
        var p = StoryPostausgang()
        _ = p.aufnehmen(auftrag())
        let nochmal = p.beginnen("s1", jetzt: 2000)
        #expect(nochmal == nil)
        p.setzen("s1", .fehler)
        let a = p.beginnen("s1", jetzt: 2000)
        #expect(a?.id == "s1" && a?.um == 2000 && a?.ablauf == 2000 + 48 * 3_600_000)
        let dritter = p.beginnen("s1", jetzt: 3000)
        #expect(dritter == nil)
    }

    @Test func nachNeustartGehtEsWeiter() throws {
        var p = StoryPostausgang()
        var a = auftrag()
        a.text = "Abendlicht"; a.markiert = ["anna"]
        a.ort = .init(name: "Brücke", kategorie: "sight", breite: 1, laenge: 2, adresse: "")
        _ = p.aufnehmen(a)
        // im Hintergrund von iOS beendet
        let neu = StoryPostausgang(try JSONDecoder().decode([StoryAuftrag].self, from: JSONEncoder().encode(p.ablage(imHintergrund: true))))
        #expect(neu["s1"]?.zustand == .wartet)
        #expect(neu["s1"]?.text == "Abendlicht" && neu["s1"]?.ort == a.ort && neu["s1"]?.markiert == ["anna"])
        #expect(neu.vonSelbst(ich: "u", jetzt: 5000) == ["s1"])
    }

    /// Absturz mitten im Versuch: nie wieder von selbst, sonst könnte die App bei jedem Start abstürzen (25.12.2026)
    @Test func nachAbsturzNurVonHand() throws {
        var p = StoryPostausgang()
        _ = p.aufnehmen(auftrag())
        #expect(p.ablage(imHintergrund: false).map(\.zustand) == [.laeuft])
        var neu = StoryPostausgang(try JSONDecoder().decode([StoryAuftrag].self, from: JSONEncoder().encode(p.ablage(imHintergrund: false))))
        #expect(neu["s1"]?.zustand == .unterbrochen)
        #expect(neu["s1"]?.zustand.nichtGeteilt == true)
        #expect(neu.vonSelbst(ich: "u", jetzt: 5000).isEmpty)
        #expect(neu.anzeige(ich: "u")?.id == "s1")
        // bleibt auch beim übernächsten Start so
        #expect(StoryPostausgang(neu.auftraege).vonSelbst(ich: "u", jetzt: 5000).isEmpty)
        let vonHand = neu.beginnen("s1", jetzt: 6000)
        #expect(vonHand?.id == "s1" && vonHand?.zustand == .laeuft)
    }

    @Test func vonSelbstNurEigenesFrischesUndErlaubtes() {
        var p = StoryPostausgang()
        for a in [auftrag("fremd", ich: "x"), auftrag("abgelehnt"), auftrag("fehler"), auftrag("alt", um: -30 * 3_600_000)] { _ = p.aufnehmen(a) }
        p.setzen("fremd", .fehler); p.setzen("abgelehnt", .abgelehnt); p.setzen("fehler", .fehler); p.setzen("alt", .fehler)
        #expect(p.vonSelbst(ich: "u", jetzt: 2000) == ["fehler"])
    }

    @Test func fehlerStehtVorLaufendem() {
        var p = StoryPostausgang()
        for id in ["a", "b", "c"] { _ = p.aufnehmen(auftrag(id)) }
        p.setzen("a", .fertig); p.setzen("b", .fehler)
        #expect(p.anzeige(ich: "u")?.id == "b")
        p.entfernen("b")
        #expect(p.anzeige(ich: "u")?.id == "c")
        #expect(p.anzeige(ich: "x") == nil)
    }

    @Test func kennungPasstZuDenRegeln() {
        let l = (0..<200).map { _ in StoryPostausgang.kennung() }
        #expect(Set(l).count == 200)
        #expect(l.allSatisfy { $0.count == 20 && $0.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber) } })
    }
}
