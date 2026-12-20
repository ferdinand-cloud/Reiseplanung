import Foundation
import Testing
@testable import YovamoKern

/// Chat mit 537 gespeicherten Nachrichten fror die iPhone-App beim Öffnen ein (Ferdinand 20.12.2026): beim Öffnen nur die
/// neuesten `ChatLogik.seite`, der Rest bleibt Reserve fürs Hochscrollen.
@Suite("Chat: beim Öffnen begrenzter Verlauf")
struct ChatOeffnenTests {
    func m(_ i: Int, at: Int64? = nil) -> ChatNachricht {
        ChatNachricht(id: "m\(i)", felder: ["from": "a", "at": at ?? Int64(1_000 + i), "t": "\(i)"])
    }

    @Test func langerVerlaufWirdGeteilt() {
        let t = ChatLogik.beimOeffnen((0..<537).map { m($0) }.shuffled())
        #expect(t.zeigen.count == ChatLogik.seite)
        #expect(t.reserve.count == 437)
        #expect(t.zeigen.first?.id == "m437" && t.zeigen.last?.id == "m536")
        #expect(t.reserve.last?.id == "m436")
    }

    @Test func kurzerVerlaufBleibtGanz() {
        let t = ChatLogik.beimOeffnen((0..<26).map { m($0) })
        #expect(t.zeigen.count == 26 && t.reserve.isEmpty)
    }

    @Test func doppelteNurEinmalUndGleicheZeitNachKennung() {
        let t = ChatLogik.beimOeffnen([m(2, at: 5), m(1, at: 5), m(1, at: 5)], seite: 10)
        #expect(t.zeigen.map(\.id) == ["m1", "m2"])
    }
}
