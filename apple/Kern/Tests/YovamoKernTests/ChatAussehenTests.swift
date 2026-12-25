import Testing
@testable import YovamoKern

@Suite struct ChatAussehenTests {
    @Test func standardUndName() {
        #expect(ChatAussehen().istStandard)
        #expect(ChatAussehen().name == "Standard")
        #expect(ChatAussehen().felder == nil)
        #expect(ChatAussehen(bg: "meer").name == "Meer")
        #expect(ChatAussehen(me: "oliv").name == "Angepasst")
        #expect(ChatAussehen(bg: "nacht").hintergrund.dunkel)
        #expect(ChatAussehen(bg: "gibtsnicht").hintergrund.k == "")
    }
    @Test func lesenAusEinstellung() {
        let e = ChatEinstellung(felder: ["look": ["bg": "minze", "me": "petrol", "pat": true, "big": false], "bgph": "data:x"])
        #expect(e.aussehen == ChatAussehen(bg: "minze", me: "petrol", muster: true, gross: false))
        #expect(e.hintergrundFoto == "data:x")
        let c = Chat(id: "a_b", felder: ["members": ["a", "b"], "look": ["a": ["bg": "sand"]]], ich: "a")
        #expect(ChatEinstellung.zusammen(neu: nil, alt: c.altEinstellung).aussehen?.bg == "sand")
        #expect((ChatAussehen(bg: "sand", gross: true).felder?["big"] as? Bool) == true)
    }

    @Test func schemaNachHintergrund() {
        #expect(ChatAussehen().schemaDunkel == nil)
        #expect(ChatAussehen(me: "rose").schemaDunkel == nil)
        #expect(ChatAussehen(bg: "himmel").schemaDunkel == false)
        #expect(ChatAussehen(bg: "foto").schemaDunkel == false)
        #expect(ChatAussehen(bg: "nacht").schemaDunkel == true)
    }
}
