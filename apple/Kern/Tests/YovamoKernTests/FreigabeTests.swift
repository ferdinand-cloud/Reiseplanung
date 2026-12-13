import Foundation
import Testing
@testable import YovamoKern

@Suite("Freigabe an einzelne Beobachter wie setPrivTo")
struct FreigabeTests {
    @Test func setzenUndEntfernen() throws {
        let r = try JSONWert(jsonText: #"{"places":{"p1":{"n":"A"},"p2":{"n":"A2","of":"p1"}}}"#)
        let a = Freigabe.setzen(r, art: .ort, id: "p2", uid: "b1", an: true)
        #expect(Freigabe.fuer(a, art: .ort, id: "p1") == ["b1"])
        let b = Freigabe.setzen(a, art: .ort, id: "p1", uid: "b2", an: true)
        #expect(Freigabe.fuer(b, art: .ort, id: "p2") == ["b1", "b2"])
        let c = Freigabe.setzen(Freigabe.setzen(b, art: .ort, id: "p1", uid: "b1", an: false), art: .ort, id: "p1", uid: "b2", an: false)
        #expect(c["privTo"] == nil)
        let d = Freigabe.setzen(r, art: .foto, id: "f1", uid: "b1", an: true)
        #expect(d["privTo"]?["ph:f1"]?.textListe == ["b1"])
    }
}
