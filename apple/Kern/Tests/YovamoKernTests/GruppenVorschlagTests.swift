import Testing
@testable import YovamoKern

@Suite("Gruppen-Vorschläge (grpSugs/gsSave/gsNo)")
struct GruppenVorschlagTests {
    // a, b, c nah beieinander (< 300 m); d–g Museen weit verstreut; h hat schon eine Gruppe
    let roh = try! JSONWert(jsonText: #"""
    {"places":{
      "a":{"n":"Alfama Blick","c":"aussicht","la":38.7110,"lo":-9.1300},
      "b":{"n":"Kirche","c":"sight","la":38.7115,"lo":-9.1305},
      "c":{"n":"Café","c":"cafe","la":38.7112,"lo":-9.1298},
      "d":{"n":"M1","c":"kultur","la":38.70,"lo":-9.20},
      "e":{"n":"M2","c":"kultur","la":38.75,"lo":-9.10},
      "f":{"n":"M3","c":"kultur","la":38.80,"lo":-9.15},
      "g":{"n":"M4","c":"kultur","la":38.65,"lo":-9.05},
      "h":{"n":"Turm","c":"sight","la":38.7111,"lo":-9.1301,"g":"g0"}},
     "groups":{"g0":{"n":"Belém"}}}
    """#)

    @Test func vorschlaege() {
        let v = Reise(id: "t", roh: roh).gruppenVorschlaege
        #expect(v.count == 2)
        #expect(v[0].art == "o" && Set(v[0].orte) == ["a", "b", "c"] && v[0].name == "Bei „Alfama Blick“")
        #expect(v[1].key == "t:kultur" && v[1].name == "Museum & Kunst" && v[1].orte.count == 4)
    }

    @Test func annehmenUndAblehnen() {
        let w = ReiseAenderung.gruppenVorschlag(key: "t:kultur", orte: ["d", "e"], name: "Museen", art: "t", neueGruppe: "g1", annehmen: true).anwenden(auf: roh)
        #expect(w["groups"]?["g1"]?["n"]?.text == "Museen")
        #expect(w["groups"]?["g1"]?["k"]?.text == "t")
        #expect(w["places"]?["d"]?["g"]?.text == "g1")
        #expect(ReiseBearbeiten.fehler(.gruppenVorschlag(key: "x", orte: ["d"], name: "M", art: "t", neueGruppe: "g2", annehmen: true), in: roh) != nil)
        let n = ReiseAenderung.gruppenVorschlag(key: "t:kultur", orte: [], name: "", art: "t", neueGruppe: "", annehmen: false).anwenden(auf: roh)
        #expect(n["gsugNo"]?["t:kultur"] != nil)
        #expect(Reise(id: "t", roh: n).gruppenVorschlaege.count == 1)
    }
}

@Suite("Gruppen bearbeiten (grpNew/grpRen/grpdel)")
struct GruppeBearbeitenTests {
    let roh = try! JSONWert(jsonText: #"{"places":{"a":{"n":"A","g":["g0","g1"]},"b":{"n":"B","g":"g0"}},"groups":{"g0":{"n":"Alt"},"g1":{"n":"Zwei"}}}"#)

    @Test func neuUmbenennenLoeschen() {
        let n = ReiseAenderung.gruppeNeu(id: "g2", name: " Neu ", art: "t").anwenden(auf: roh)
        #expect(n["groups"]?["g2"]?["n"]?.text == "Neu")
        #expect(n["groups"]?["g2"]?["k"]?.text == "t")
        #expect(ReiseAenderung.gruppeNeu(id: "g3", name: "alt", art: "o").anwenden(auf: roh)["groups"]?["g3"] == nil)
        let r = ReiseAenderung.gruppeBearbeiten(gruppe: "g0", name: "Altstadt", art: "o").anwenden(auf: roh)
        #expect(r["groups"]?["g0"]?["n"]?.text == "Altstadt" && r["groups"]?["g0"]?["k"]?.text == "o")
        let d = ReiseAenderung.gruppeLoeschen(gruppe: "g0").anwenden(auf: roh)
        #expect(d["groups"]?["g0"] == nil)
        #expect(d["places"]?["a"]?["g"]?.text == "g1")
        #expect(d["places"]?["b"]?["g"] == nil)
        #expect(d["places"]?["b"]?["n"]?.text == "B")
    }
}

@Suite("Ort einer Gruppe zuordnen (grpset/setGroup)")
struct OrtGruppeTests {
    let roh = try! JSONWert(jsonText: #"{"places":{"a":{"n":"A","g":"g0"},"v":{"n":"A","of":"a"},"b":{"n":"B"}},"groups":{"g0":{"n":"Alt"},"g1":{"n":"Zwei"}}}"#)

    @Test func anAbUndKeine() {
        let zwei = ReiseAenderung.ortGruppe(ort: "v", gruppe: "g1", an: true).anwenden(auf: roh)
        #expect(zwei["places"]?["a"]?["g"]?.liste?.compactMap(\.text) == ["g0", "g1"])
        #expect(zwei["places"]?["v"]?["g"] == nil)
        let eins = ReiseAenderung.ortGruppe(ort: "a", gruppe: "g0", an: false).anwenden(auf: zwei)
        #expect(eins["places"]?["a"]?["g"]?.text == "g1")
        let keine = ReiseAenderung.ortGruppe(ort: "a", gruppe: "", an: false).anwenden(auf: zwei)
        #expect(keine["places"]?["a"]?["g"] == nil)
        let b = ReiseAenderung.ortGruppe(ort: "b", gruppe: "g0", an: true).anwenden(auf: roh)
        #expect(b["places"]?["b"]?["g"]?.text == "g0")
    }
}
