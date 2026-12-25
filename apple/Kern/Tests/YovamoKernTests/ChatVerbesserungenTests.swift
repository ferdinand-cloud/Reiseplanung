import Foundation
import Testing
@testable import YovamoKern

/// Messenger-Verbesserungen (Ferdinand 25.12.2026)
@Suite("Chat: Links und nicht Gesendetes")
struct ChatVerbesserungenTests {
    private func links(_ t: String) -> [String] { ChatVerweise.finden(t).map { String(t[$0.bereich]) + "|" + $0.url.absoluteString } }

    /// gleiche Fälle wie der Web-Test „Links in Nachrichten antippen“
    @Test func linksWieImWeb() {
        #expect(links("Schau https://example.com/a?b=1.") == ["https://example.com/a?b=1|https://example.com/a?b=1"])
        #expect(links("(siehe www.example.com)") == ["www.example.com|https://www.example.com"])
        #expect(links("https://de.wikipedia.org/wiki/Porto_(Stadt), schön") == ["https://de.wikipedia.org/wiki/Porto_(Stadt)|https://de.wikipedia.org/wiki/Porto_(Stadt)"])
        #expect(links("HTTPS://Example.com und www.b.de!").count == 2)
        #expect(links("hotel.de, a@www.example.com, www.x, http://, xhttps://a.de").isEmpty)
        #expect(links("ganz normaler Text").isEmpty)
    }

    @Test func umlauteImLink() {
        let v = ChatVerweise.finden("https://example.com/Straße")
        #expect(v.count == 1 && v[0].url.absoluteString.hasPrefix("https://example.com/Stra"))
    }

    @Test func sucheFindetAlles() {
        let l = [ChatNachricht(id: "1", felder: ["from": "a", "at": 1, "t": "Café Größe"]),
                 ChatNachricht(id: "2", felder: ["from": "a", "at": 2, "t": "", "ct": ["u": "x", "n": "Mia Café"]]),
                 ChatNachricht(id: "3", felder: ["from": "a", "at": 3, "t": "", "trip": ["id": "r", "n": "Porto", "role": "view"]]),
                 ChatNachricht(id: "4", felder: ["from": "a", "at": 4, "del": true])]
        #expect(ChatSuchText.finden("cafe", in: l) == ["2", "1"])
        #expect(ChatSuchText.finden(" ", in: l).isEmpty)
        let e = l.compactMap { ChatSuchText.Eintrag($0, cid: "c") }
        #expect(!e.contains { $0.id == "4" })
        #expect(ChatSuchText.treffer("CAFE", in: e) { $0.id != "1" }.map(\.id) == ["2"])
        #expect(ChatSuchText.treffer("cafe", in: e, hoechstens: 1) { _ in true }.map(\.id) == ["2"])
    }

    /// „alle Nachrichten auf dem iPhone“: das Fenster des Servers rückt den lückenlosen Teil nur vor, wenn nichts dazwischen fehlt
    @Test func lueckenlosNurOhneLuecke() {
        #expect(ChatLogik.lueckenlos(bisher: 0, fenster: [5, 6, 7], seite: 100) == 7)     // ganzer Chat im Fenster
        #expect(ChatLogik.lueckenlos(bisher: 0, fenster: [5, 6, 7], seite: 3) == nil)     // davor kann etwas fehlen
        #expect(ChatLogik.lueckenlos(bisher: 5, fenster: [5, 6, 7], seite: 3) == 7)       // schließt an
        #expect(ChatLogik.lueckenlos(bisher: 9, fenster: [5, 6, 7], seite: 3) == nil)
        #expect(ChatLogik.lueckenlos(bisher: 0, fenster: []) == nil)
    }

