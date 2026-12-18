import Foundation
import Testing
@testable import YovamoKern

/// Fotoansicht im Chat wie WhatsApp (18.12.2026): Liste aller Fotos, Ort am Foto, Stern
@Suite("Chat-Fotoansicht wie WhatsApp")
struct ChatFotoAnsichtTests {
    func msg(_ id: String, _ felder: [String: Any]) -> ChatNachricht { ChatNachricht(id: id, felder: felder) }
    func al(_ id: String, _ extra: [String: Any] = [:]) -> [String: Any] {
        var d: [String: Any] = ["id": id, "th": "data:x", "w": 10, "h": 10, "st": 1]
        for (k, v) in extra { d[k] = v }
        return d
    }

    @Test("Alle Fotos des Chats in Verlaufsreihenfolge, ohne verborgene und geleerte")
    func liste() {
        let a = msg("a", ["from": "u1", "at": 30, "al": [al("f3")]])
        let b = msg("b", ["from": "me", "at": 10, "al": [al("f1"), al("f2")]])
        let c = msg("c", ["from": "u1", "at": 20, "t": "nur Text"])
        let d = msg("d", ["from": "u1", "at": 40, "al": [al("f4")]])
        let x = msg("x", ["from": "u1", "at": 5, "al": [al("f0")]])
        var e = ChatEinstellung()
        e.verborgen = ["d"]
        e.geleert = 6
        let l = ChatFotoAnsicht.eintraege([a, b, c, d, x], einstellung: e)
        #expect(l.map(\.bild.id) == ["f1", "f2", "f3"])
        #expect(l.map(\.id) == ["b#0", "b#1", "a#0"])
        #expect(ChatFotoAnsicht.kennung(nachricht: "b", bild: "f2", in: l) == "b#1")
        #expect(ChatFotoAnsicht.kennung(nachricht: "b", bild: "fx", in: l) == nil)
    }

    @Test("Ort am Foto: la/lo lesen, ungültige und 0/0 verwerfen")
    func ort() {
        let m = msg("m", ["from": "u1", "at": 1, "al": [al("f1", ["la": 38.7117, "lo": -9.1394]), al("f2"),
                                                       al("f3", ["la": 0, "lo": 0]), al("f4", ["la": 120, "lo": 3])]])
        #expect(m.album[0].hatOrt && m.album[0].ortBreite == 38.7117 && m.album[0].ortLaenge == -9.1394)
        #expect(!m.album[1].hatOrt)
        #expect(!m.album[2].hatOrt)
        #expect(!m.album[3].hatOrt)
        let l = ChatFotoAnsicht.lage(52.5200066, 13.404954)
        #expect(l?.0 == 52.52001)
        #expect(l?.1 == 13.40495)
        #expect(ChatFotoAnsicht.lage(0, 0)?.0 == nil)
        #expect(ChatFotoAnsicht.lage(nil, 3)?.0 == nil)
    }

    @Test("Ort beim Weiterleiten nur bei eigenen Fotos")
    func weiterleiten() {
        #expect(ChatFotoAnsicht.ortWeitergeben(msg("a", ["from": "me", "at": 1]), ich: "me"))
        #expect(!ChatFotoAnsicht.ortWeitergeben(msg("a", ["from": "u1", "at": 1]), ich: "me"))
    }

    @Test("Zeit im Kopf wie WhatsApp: TT.MM.JJ, HH:MM")
    func zeit() {
        let ms: Int64 = 1_797_103_620_000   // 12.12.2026 19:27 UTC
        #expect(ChatFotoAnsicht.zeit(ms, zeitzone: TimeZone(identifier: "UTC")!) == "12.12.26, 19:27")
        #expect(ChatFotoAnsicht.zeit(0) == "")
    }

    @Test("Stern: star-Karte lesen und schreiben")
    func stern() {
        let e = ChatEinstellung(felder: ["star": ["m1": true, "m2": false, "m3": true]])
        #expect(e.markiert == ["m1", "m3"])
        let an = ChatEinstellen.markieren("m9", true)["star"] as? [String: Bool]
        #expect(an == ["m9": true])
        let aus = ChatEinstellen.markieren("m9", false)["star"] as? [String: Bool]
        #expect(aus == ["m9": false])
    }
}
