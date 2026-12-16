import Testing
@testable import YovamoKern

@Suite struct TagTeilenTests {
    @Test func tagAlsNachricht() throws {
        let roh = JSONWert.objekt([
            "id": .text("t"), "name": .text("Lissabon"), "start": .text("2026-12-16"), "end": .text("2026-12-18"),
            "places": .objekt([
                "a": .objekt(["n": .text("Castelo"), "c": .text("sight"), "la": .zahl(38.7139), "lo": .zahl(-9.1335)]),
                "b": .objekt(["n": .text("Miradouro"), "c": .text("sight"), "la": .zahl(38.7166), "lo": .zahl(-9.1312)]),
                "p": .objekt(["n": .text("Geheim"), "c": .text("sight"), "la": .zahl(38.71), "lo": .zahl(-9.13)]),
                "s": .objekt(["n": .text("Abendessen"), "k": .text("slot")])
            ]),
            "order": .objekt(["2026-12-16": .liste([.text("a"), .text("p"), .text("s"), .text("b")])]),
            "privP": .objekt(["p": .wahr(true)])
        ])
        let r = Reise(id: "t", roh: roh)
        let x = try #require(ChatTeilen.tagNachricht(r, tag: "2026-12-16"))
        let day = try #require(x.nachricht["day"] as? [String: Any])
        let st = try #require(day["st"] as? [[String: Any]])
        #expect(st.map { $0["n"] as? String } == ["Castelo", "Miradouro"])
        #expect(day["dt"] as? String == "Mittwoch, 16. Dezember")
        #expect(x.vorschau == "Tag 1 · Mittwoch, 16. Dezember")
        #expect((day["km"] as? Int ?? 0) > 300)
    }

    @Test func leererTagOhneNachricht() {
        let roh = JSONWert.objekt(["id": .text("t"), "name": .text("X"), "start": .text("2026-12-16"), "end": .text("2026-12-17")])
        #expect(ChatTeilen.tagNachricht(Reise(id: "t", roh: roh), tag: "2026-12-16") == nil)
    }
}
