import Foundation
import Testing
@testable import YovamoKern

@Suite("Foto bearbeiten wie die Foto-Ansicht")
struct FotoBearbeitenTests {
    static let roh = try! JSONWert(jsonText: #"{"photos":{"p4":["a","b"],"p5":["c"]},"capt":{"a":"Hallo"},"privPh":{"a":1}}"#)

    @Test func textUndPrivat() {
        let t = FotoBearbeiten.text(Self.roh, foto: "b", text: "  Brücke ")
        #expect(t["capt"]?.objekt?["b"]?.text == "Brücke")
        #expect(FotoBearbeiten.text(t, foto: "b", text: " ")["capt"]?.objekt?["b"] == nil)
        #expect(FotoBearbeiten.istPrivat(Self.roh, foto: "a"))
        let p = FotoBearbeiten.privat(Self.roh, foto: "a", an: false)
        #expect(!FotoBearbeiten.istPrivat(p, foto: "a"))
    }

    @Test func verschiebenUndEntfernen() {
        let v = FotoBearbeiten.verschieben(Self.roh, foto: "c", nach: "p4")
        #expect(v["photos"]?.objekt?["p4"]?.textListe == ["a", "b", "c"])
        #expect(v["photos"]?.objekt?["p5"] == nil)
        #expect(FotoBearbeiten.ort(v, foto: "c") == "p4")
        let e = FotoBearbeiten.entfernen(Self.roh, foto: "a")
        #expect(e["photos"]?.objekt?["p4"]?.textListe == ["b"])
        #expect(e["capt"]?.objekt?["a"] == nil)
        #expect(e["privPh"]?.objekt?["a"] == nil)
    }
}
