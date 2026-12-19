import Foundation
import Testing
@testable import YovamoKern

/// Anzahl ungelesener Nachrichten wie Web `08n-chat-ungelesen-zahl.js` (Ferdinand 19.12.2026)
@Suite("Chat: Anzahl ungelesener Nachrichten wie Web chUnN")
struct ChatUngelesenTests {
    let ich = "aaa"
    let du = "bbb"
    func m(_ id: String, _ von: String, _ at: Int64, sys: Bool = false) -> ChatNachricht {
        var f: [String: Any] = ["from": von, "at": at, "t": "x"]
        if sys { f["sys"] = ["k": "new", "n": "Gruppe"] }
        return ChatNachricht(id: id, felder: f)
    }

    @Test func zaehltNurFremdeNachLesestelle() {
        let L = [m("a", du, 10), m("b", du, 50), m("c", ich, 55), m("d", du, 60), m("s", du, 65, sys: true), m("e", du, 70)]
        #expect(ChatUngelesen.zaehlen(L, ab: 40, ich: ich) == 3)
        #expect(ChatUngelesen.zaehlen(L, ab: 70, ich: ich) == 0)
    }

    @Test func geladenerVerlaufReicht() {
        let L = [m("a", du, 10), m("b", du, 50)]
        #expect(ChatUngelesen.deckt(L, ab: 20, letzte: 50))
        #expect(!ChatUngelesen.deckt(L, ab: 20, letzte: 60))
        #expect(!ChatUngelesen.deckt(L, ab: 5, letzte: 50, seite: 2))
        #expect(ChatUngelesen.deckt(L, ab: 5, letzte: 50, seite: 100))
        #expect(!ChatUngelesen.deckt([], ab: 5, letzte: 50))
    }

    @Test func textUndAnsage() {
        #expect(ChatUngelesen.text(0) == "")
        #expect(ChatUngelesen.text(7) == "7")
        #expect(ChatUngelesen.text(99) == "99")
        #expect(ChatUngelesen.text(100) == "99+")
        #expect(ChatUngelesen.ansage(3) == "3 ungelesen")
        #expect(ChatUngelesen.ansage(0) == "Ungelesen")
    }

    @Test func standHoltNurNeue() {
        var s = ChatUngelesen.Stand(ab: 40)
        #expect(s.fehlt(letzte: 70) && s.grenze == 100)
        s.dazu([m("b", du, 50), m("c", ich, 55), m("d", du, 60)], ich: ich, letzte: 60, grenze: s.grenze)
        #expect(s.n == 2 && s.bis == 60 && s.da && !s.fehlt(letzte: 60))
        #expect(s.fehlt(letzte: 80))
        s.dazu([m("e", du, 80)], ich: ich, letzte: 80, grenze: s.grenze)
        #expect(s.n == 3 && s.bis == 80)
        // nichts gefunden: nicht erneut fragen
        s.dazu([], ich: ich, letzte: 90, grenze: s.grenze)
        #expect(!s.fehlt(letzte: 90))
        // Grenze erreicht → 99+
        var v = ChatUngelesen.Stand(ab: 0)
        v.dazu((1...3).map { m("x\($0)", du, Int64($0)) }, ich: ich, letzte: 3, grenze: 3)
        #expect(ChatUngelesen.text(v.n) == "99+" && !v.fehlt(letzte: 500))
    }
}
