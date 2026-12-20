import Foundation
import Testing
@testable import YovamoKern

/// Löschen im Chat wie Web 08m-chat-auswahl.js (Ferdinand 19.12.2026, IMG_3528/3529)
@Suite("Chat: Löschen mit Auswahl, Für alle / Für mich")
struct ChatLoeschenTests {
    let ich = "aaa"
    let du = "bbb"

    @Test func fuerAlleNurEigene() {
        let a = ChatNachricht(id: "m1", felder: ["from": ich, "at": 1, "t": "Hallo"])
        let b = ChatNachricht(id: "m2", felder: ["from": du, "at": 2, "t": "Hi"])
        let weg = ChatNachricht(id: "m3", felder: ["from": ich, "at": 3, "del": true])
        #expect(ChatLoeschen.fuerAlleMoeglich([a], ich: ich))
        #expect(!ChatLoeschen.fuerAlleMoeglich([a, b], ich: ich))
        #expect(!ChatLoeschen.fuerAlleMoeglich([a, weg], ich: ich))
        #expect(!ChatLoeschen.fuerAlleMoeglich([a], ich: ich, kannSchreiben: false))
        #expect(!ChatLoeschen.fuerAlleMoeglich([], ich: ich))
        #expect(ChatLoeschen.titel(1) == "Nachricht löschen?" && ChatLoeschen.titel(3) == "3 Nachrichten löschen?")
        #expect(ChatLoeschen.leiste(2) == "2 ausgewählt")
    }

    /// Weiterleiten mit Auswahl (IMG_3579, 20.12.2026): wählbar, Reihenfolge, Teilen-Text
    @Test func weiterleitenAuswahl() {
        let a = ChatNachricht(id: "m1", felder: ["from": ich, "at": 1, "t": "Hallo"])
        let f = ChatNachricht(id: "m2", felder: ["from": du, "at": 2, "t": "", "al": [["id": "f1", "th": "x", "w": 1, "h": 1]]])
        let v = ChatNachricht(id: "m3", felder: ["from": du, "at": 3, "t": "", "vo": ["d": 3, "n": 0]])
        let weg = ChatNachricht(id: "m4", felder: ["from": ich, "at": 4, "del": true])
        let o = ChatNachricht(id: "m5", felder: ["from": du, "at": 5, "t": "Hier", "place": ["n": "Café Lisboa", "c": "essen"]])
        #expect(ChatLoeschen.waehlbar(a, art: .weiterleiten) && ChatLoeschen.waehlbar(f, art: .weiterleiten) && ChatLoeschen.waehlbar(o, art: .weiterleiten))
        #expect(!ChatLoeschen.waehlbar(v, art: .weiterleiten) && !ChatLoeschen.waehlbar(weg, art: .weiterleiten))
        #expect(ChatLoeschen.waehlbar(v, art: .loeschen) && ChatLoeschen.waehlbar(v, art: .alle))
        let r = ChatLoeschen.inReihenfolge([a, f, v, weg, o], ["m5", "m1", "m3"], art: .weiterleiten)
        #expect(r.map(\.id) == ["m1", "m5"])
        #expect(ChatLoeschen.teilenText([a, o]) == "Hallo\n\nHier\nCafé Lisboa")
    }

    @Test func hinweisUndDateien() {
        let m = ChatNachricht(id: "m1", felder: ["from": ich, "at": 42, "t": "Fotos",
                                                 "al": [["id": "f1", "th": "x", "w": 1, "h": 1, "st": 1], ["id": "f2", "th": "x", "w": 1, "h": 1]],
                                                 "doc": ["id": "d1", "n": "Plan.pdf", "sz": 10]])
        let h = ChatLoeschen.hinweis(m)
        #expect(h["from"] as? String == ich && h["at"] as? Int64 == 42 && h["del"] as? Bool == true && h.count == 3)
        #expect(ChatLoeschen.dateien(m, cid: "aaa_bbb") == ["chats/aaa_bbb/img/f1", "chats/aaa_bbb/docs/d1"])
        let weg = ChatNachricht(id: "m1", felder: h)
        #expect(weg.geloescht && weg.text.isEmpty && weg.album.isEmpty && weg.kurztext == "Nachricht gelöscht")
        #expect(ChatLoeschen.blasenText(eigen: true) == "Du hast diese Nachricht gelöscht.")
        #expect(ChatLoeschen.blasenText(eigen: false) == "Diese Nachricht wurde gelöscht.")
    }

    @Test func letzteUndVerbergen() throws {
        let m = ChatNachricht(id: "m1", felder: ["from": ich, "at": 50, "t": "x"])
        let c = Chat(id: "aaa_bbb", felder: ["members": [ich, du], "last": ["t": "x", "from": ich, "at": 50]], ich: ich)
        let l = try #require(ChatLoeschen.letzte([m], chat: c, ich: ich))
        #expect(l["t"] as? String == "Nachricht gelöscht" && l["at"] as? Int64 == 50)
        let alt = Chat(id: "aaa_bbb", felder: ["members": [ich, du], "last": ["t": "y", "from": du, "at": 60]], ich: ich)
        #expect(ChatLoeschen.letzte([m], chat: alt, ich: ich) == nil)
        let v = ChatEinstellen.verbergen(["m1", "m2"])
        #expect((v["hide"] as? [String: Bool]) == ["m1": true, "m2": true])
    }
}
