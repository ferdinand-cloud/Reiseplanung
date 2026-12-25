import Foundation
import Testing
@testable import YovamoKern

/// Reaktion/Stimme auf eine Nachricht als `ev` im Chat-Dokument (Fehlerprotokoll 18.12.2026: kein Hinweis bei Reaktionen)
@Suite("Chat: Ereignis Reaktion/Stimme wie Web chEvSend/chEvSeen")
struct ChatEreignisTests {
    let ich = "aaa"
    let du = "bbb"

    @Test func lesenUndText() throws {
        let c = Chat(id: "aaa_bbb", felder: ["members": [ich, du],
                                             "ev": ["k": "rx", "from": du, "to": ich, "at": 1_800_000_000_000, "mid": "m9", "e": "❤️", "t": "Gern, 9 Uhr?"]], ich: ich)
        let e = try #require(c.ereignis)
        #expect(e.art == .reaktion && e.nachricht == "m9" && e.at == 1_800_000_000_000)
        #expect(e.fuerMich(ich))
        #expect(!e.fuerMich(du))
        #expect(e.text == "hat mit ❤️ auf „Gern, 9 Uhr?“ reagiert")
        let s = ChatEreignis(["k": "pv", "from": du, "to": ich, "at": 5, "t": "Wohin?", "o": "Rom"])
        #expect(s?.text == "hat in „Wohin?“ abgestimmt: Rom")
        #expect(ChatEreignis(["k": "xx", "from": du, "to": ich, "at": 5]) == nil)
        #expect(ChatEreignis(["k": "rx", "from": du, "at": 5]) == nil)
        #expect(Chat(id: "aaa_bbb", felder: ["members": [ich, du]], ich: ich).ereignis == nil)
    }

    @Test func stimmeMeldenWieWeb() throws {
        let m = ChatNachricht(id: "p1", felder: ["from": du, "at": 1, "poll": ["q": "Wohin?", "o": ["Rom", "Paris", "Wien"], "mu": true]])
        let f = try #require(ChatEreignis.stimme(zu: m, antworten: ["0", "2"], ich: ich, at: 7))
        #expect(f["k"] as? String == "pv" && f["to"] as? String == du && f["mid"] as? String == "p1")
        #expect(f["t"] as? String == "Wohin?" && f["o"] as? String == "Rom, Wien")
        // Stimme zurückgenommen, eigene Abstimmung oder keine Abstimmung: kein Ereignis
        #expect(ChatEreignis.stimme(zu: m, antworten: [], ich: ich, at: 7) == nil)
        #expect(ChatEreignis.stimme(zu: m, antworten: ["0"], ich: du, at: 7) == nil)
        #expect(ChatEreignis.stimme(zu: ChatNachricht(id: "x", felder: ["from": du, "at": 1, "t": "x"]), antworten: ["0"], ich: ich, at: 7) == nil)
    }

    @Test func schreibenNurBeiFremderNachricht() throws {
        let m = ChatNachricht(id: "m1", felder: ["from": du, "at": 1, "t": "Treffen   19 Uhr\nam Hotel?"])
        let f = try #require(ChatEreignis.reaktion(auf: m, emoji: "👍", ich: ich, at: 42))
        #expect(f["k"] as? String == "rx" && f["to"] as? String == du && f["from"] as? String == ich)
        #expect(f["mid"] as? String == "m1" && f["e"] as? String == "👍" && f["at"] as? Int64 == 42)
        #expect(f["t"] as? String == "Treffen 19 Uhr am Hotel?")
        // eigene Nachricht oder Reaktion entfernt: kein Ereignis
        #expect(ChatEreignis.reaktion(auf: ChatNachricht(id: "m2", felder: ["from": ich, "at": 1, "t": "x"]), emoji: "👍", ich: ich, at: 1) == nil)
        #expect(ChatEreignis.reaktion(auf: m, emoji: "", ich: ich, at: 1) == nil)
        #expect(ChatEreignis.ausschnitt(ChatNachricht(id: "m3", felder: ["from": du, "at": 1])) == "")
    }
}
