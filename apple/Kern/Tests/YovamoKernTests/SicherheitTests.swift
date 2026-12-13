import Testing
@testable import YovamoKern

@Suite struct SicherheitTests {
    @Test func wortfilterTrifft() {
        #expect(Wortfilter.anstoessig("du Arschloch"))
        #expect(Wortfilter.anstoessig("Riesenarschloch!"))
        #expect(!Wortfilter.anstoessig("a r s c h"))
        #expect(Wortfilter.anstoessig("W1chs3r"))
        #expect(Wortfilter.anstoessig("drecksauuuu"))  // wie Web: 3+ gleiche → 2, Wortteil zählt
        #expect(Wortfilter.anstoessig("ich bring dich um."))
        #expect(Wortfilter.anstoessig("KYS"))
    }
    @Test func wortfilterLaesstNormales() {
        #expect(!Wortfilter.anstoessig("Das Museum war spastisch voll"))  // „spast“ nur als ganzes Wort
        #expect(!Wortfilter.anstoessig("Schöner Tag am Strand, 3 Kugeln Eis"))
        #expect(!Wortfilter.anstoessig(""))
    }
    @Test func normiert() {
        #expect(Wortfilter.normiert("  Hallo,   WELT!! ") == " hallo welt ")
        #expect(Wortfilter.normiert("sooooo") == " soo ")
    }
    @Test func meldungFelder() {
        let m = Meldung.nachricht(chat: "a_b", id: "m1", von: "b", name: "Bea", text: "hallo")
        #expect(m.dokId(ich: "a") == "a_m~a_b~m1")
        let f = m.felder(ich: "a", grund: 3, at: 5)
        #expect(f["k"] as? String == "msg")
        #expect(f["reason"] as? String == "Spam oder Betrug")
        #expect(f["ref"] as? String == "chats/a_b/msgs/m1")
        #expect(f["owner"] as? String == "b")
        #expect(Set(f.keys).isSubset(of: ["by", "target", "owner", "reason", "n", "at", "k", "ref"]))
        #expect(Meldung.person("x", name: "X").felder(ich: "a", grund: 99, at: 1)["n"] as? String == "X")
        #expect(Meldung.person("x", name: "X").felder(ich: "a", grund: 99, at: 1)["reason"] as? String == "Sonstiges")
    }
    @Test func blockieren() {
        #expect(Blockieren.dokId(ich: "a", person: "b") == "a_b")
        #expect(Blockieren.folgen(ich: "a", person: "b") == ["a_b", "b_a"])
        #expect((Blockieren.felder(ich: "a", person: "b", name: String(repeating: "n", count: 80), at: 1)["name"] as? String)?.count == 60)
    }
}
