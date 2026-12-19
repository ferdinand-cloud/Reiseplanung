import Foundation
import Testing
@testable import YovamoKern

/// Neuer Chat wie WhatsApp (Ferdinand 19.12.2026), gleiche Ordnung wie Web 08o-neuer-chat.js
@Suite("Neuer Chat: Neue Freunde, A–Z, Zuletzt kontaktiert")
struct NeuerChatListeTests {
    let namen = ["a": "anna", "b": "Bert", "c": "Ödön", "d": "@zoe", "e": "1live", "f": "Clara"]
    func n(_ u: String) -> String { namen[u] ?? "" }

    @Test func buchstabenOhneAkzente() {
        #expect(NeuerChatListe.buchstabe("Ödön") == "O")
        #expect(NeuerChatListe.buchstabe("@zoe") == "Z")
        #expect(NeuerChatListe.buchstabe("1live") == "#")
        #expect(NeuerChatListe.buchstabe("") == "#")
    }

    @Test func abschnitteAlphabetisch() {
        let a = NeuerChatListe.abschnitte(["d", "c", "b", "a", "e", "f"], name: n)
        #expect(a.map(\.buchstabe) == ["A", "B", "C", "O", "Z", "#"])
        #expect(a.first?.uids == ["a"])
    }

    @Test func neueFreundeNachZeit() {
        let s: [String: Double] = ["a": 1, "b": 5, "c": 3, "d": 9, "e": 2, "f": 7]
        #expect(NeuerChatListe.neueFreunde(["a", "b", "c", "d", "e", "f"], seit: s) == ["d", "f", "b", "c", "e"])
    }

    @Test func zuletztNurFreundeNeuesteZuerst() {
        let ich = "me"
        let c1 = Chat(id: "a_me", felder: ["members": ["a", ich], "at": 1, "last": ["t": "x", "from": "a", "at": 100]], ich: ich)
        let c2 = Chat(id: "b_me", felder: ["members": ["b", ich], "at": 1, "last": ["t": "x", "from": "b", "at": 300]], ich: ich)
        let c3 = Chat(id: "me_x", felder: ["members": ["x", ich], "at": 1, "last": ["t": "x", "from": "x", "at": 500]], ich: ich)
        let g = Chat(id: "gq", felder: ["grp": true, "members": ["a", "b", ich], "at": 900], ich: ich)
        #expect(NeuerChatListe.zuletzt([c1, c2, c3, g], ich: ich, freunde: ["a", "b"]) == ["b", "a"])
    }

    @Test func indexSpringtZumNaechsten() {
        #expect(NeuerChatListe.ziel("D", vorhanden: ["A", "C", "F"]) == "F")
        #expect(NeuerChatListe.ziel("C", vorhanden: ["A", "C", "F"]) == "C")
        #expect(NeuerChatListe.ziel("Z", vorhanden: ["A", "C", "F"]) == "F")
    }
}
