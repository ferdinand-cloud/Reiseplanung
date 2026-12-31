import Foundation
import Testing
@testable import YovamoKern

/// Unsinnige Zahlen aus Nachrichten, Reisen und Eingaben dürfen die App nie beenden (Analyse 31.12.2026)
@Suite("Zahlen von außen ohne Absturz")
struct SichereZahlenTests {
    @Test func wandeln() {
        #expect(Int(sicher: 3.9) == 3)
        #expect(Int(sicher: -2) == -2)
        #expect(Int(sicher: .nan) == 0)
        #expect(Int(sicher: 1e300) == 9_007_199_254_740_992)
        #expect(Int64(sicher: -.infinity) == -9_007_199_254_740_992)
    }

    @Test func chatNachrichtMitUnsinn() {
        for x: Any in [1e300, Double.infinity, Double.nan, "nan", "1e999", -5.0] {
            let m = ChatNachricht(id: "m", felder: [
                "from": "u", "at": x, "t": "", "loc": ["n": "Ort", "la": x, "lo": x], "vo": ["id": "a", "n": x, "d": x],
                "trip": ["id": "t", "n": "Reise", "nd": x, "np": x], "pdf": ["id": "p", "n": "x.pdf", "sz": x], "dn": x,
            ])
            #expect(m.sprache?.teilIds.count ?? 1 <= 200)
            if let b = m.ort?.breite { #expect(abs(b) <= 90) }
        }
    }

    @Test func lageNurAufDerErde() throws {
        let p = try JSONWert(jsonText: #"{"la":95.5,"lo":13.4}"#)
        #expect(Lage.aus(p) == nil)
        #expect(p["la"]?.alsBreite == nil)
        #expect(p["lo"]?.alsLaenge == 13.4)
        #expect(Lage.aus(try JSONWert(jsonText: #"{"la":52.5,"lo":13.4}"#)) == Lage(breite: 52.5, laenge: 13.4))
    }

    @Test func riesigerBetrag() {
        #expect(Abrechnung.betragLesen("99999999999999999999999999") != nil)
    }

    /// `document("a/b")` und `document("")` beenden die App
    @Test func kennungen() {
        #expect(Kennung.gueltig("abc_1"))
        #expect(!Kennung.gueltig(""))
        #expect(!Kennung.gueltig("a/b"))
        let m = ChatNachricht(id: "m", felder: ["from": "u", "at": 1, "vo": ["id": "a/b"], "al": [["id": "x/y"], ["id": "ok"]],
                                                "trip": ["id": "t/../u", "n": "Reise"]])
        #expect(m.sprache == nil)
        #expect(m.album.map(\.id) == ["ok"])
        #expect(m.reise?.id == "")
        #expect(Chat(id: "g1", felder: ["members": ["a", "b/c", ""]], ich: "a").mitglieder == ["a"])
    }
}
