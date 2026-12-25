import Foundation
import Testing
@testable import YovamoKern

/// Messenger-Punkte 8–33 (Ferdinand 25.12.2026)
@Suite("Chat: Erwähnung, Gruppenbild und kleine Punkte")
struct ChatKleinesTests {
    private let leute = [ChatErwaehnung.Person(uid: "a", name: "Anna"), .init(uid: "l", name: "Anna Lena"), .init(uid: "o", name: "@Özgür"), .init(uid: "b", name: "Ben")]
    private func name(_ u: String) -> String { ["ich": "Ich", "a": "Anna", "b": "Ben", "c": "Cem"][u] ?? "?" }
    private func gruppe(_ d: [String: Any] = [:]) -> Chat {
        var f: [String: Any] = ["grp": true, "members": ["ich", "a", "b"], "at": 100, "last": ["t": "Hallo", "from": "a", "at": 100]]
        f.merge(d) { _, n in n }
        return Chat(id: "g1", felder: f, ich: "ich")
    }
    private func n(_ id: String, _ von: String, _ at: Int, _ d: [String: Any] = [:]) -> ChatNachricht {
        var f: [String: Any] = ["from": von, "at": at, "t": "Text \(id)"]
        f.merge(d) { _, n in n }
        return ChatNachricht(id: id, felder: f)
    }

    @Test func erwaehnungImText() {
        #expect(ChatErwaehnung.finden("Hi @anna lena und @Ben!", leute: leute) == ["l": "anna lena", "b": "Ben"])
        #expect(ChatErwaehnung.finden("@Anna, @Anna Lena", leute: leute) == ["a": "Anna", "l": "Anna Lena"])
        #expect(ChatErwaehnung.finden("mail@Ben @Benno @Özgür", leute: leute) == ["o": "Özgür"])
        #expect(ChatErwaehnung.finden("Anna", leute: leute).isEmpty)
        let t = "Hi @Anna Lena, @Anna"
        #expect(ChatErwaehnung.stellen(t, namen: ["Anna", "Anna Lena"]).map { String(t[$0]) } == ["@Anna Lena", "@Anna"])
    }

    @Test func erwaehnungBeimTippen() throws {
        #expect(ChatErwaehnung.offen(vorher: "Hi ", jetzt: "Hi @") == .init(von: 3, bis: 4, suche: ""))
        let o = try #require(ChatErwaehnung.offen(vorher: "Hi @a du", jetzt: "Hi @an du"))
        #expect(o == .init(von: 3, bis: 6, suche: "an"))
        #expect(ChatErwaehnung.einsetzen("Hi @an du", o, leute[0]) == "Hi @Anna du")
        #expect(ChatErwaehnung.offen(vorher: "a", jetzt: "a@") == nil)
        #expect(ChatErwaehnung.offen(vorher: "@Anna", jetzt: "@Anna ") == nil)
        #expect(ChatErwaehnung.offen(vorher: "@Anna x", jetzt: "") == nil)
        #expect(ChatErwaehnung.treffer("n", leute: leute).map(\.uid) == ["a", "l", "b"])
        #expect(ChatErwaehnung.treffer("oz", leute: leute).map(\.uid) == ["o"])
        #expect(ChatErwaehnung.treffer("", leute: leute).count == 4)
    }

    @Test func erwaehnungInFeldern() {
        let m = ChatSenden.textNachricht(von: "a", text: "@Ich", at: 100, erwaehnt: ["ich": "Ich"])
        #expect(ChatNachricht(id: "1", felder: m).erwaehnungen == ["ich": "Ich"])
        let f = ChatSenden.chatFelder(cid: "g1", ich: "a", meinName: "", partner: "", partnerName: "", at: 100, letzteText: "@Ich", erwaehnt: ["ich": "Ich"])
        #expect(f["mnt"] as? [String: Int64] == ["ich": 100])
        let c = gruppe(["mnt": ["ich": 100]])
        #expect(ChatErwaehnung.neu(c, ich: "ich"))
        #expect(!ChatErwaehnung.neu(gruppe(["mnt": ["ich": 90]]), ich: "ich"))
        #expect(ChatErwaehnung.ungelesen(c, ich: "ich", gelesenBis: 99))
        #expect(!ChatErwaehnung.ungelesen(c, ich: "ich", gelesenBis: 100))
    }

    @Test func gruppenbild() {
        #expect(gruppe(["pic": "gp1"]).bild == "gp1")
        #expect(Chat(id: "ich_a", felder: ["members": ["ich", "a"], "pic": "x"], ich: "ich").bild == "")
        #expect(ChatLogik.systemText(n("s", "a", 1, ["sys": ["k": "pic"]]), ich: "ich", name: name) == "Anna hat das Gruppenbild geändert")
        #expect(ChatLogik.systemText(n("s", "ich", 1, ["sys": ["k": "pic", "n": "weg"]]), ich: "ich", name: name) == "Du hast das Gruppenbild entfernt")
    }

