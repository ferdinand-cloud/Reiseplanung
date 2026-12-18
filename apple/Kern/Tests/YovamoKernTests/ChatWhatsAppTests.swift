import Foundation
import Testing
@testable import YovamoKern

/// Chat-Darstellung wie WhatsApp und Fotos sofort senden (Ferdinand 17.12.2026)
@Suite("Chat wie WhatsApp: Fotos sofort, Zitat in der Blase")
struct ChatWhatsAppTests {
    func msg(_ id: String, _ felder: [String: Any]) -> ChatNachricht { ChatNachricht(id: id, felder: felder) }

    @Test("Ladekreis: Fortschritt nach Dateigröße gewichtet, nie über 1")
    func fortschritt() {
        #expect(ChatSenden.fortschritt([], gewichte: []) == 0)
        #expect(ChatSenden.fortschritt([0, 0], gewichte: [100, 300]) == 0)
        #expect(ChatSenden.fortschritt([1, 0], gewichte: [100, 300]) == 0.25)
        #expect(ChatSenden.fortschritt([1, 1], gewichte: [100, 300]) == 1)
        #expect(ChatSenden.fortschritt([2, 1], gewichte: [100, 300]) == 1)
        #expect(ChatSenden.fortschritt([0.5], gewichte: [0]) == 0.5)
        #expect(ChatSenden.fortschritt([1], gewichte: [1, 2]) == 0)
    }

    @Test("Angekommene Foto-Nachricht löst die wartende Blase ab")
    func angekommen() {
        #expect(ChatLogik.angekommen([], in: ["a"]).isEmpty)
        #expect(ChatLogik.angekommen(["w1", "w2"], in: ["x", "w2"]) == ["w2"])
        #expect(ChatLogik.angekommen(["w1"], in: []).isEmpty)
    }

    @Test("Einzelfoto füllt die Breite im eigenen Seitenverhältnis (vorher quadratisch mit leeren Flächen)")
    func einzelHoehe() {
        #expect(ChatLogik.einzelHoehe(breite: 240, bildBreite: 1200, bildHoehe: 1600) == 320)
        #expect(ChatLogik.einzelHoehe(breite: 240, bildBreite: 1600, bildHoehe: 1200) == 180)
        #expect(ChatLogik.einzelHoehe(breite: 240, bildBreite: 0, bildHoehe: 0) == 240)
        // sehr hohe Bilder werden begrenzt (0,6)
        #expect(ChatLogik.einzelHoehe(breite: 240, bildBreite: 500, bildHoehe: 3000) == 400)
    }

    @Test("Zitat in der Blase: „Du“ für eigene, sonst Name")
    func zitatName() {
        let m = msg("m", ["from": "bbb", "t": "Her damit", "at": 1, "re": ["id": "x", "from": "aaa", "t": "Cash"]])
        let r = try! #require(m.antwortAuf)
        #expect(ChatLogik.zitatName(r, ich: "aaa") { _ in "Hannah" } == "Du")
        #expect(ChatLogik.zitatName(r, ich: "bbb") { _ in "Ferdinand" } == "Ferdinand")
    }

    @Test("Eine Blase für Zitat, Fotos, Sprache und Text – Karten bleiben eigene Kästen")
    func eineBlase() {
        #expect(ChatLogik.eineBlase(msg("a", ["from": "a", "t": "Hallo", "at": 1])))
        #expect(ChatLogik.eineBlase(msg("b", ["from": "a", "t": "Bild", "at": 1,
                                              "al": [["id": "f1", "th": "data:image/jpeg;base64,AA", "w": 10, "h": 10, "st": 1]]])))
        let ort = msg("c", ["from": "a", "t": "Schau mal", "at": 1, "place": ["n": "Café", "la": 52.5, "lo": 13.4]])
        #expect(ort.ort != nil)
        #expect(!ChatLogik.eineBlase(ort))
    }

    @Test("Wartende Blase nutzt dasselbe Album-Format wie die fertige Nachricht")
    func albumFormat() {
        let b = AlbumBild(id: "f1", vorschau: "data:x", breite: 1200, hoehe: 1600, imSpeicher: true)
        #expect(b.id == "f1" && b.imSpeicher && b.breite == 1200)
    }
}
