import Foundation
import Testing
@testable import YovamoKern

@Suite("Link zum Mitverfolgen wie vlKey/vlUrl/vlWatch der Web-App")
struct MitverfolgenTests {
    @Test func schluesselWieWeb() {
        for _ in 0..<50 {
            let k = Mitverfolgen.schluessel()
            #expect(k.count == 16)
            #expect(Mitverfolgen.gueltig(k))
            #expect(!k.contains("l") && !k.contains("o") && !k.contains("0") && !k.contains("1"))
        }
        #expect(!Mitverfolgen.gueltig("t1abc"))
        #expect(!Mitverfolgen.gueltig("abcdefghijkmnpqrl"))
    }

    @Test func adresseMitNameUndReise() {
        let a = Mitverfolgen.adresse(schluessel: "abcdefghijkmnpqr", von: "@lena", reise: "Lissabon & Porto")
        #expect(a == "https://ferdinand-cloud.github.io/Reiseplanung/?folgen=abcdefghijkmnpqr&von=lena&n=Lissabon%20%26%20Porto")
        #expect(Mitverfolgen.adresse(schluessel: "abcdefghijkmnpqr", von: "", reise: "") == "https://ferdinand-cloud.github.io/Reiseplanung/?folgen=abcdefghijkmnpqr")
        let lang = Mitverfolgen.adresse(schluessel: "k", von: String(repeating: "x", count: 80), reise: "", basis: "/")
        #expect(lang == "/?folgen=k&von=" + String(repeating: "x", count: 60))
        #expect(Mitverfolgen.teilenText(reise: "Rom") == "Verfolge meine Reise „Rom“ in Yovamo.")
    }

    @Test func wessenWieTrsWhose() {
        #expect(Mitverfolgen.wessen("lena") == "lenas")
        #expect(Mitverfolgen.wessen("@Hans") == "Hans’")
        #expect(Mitverfolgen.wessen("Max") == "Max’")
        #expect(Mitverfolgen.wessen("") == nil)
    }

    @Test func zustandszeile() {
        #expect(Mitverfolgen.zustand(an: false, anfragen: 3) == "Aus")
        #expect(Mitverfolgen.zustand(an: true, anfragen: 0) == "An")
        #expect(Mitverfolgen.zustand(an: true, anfragen: 1) == "An · 1 Anfrage")
        #expect(Mitverfolgen.zustand(an: true, anfragen: 2) == "An · 2 Anfragen")
    }

    @Test func anfrageLesen() {
        let v = JSONWert(beliebig: ["trip": "t1", "owner": "o", "from": "u2", "key": "k", "name": "max", "email": "m@x.de", "tname": "Rom", "at": 5.0])
        let a = MitverfolgenAnfrage(id: "t1_u2", felder: v)
        #expect(a?.reise == "t1" && a?.von == "u2" && a?.reiseName == "Rom" && a?.at == 5)
        #expect(a?.anzeige == "@max")
        #expect(MitverfolgenAnfrage(id: "x", felder: JSONWert(beliebig: ["trip": "t1"])) == nil)
        #expect(MitverfolgenAnfrage(id: "x", reise: "t", von: "u", email: "a@b.de").anzeige == "a@b.de")
        #expect(MitverfolgenAnfrage(id: "x", reise: "t", von: "u").anzeige == "Unbekannt")
    }
}
