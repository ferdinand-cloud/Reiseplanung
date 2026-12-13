import Testing
@testable import YovamoKern

@Suite struct KommentareTests {
    @Test func erwaehnungen() {
        let p = ["u1": "Bea", "u2": "carl.m"]
        #expect(KommentarLogik.erwaehnungen("Hi @bea und @Carl.M!", personen: p) == ["u1", "u2"])
        #expect(KommentarLogik.erwaehnungen("kein @x", personen: p).isEmpty)
    }
    @Test func felder() {
        #expect(KommentarLogik.felder(ort: "p", text: "  ", ich: "a", email: "", at: 1, personen: [:]) == nil)
        let d = KommentarLogik.felder(ort: "p", text: "@Bea ja", ich: "a", email: "e", at: 1, personen: ["b": "Bea"], antwort: (id: "k1", uid: "b", name: "Bea"))!
        #expect(d["replyTo"] as? String == "k1")
        #expect(d["mentions"] as? [String] == ["b"])
        let d2 = KommentarLogik.felder(ort: "p", text: "ja", ich: "a", email: "e", at: 1, personen: ["b": "Bea"], antwort: (id: "k1", uid: "b", name: "Bea"))!
        #expect(d2["replyTo"] == nil)
    }
    @Test func faden() {
        let k = { (id: String, at: Int64, re: String) in Kommentar(id: id, felder: ["pid": "p", "text": "t", "by": "a", "at": at, "replyTo": re], privat: false) }
        let f = KommentarLogik.faden([k("c", 3, "b"), k("a", 1, ""), k("b", 2, "a"), k("d", 4, ""),
                                      Kommentar(id: "x", felder: ["pid": "lc:a", "by": "b", "at": 5], privat: false)])
        #expect(f.map(\.0.id) == ["a", "d"])
        #expect(f[0].1.map(\.id) == ["b", "c"])
    }
    @Test func erwaehnungsAnfang() {
        #expect(KommentarLogik.erwaehnungsAnfang("Hallo @Be") == "Be")
        #expect(KommentarLogik.erwaehnungsAnfang("mail@x") == nil)
        #expect(KommentarLogik.erwaehnungsAnfang("@Bea ok") == nil)
    }
}