    /// Wer später dazukam, zählt für ältere Nachrichten nicht mit
    @Test func lesestatusDamals() {
        let c = gruppe(["jn": ["b": 80]]), m = n("1", "ich", 50), neu = n("2", "ich", 90)
        #expect(ChatLogik.haken(m, chat: c, ich: "ich", gelesenVon: ["a": 60], lesebestaetigungAn: true) == .gelesen)
        #expect(ChatLogik.haken(neu, chat: c, ich: "ich", gelesenVon: ["a": 95], lesebestaetigungAn: true) == .gesendet)
        let z = [n("s", "a", 70, ["sys": ["k": "add", "u": ["b"]]])]
        #expect(ChatLogik.haken(m, chat: gruppe(), ich: "ich", gelesenVon: ["a": 60], lesebestaetigungAn: true, beitritte: ChatLogik.beitritte(z)) == .gelesen)
        let i = ChatLogik.infoMitZeiten(m, chat: c, ich: "ich", gelesenVon: [:], lesezeiten: [:], lesebestaetigungAn: true)
        #expect(i.offen.map(\.uid) == ["a"])
    }

    /// „Für mich löschen“ der letzten: die Übersicht zeigt die davor, bis etwas Neues kommt
    @Test func vorschauNachLoeschen() throws {
        let c = gruppe(), L = [n("1", "b", 90), n("2", "a", 100)]
        let h = try #require(ChatLogik.ersatz(c, geladen: L, einstellung: .init(), weg: ["2"], blockiert: [], ich: "ich", name: name))
        let e = ChatEinstellung(felder: ["hl": h])
        #expect(ChatLogik.sicht(c, einstellung: e, blockiert: [], geladen: [], ich: "ich", name: name).letzte?.text == "Text 1")
        let neu = gruppe(["last": ["t": "Neu", "from": "a", "at": 120]])
        #expect(ChatLogik.sicht(neu, einstellung: e, blockiert: [], geladen: [], ich: "ich", name: name).letzte?.text == "Neu")
        #expect(ChatLogik.ersatz(c, geladen: L, einstellung: .init(), weg: ["1"], blockiert: [], ich: "ich", name: name) == nil)
        let leer = try #require(ChatLogik.ersatz(c, geladen: [L[1]], einstellung: .init(), weg: ["2"], blockiert: [], ich: "ich", name: name))
        #expect(ChatLogik.sicht(c, einstellung: ChatEinstellung(felder: ["hl": leer]), blockiert: [], geladen: [], ich: "ich", name: name).letzte?.text == "")
    }

    @Test func blockierteInGruppen() {
        let c = gruppe(), L = [n("1", "b", 90), n("2", "a", 100)]
        #expect(ChatLogik.sicht(c, einstellung: .init(), blockiert: ["a"], geladen: L, ich: "ich", name: name).letzte?.text == "Text 1")
        #expect(ChatLogik.sicht(c, einstellung: .init(), blockiert: ["a"], geladen: [], ich: "ich", name: name).letzte?.text == "Nachricht einer blockierten Person")
        #expect(ChatUngelesen.zaehlen(L, ab: 0, ich: "ich", ohne: ["a"]) == 1)
    }

    @Test func fuerAlleGeloescht() {
        var alt: [String: Int64] = [:]
        for i in 0..<200 { alt["m\(i)"] = Int64(i + 1) }
        let f = ChatLoeschen.gelFelder(["neu"], bisher: alt, at: 1000)
        #expect(f["gel.neu"] == .some(.some(1000)))
        #expect(f["gel.m0"] == .some(.none))
        #expect(f.count == 2)
        #expect(gruppe(["gel": ["x": 5]]).geloeschte == ["x": 5])
    }

    @Test func ankunftEndet() throws {
        let a = try #require(n("1", "a", 1, ["eta": ["n": "Porto", "at": 1_000_000, "st": "go"]]).ankunft)
        #expect(a.anzeige(jetzt: 4_600_000) == "go")
        #expect(a.anzeige(jetzt: 4_600_001) == "end")
    }

    @Test func onlineNurNeueste() {
        let chats = (0..<5).map { Chat(id: "ich_p\($0)", felder: ["members": ["ich", "p\($0)"], "at": 100 - $0], ich: "ich") }
        var fix = ChatEinstellung(); fix.fixiertAt = 1
        #expect(ChatLogik.onlinePartner(chats, ich: "ich", hoechstens: 2) { $0.id == "ich_p4" ? fix : ChatEinstellung() } == ["p0", "p1", "p4"])
    }
}
