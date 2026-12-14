import Testing
@testable import YovamoKern

@Suite("Gruppe am Tag bearbeiten (dgSave/dgDel)")
struct TagesGruppeTests {
    let roh = try! JSONWert(jsonText: #"{"order":{"2027-05-02":["a","x","b","c"]},"places":{"a":{"n":"Brücke Nord"},"x":{"n":"Café"},"b":{"n":"Brücke Süd","g":"g0"},"c":{"n":"Turm"}},"groups":{"g0":{"n":"Alt"}}}"#)

    @Test func neueGruppeRueckenZusammen() {
        #expect(ReiseBearbeiten.fehler(.tagesGruppe(tag: "2027-05-02", gruppe: nil, name: "Brooklyn", neueGruppe: "g1", orte: ["a"]), in: roh) != nil)
        let w = ReiseAenderung.tagesGruppe(tag: "2027-05-02", gruppe: nil, name: " Brooklyn ", neueGruppe: "g1", orte: ["b", "a"]).anwenden(auf: roh)
        #expect(w["groups"]?["g1"]?["n"]?.text == "Brooklyn")
        #expect(w["order"]?["2027-05-02"]?.liste?.compactMap(\.text) == ["a", "b", "x", "c"])
        #expect(w["places"]?["a"]?["g"]?.text == "g1")
        #expect(w["places"]?["b"]?["g"]?.liste?.compactMap(\.text) == ["g0", "g1"])
        #expect(w["dg"]?["2027-05-02"]?["g1"] != nil)
        let r = Reise(id: "t", roh: w)
        #expect(r.tagesGruppen("2027-05-02") == ["g1"])
        #expect(r.tagesGruppeMitglieder("2027-05-02", "g1") == ["a", "b"])
    }

    @Test func gleichnamigeGruppeUndAbwaehlen() {
        // Name „alt“ = vorhandene Gruppe g0; Bearbeiten mit c statt b nimmt b heraus
        let w = ReiseAenderung.tagesGruppe(tag: "2027-05-02", gruppe: nil, name: "alt", neueGruppe: "g9", orte: ["a", "b"]).anwenden(auf: roh)
        #expect(w["groups"]?["g9"] == nil)
        let w2 = ReiseAenderung.tagesGruppe(tag: "2027-05-02", gruppe: "g0", name: "Alt neu", neueGruppe: "g9", orte: ["a", "c"]).anwenden(auf: w)
        #expect(w2["groups"]?["g0"]?["n"]?.text == "Alt neu")
        #expect(w2["places"]?["b"]?["g"] == nil)
        #expect(Reise(id: "t", roh: w2).tagesGruppeMitglieder("2027-05-02", "g0") == ["a", "c"])
        let w3 = ReiseAenderung.tagesGruppeAufloesen(tag: "2027-05-02", gruppe: "g0").anwenden(auf: w2)
        #expect(w3["dg"]?["2027-05-02"] == nil)
        #expect(w3["places"]?["a"]?["g"]?.text == "g0")
    }
}
