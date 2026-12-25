import Foundation
import Testing
@testable import YovamoKern

@Suite struct ChatAussehenTests {
    /// Weiße Schrift muss auf jeder eigenen Blasenfarbe lesbar sein (mindestens 4,5:1; Ferdinand 25.12.2026, Wahl „Dunklerer Ton“)
    @Test func blasenfarbenTragenWeisseSchrift() {
        func hell(_ hex: String) -> Double {
            let v = UInt32(hex.dropFirst(), radix: 16) ?? 0
            func k(_ s: UInt32) -> Double {
                let c = Double((v >> s) & 0xFF) / 255
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * k(16) + 0.7152 * k(8) + 0.0722 * k(0)
        }
        for f in ChatAussehen.blasen where !f.hex.isEmpty {
            let kontrast = 1.05 / (hell(f.hex) + 0.05)
            #expect(kontrast >= 4.5, "\(f.n) \(f.hex): \(kontrast)")
        }
    }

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
