import Foundation
import Testing
@testable import YovamoKern

@Suite("Flüge eintragen")
struct FluegeTests {
    static let liste = try! JSONWert(jsonText: #"""
    [["MUC","Munich Airport","Munich","DE",48.3538,11.7861,3],["LIS","Humberto Delgado Airport","Lisbon","PT",38.7813,-9.1359,3],
     ["MUH","Mersa Matruh Airport","Mersa Matruh","EG",31.3254,27.2217,2]]
    """#).liste!

    @Test func flughafenSuchen() {
        #expect(Flughaefen.finden("lis", in: Self.liste).first?["c"]?.text == "LIS")
        #expect(Flughaefen.finden("MUC", in: Self.liste).first?["c"]?.text == "MUC")
        #expect(Flughaefen.finden("mu", in: Self.liste).map { $0["c"]?.text } == ["MUC"])   // wie apFind: kein Code-Präfix, MUH passt nicht
        #expect(Flughaefen.finden("m", in: Self.liste).isEmpty)
        #expect(Flughaefen.finden("lisbon", in: Self.liste).first?["la"]?.zahl == 38.7813)
    }

    @Test func entwurfPruefenUndSpeichern() throws {
        let muc = Flughaefen.objekt(Self.liste[0])!, lis = Flughaefen.objekt(Self.liste[1])!
        var e = FlugEntwurf(id: "f1", von: muc, nach: nil, abTag: "2027-05-01")
        if case .failure(let f) = e.eintrag() { #expect(f.text == "Bitte Abflug- und Zielflughafen wählen.") } else { Issue.record("Fehler erwartet") }
        e.nach = muc
        if case .failure(let f) = e.eintrag() { #expect(f.text == "Abflug- und Zielflughafen sind gleich.") } else { Issue.record("Fehler erwartet") }
        e.nach = lis
        e.abZeit = "22:10"; e.anZeit = "00:45"; e.nummer = " lh  1792 "; e.sitz = "12a"
        let r = try e.eintrag().get()
        #expect(r.flug["ad"]?.text == "2027-05-02")   // Ankunft nach Mitternacht = Folgetag
        #expect(r.flug["no"]?.text == "LH 1792")
        #expect(r.buchung?["seat"]?.text == "12A")
        #expect(r.buchung?["bc"] == nil)

        let reise = try JSONWert(jsonText: #"{"flights":[{"id":"f0","a":{"c":"LIS"},"b":{"c":"MUC"},"dd":"2027-05-09","ad":"2027-05-09"}]}"#)
        let n = ReiseAenderung.flugSpeichern(flug: r.flug, buchung: r.buchung).anwenden(auf: reise)
        #expect(n["flights"]?.liste?.map { $0["id"]?.text } == ["f1", "f0"])
        #expect(n["flB"]?["f1"]?["seat"]?.text == "12A")
        #expect(Reise(id: "t", roh: n).flugBuchung("f1")?["seat"]?.text == "12A")
        // ändern ersetzt, Buchung weg
        var e2 = FlugEntwurf(flug: Flug(roh: r.flug), buchung: r.buchung)
        #expect(e2.sitz == "12A")
        e2.sitz = ""
        let r2 = try e2.eintrag().get()
        let m = ReiseAenderung.flugSpeichern(flug: r2.flug, buchung: r2.buchung).anwenden(auf: n)
        #expect(m["flights"]?.liste?.count == 2)
        #expect(m["flB"] == nil)
        let d = ReiseAenderung.flugLoeschen(id: "f1").anwenden(auf: n)
        #expect(d["flights"]?.liste?.map { $0["id"]?.text } == ["f0"])
        #expect(d["flB"] == nil)
    }
}
