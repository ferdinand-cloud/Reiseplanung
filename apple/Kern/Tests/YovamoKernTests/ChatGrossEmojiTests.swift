import Testing
@testable import YovamoKern

/// Einzelne Emojis groß und bewegt (Ferdinand 25.12.2026) – gleiche Fälle wie der Klicktest „Chat: einzelne Emojis groß …“
@Suite("Chat: einzelne Emojis groß")
struct ChatGrossEmojiTests {
    @Test func nurEinBisDreiEmojis() {
        let faelle: [(String, Int?)] = [
            ("🥰", 1), ("❤️", 1), ("👍🏽", 1), ("👨‍👩‍👧", 1), ("🇩🇪", 1), ("🏴󠁧󠁢󠁥󠁮󠁧󠁿", 1), ("1️⃣", 1), ("❤️‍🔥", 1), ("🙋🏽‍♀️", 1), ("✌🏻", 1), ("🏳️‍🌈", 1),
            ("👍🏽 ❤️", 2), ("🇩🇪🇫🇷", 2), ("😂😂😂", 3), (" 😂 ", 1),
            ("😂😂😂😂", nil), ("Schön 😍", nil), ("12", nil), ("1", nil), ("#", nil), ("™", nil), ("❤", nil), ("", nil), ("  ", nil)
        ]
        for (t, n) in faelle { #expect(ChatGrossEmoji.liste(t)?.count == n, "\(t)") }
    }

    @Test func mitZitatFotoOderKarteNormal() {
        #expect(ChatGrossEmoji.liste(ChatNachricht(id: "a", felder: ["from": "u1", "at": 1, "t": "😍"])) == ["😍"])
        #expect(ChatGrossEmoji.liste(ChatNachricht(id: "b", felder: ["from": "u1", "at": 1, "t": "😍", "re": ["id": "a", "from": "u1", "t": "x"]])) == nil)
        #expect(ChatGrossEmoji.liste(ChatNachricht(id: "c", felder: ["from": "u1", "at": 1, "t": "😍", "place": ["n": "Katz", "la": 40.7, "lo": -73.9] as [String: Any]])) == nil)
    }

    @Test func passendeBewegung() {
        #expect(ChatGrossEmoji.art("❤️") == .herz)
        #expect(ChatGrossEmoji.art("👋🏿") == .winken)
        #expect(ChatGrossEmoji.art("😂") == .lachen)
        #expect(ChatGrossEmoji.art("🦔") == .hopp)
    }

    /// Jede Bewegung beginnt und endet in Ruhelage (sonst springt das Emoji) und läuft vorwärts
    @Test func beginntUndEndetInRuhe() {
        for a in ChatGrossEmoji.Art.allCases {
            let b = ChatGrossEmoji.tabelle(a)
            guard let erstes = b.bilder.first, let letztes = b.bilder.last else { Issue.record("\(a) leer"); continue }
            for x in [erstes, letztes] { #expect(x.x == 0 && x.y == 0 && x.drehung == 0 && x.breite == 1 && x.hoehe == 1, "\(a)") }
            #expect(erstes.zeit == 0 && letztes.zeit == 1 && zip(b.bilder, b.bilder.dropFirst()).allSatisfy { $0.zeit < $1.zeit }, "\(a)")
            #expect(b.dauer > 1 && b.dauer < 2, "\(a)")
        }
    }

    @Test func groessenGestuft() {
        #expect(ChatGrossEmoji.groesse(anzahl: 1) > ChatGrossEmoji.groesse(anzahl: 2))
        #expect(ChatGrossEmoji.groesse(anzahl: 2) > ChatGrossEmoji.groesse(anzahl: 3))
    }
}
