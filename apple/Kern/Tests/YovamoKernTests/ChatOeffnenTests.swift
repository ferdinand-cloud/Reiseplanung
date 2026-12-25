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

    /// Nachtprüfung 25.12.2026: mehr als eine Seite neuer Nachrichten hinterließ eine unsichtbare Lücke im Verlauf
    @Test func lueckeNurOhneAnschluss() throws {
        let neu = (200..<300).map { m($0) }
        let l = try #require(ChatLogik.luecke(alt: (0..<50).map { m($0) }, neu: neu))
        #expect(l.nach == 1_049 && l.vor == 1_200)
        #expect(ChatLogik.luecke(alt: (150..<201).map { m($0) }, neu: neu) == nil)   // schließt an
        #expect(ChatLogik.luecke(alt: [], neu: neu) == nil)
        #expect(ChatLogik.luecke(alt: [m(0)], neu: (200..<210).map { m($0) }) == nil)   // kein volles Fenster: alles da
    }

    @Test func nachChatLeerenKeineAelteren() {
        #expect(ChatLogik.aeltereSichtbar(aelteste: 10, geleert: 0))
        #expect(ChatLogik.aeltereSichtbar(aelteste: 10, geleert: 5))
        #expect(!ChatLogik.aeltereSichtbar(aelteste: 5, geleert: 5))
    }

    @Test func sucheFindetNurSichtbares() {
        var e = ChatEinstellung()
        e.geleert = 1_001
        e.verborgen = ["m3"]
        let alle = (0..<5).map { m($0) } + [ChatNachricht(id: "weg", felder: ["from": "a", "at": 2_000, "del": true])]
        #expect(alle.filter { ChatLogik.sichtbar($0, e) }.map(\.id) == ["m2", "m4"])
    }

    @Test func fixierungMitZeit() {
        let c = Chat(id: "a_b", felder: ["members": ["a", "b"], "pin": ["id": "m1", "t": "x", "from": "a", "at": 77]], ich: "a")
        #expect(c.fixiert?.at == 77)
    }
}