    @Test func nichtGesendetesUebersteht() throws {
        let o = FileManager.default.temporaryDirectory.appendingPathComponent("ng-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: o) }
        let text = NichtGesendet(id: "a", cid: "x_y", text: "Hallo", antwortId: "m1", at: 5, laeuft: true)
        let ton = NichtGesendet(id: "b", cid: "x_y", text: "", antwortId: nil, at: 6, laeuft: true, ton: .init(datei: "b.m4a", dauer: 3, welle: "123"))
        let weg = NichtGesendet(id: "c", cid: "x_y", text: "", antwortId: nil, at: 7, laeuft: false, pdf: .init(datei: "c.pdf", name: "Plan.pdf"))
        NichtGesendetAblage.speichern([text, ton, weg], ordner: o, konto: "x")
        try Data([1]).write(to: o.appendingPathComponent("b.m4a"))
        let l = NichtGesendetAblage.nachNeustart(NichtGesendetAblage.lesen(ordner: o, konto: "x"), ordner: o)
        #expect(l.map(\.id) == ["a", "b"])
        #expect(l[0] == text)          // Text schickt Firestore selbst noch ab
        #expect(!l[1].laeuft)          // Hochladen ist abgebrochen
        #expect(NichtGesendetAblage.lesen(ordner: o, konto: "y").isEmpty)
        NichtGesendetAblage.speichern([], ordner: o, konto: "x")
        #expect(NichtGesendetAblage.lesen(ordner: o, konto: "x").isEmpty)
    }

    // MARK: Weiterleiten an mehrere Chats (Punkte 4 und 5)

    @Test func weiterleitenKontaktReisePdf() {
        let k = ChatNachricht(id: "k", felder: ["from": "a", "at": 1, "t": "", "ct": ["u": "u1", "n": "anna"]])
        let wk = ChatTeilen.weiterleitung(k)
        #expect(wk?.ort == "Kontakt · anna" && (wk?.nachricht["ct"] as? [String: Any])?["u"] as? String == "u1")
        let r = ChatNachricht(id: "r", felder: ["from": "a", "at": 1, "t": "", "trip": ["id": "t1", "n": "Rom", "role": "view", "nd": 3, "neu": "x"]])
        let wr = ChatTeilen.weiterleitung(r)
        #expect(wr?.ort == "Reise · Rom" && (wr?.nachricht["trip"] as? [String: Any])?["neu"] as? String == "x")
        // Einladungen gelten nur der eingeladenen Person
        #expect(ChatTeilen.weiterleitung(ChatNachricht(id: "e", felder: ["from": "a", "at": 1, "t": "", "trip": ["id": "t1", "n": "Rom", "role": "member"]])) == nil)
        // PDF: wählbar, die Datei wird erst kopiert
        let d = ChatNachricht(id: "d", felder: ["from": "a", "at": 1, "t": "", "doc": ["id": "d1", "n": "Plan.pdf", "sz": 5]])
        #expect(ChatLoeschen.weiterleitbar(d) && ChatTeilen.weiterleitung(d) == nil)
    }

    @Test func weiterleitZiele() {
        let namen = ["a": "Anna", "b": "Ben", "c": "Clara", "x": "Xaver"]
        let L = [Chat(id: "b_ich", felder: ["members": ["b", "ich"], "at": 5], ich: "ich"),
                 Chat(id: "g_1", felder: ["grp": true, "name": "Lissabon", "members": ["ich", "a", "c"], "at": 9], ich: "ich"),
                 Chat(id: "ich_x", felder: ["members": ["ich", "x"], "at": 7], ich: "ich")]
        func z(_ q: String) -> (chats: [Chat], freunde: [String]) {
            ChatTeilen.weiterleitZiele(chats: L, freunde: ["c", "b", "a", "x"], ich: "ich", suche: q, gesperrt: { $0 == "x" }, anfrage: { _ in false },
                                       titel: { ChatLogik.titel($0, ich: "ich", reiseName: nil) { namen[$0] ?? $0 } }, name: { namen[$0] ?? $0 })
        }
        #expect(z("").chats.map(\.id) == ["g_1", "b_ich"] && z("").freunde == ["a", "c"])
        #expect(z("anna").chats.map(\.id) == ["g_1"] && z("anna").freunde == ["a"])
        #expect(z("xaver").chats.isEmpty && z("xaver").freunde.isEmpty)
        #expect(ChatTeilen.weiterleitMeldung(nachrichten: 1, ziele: ["Ben"], fehler: []) == "An Ben weitergeleitet")
        #expect(ChatTeilen.weiterleitMeldung(nachrichten: 3, ziele: ["Ben", "Rom"], fehler: []) == "3 Nachrichten an 2 Chats weitergeleitet")
        #expect(ChatTeilen.weiterleitMeldung(nachrichten: 3, ziele: ["Ben", "Rom"], fehler: ["Rom"]) == "Nicht weitergeleitet an Rom")
        #expect(ChatTeilen.weiterleitMeldung(nachrichten: 1, ziele: ["Ben"], fehler: ["Ben"]) == "Weiterleiten fehlgeschlagen")
    }
}
