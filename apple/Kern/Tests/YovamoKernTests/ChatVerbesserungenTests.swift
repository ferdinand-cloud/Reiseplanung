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
}
