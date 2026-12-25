import Foundation

// Einzelne Emojis groß und bewegt (Ferdinand 25.12.2026, „wie bei WhatsApp“; Karte: „A · Apple-Emoji, bewegt sich als Ganzes“).
// Eine Nachricht nur aus 1–3 Emojis steht groß und ohne Blase im Verlauf. Gleiche Regeln und Tabellen wie Web
// `CHEMOK`/`CHEMOW`/`chEmoList` in src/teile/08w-chat-emoji.js – Änderungen immer an beiden Stellen.

public enum ChatGrossEmoji {
    /// Die 1–3 Emojis, wenn der Text nur daraus besteht (Leerzeichen dazwischen erlaubt), sonst nil
    public static func liste(_ text: String) -> [String]? {
        guard !text.isEmpty, text.utf16.count <= 120 else { return nil }
        let zeichen = text.filter { !$0.isWhitespace }
        guard (1...3).contains(zeichen.count), zeichen.allSatisfy(istEmoji) else { return nil }
        return zeichen.map(String.init)
    }

    /// Die Emojis einer Nachricht ohne Zitat, Foto, Sprache oder Karte (sonst normale Blase)
    public static func liste(_ m: ChatNachricht) -> [String]? {
        guard ChatLogik.eineBlase(m), m.antwortAuf == nil, m.album.isEmpty, m.sprache == nil, !m.geloescht else { return nil }
        return liste(m.text)
    }

    /// Als Emoji dargestellt: von sich aus (😀), mit U+FE0F (❤️), mit Hautfarbe (✌🏻), Flagge oder Taste (1️⃣) – nie „1“ oder „™“
    static func istEmoji(_ c: Character) -> Bool {
        let s = Array(c.unicodeScalars)
        guard let a = s.first else { return false }
        if (0x1F1E6...0x1F1FF).contains(a.value) { return s.count == 2 }
        if s.contains(where: { $0.value == 0x20E3 }) { return true }
        if a.properties.isEmojiPresentation { return true }
        guard s.count > 1, a.properties.isEmoji else { return false }
        return s[1].value == 0xFE0F || (a.properties.isEmojiModifierBase && s[1].properties.isEmojiModifier)
    }

    /// Schriftgröße: 1 am größten, 2 und 3 kleiner (wie WhatsApp)
    public static func groesse(anzahl: Int) -> Double { anzahl <= 1 ? 64 : (anzahl == 2 ? 50 : 38) }

    /// Bei mehreren Emojis startet jedes etwas nach dem vorigen
    public static let versatz = 0.11

    public enum Art: String, CaseIterable, Sendable { case herz, lachen, liebe, weinen, staunen, wut, winken, daumen, klatsch, feuer, feier, hopp }

    public struct Bild: Sendable {
        /// 0…1
        public let zeit: Double
        /// Verschiebung in % der Größe
        public let x: Double, y: Double
        /// Drehung in Grad
        public let drehung: Double
        public let breite: Double, hoehe: Double

        init(_ zeit: Double, _ x: Double, _ y: Double, _ drehung: Double, _ breite: Double, _ hoehe: Double) {
            self.zeit = zeit
            self.x = x
            self.y = y
            self.drehung = drehung
            self.breite = breite
            self.hoehe = hoehe
        }
    }

    public struct Bewegung: Sendable {
        public let dauer: Double
        /// Drehpunkt 0…1 (links oben = 0, 0)
        public let drehpunktX: Double, drehpunktY: Double
        public let bilder: [Bild]
    }

    /// Bewegung zum Emoji (Hautfarbe egal); was nicht in der Liste steht, hüpft
    public static func art(_ emoji: String) -> Art {
        var u = String.UnicodeScalarView()
        for s in emoji.unicodeScalars where s.value != 0xFE0F && !(0x1F3FB...0x1F3FF).contains(s.value) { u.append(s) }
        return jeEmoji[String(u)] ?? .hopp
    }

    public static func bewegung(_ emoji: String) -> Bewegung { tabelle(art(emoji)) }

    private static let jeEmoji: [String: Art] = {
        var d: [String: Art] = [:]
        for (art, liste) in woerter { for e in liste.split(separator: " ") { d[String(e)] = art } }
        return d
    }()

    private static let woerter: [(Art, String)] = [
        (.herz, "❤ 🧡 💛 💚 💙 💜 🖤 🤍 🤎 🩷 🩵 🩶 💕 💞 💓 💗 💖 💘 💝 💟 ❣ ❤‍🔥 ❤‍🩹 🫶"),
        (.lachen, "😂 🤣 😆 😄 😃 😀 😁 😅 😹 😸 🙃 🤪 😜 😝 😛"),
        (.liebe, "🥰 😍 😘 😗 😙 😚 😊 ☺ 😇 🤗 😻 😽 🤩 😌 🥹 🫠"),
        (.weinen, "😢 😭 🥺 😿 😥 😞 😔 🥲 😩 😫 ☹ 🙁 💔 😰 😨"),
        (.staunen, "😮 😯 😲 😱 🤯 😳 🙀 😵 👀 ❗ ❓ ‼ ⁉ 💥"),
        (.wut, "😡 😠 🤬 👿 😤 😾 🥶 🥵"),
        (.winken, "👋 🖐 ✋ 🤚 🫱 🫲 🙋 🙋‍♀ 🙋‍♂ 🔔 ☝ 🌴"),
        (.daumen, "👍 👎 👌 💪 🤙 ✌ 🤞 🤘 🤟 👊 ✊ 🫡"),
        (.klatsch, "👏 🙌 🙏 🤝 🤲"),
        (.feuer, "🔥 🕯 ✨ ⭐ 🌟 ☀ 💯"),
        (.feier, "🎉 🥳 🎊 🍾 🥂 🍻 🍺 🎁 🎂 🎄 🪅 💃 🕺")
    ]

    /// je Art eigene Zeilen mit festem Typ: ein großes Wörterbuch prüft der Übersetzer zu langsam
    static func tabelle(_ a: Art) -> Bewegung {
        switch a {
        case .herz:
            return Bewegung(dauer: 1.5, drehpunktX: 0.5, drehpunktY: 0.55, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.12, 0, 0, 0, 1.2, 1.2), Bild(0.24, 0, 0, 0, 0.96, 0.96), Bild(0.36, 0, 0, 0, 1.15, 1.15), Bild(0.52, 0, 0, 0, 1, 1), Bild(0.64, 0, 0, 0, 1.16, 1.16), Bild(0.78, 0, 0, 0, 0.98, 0.98), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .lachen:
            return Bewegung(dauer: 1.5, drehpunktX: 0.5, drehpunktY: 0.7, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.1, 0, -5, -9, 1.06, 1.06), Bild(0.22, 0, 0, 8, 1.04, 1), Bild(0.34, 0, -5, -9, 1.06, 1.06), Bild(0.46, 0, 0, 8, 1.04, 1), Bild(0.58, 0, -4, -7, 1.05, 1.05), Bild(0.72, 0, 0, 5, 1.02, 1), Bild(0.86, 0, 0, -2, 1, 1), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .liebe:
            return Bewegung(dauer: 1.7, drehpunktX: 0.5, drehpunktY: 0.8, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.18, 0, -3, -7, 1.1, 1.1), Bild(0.42, 0, -3, 7, 1.12, 1.12), Bild(0.66, 0, -2, -5, 1.07, 1.07), Bild(0.84, 0, 0, 2, 1.02, 1.02), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .weinen:
            return Bewegung(dauer: 1.7, drehpunktX: 0.5, drehpunktY: 1.0, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.2, 0, 0, 0, 1.05, 0.92), Bild(0.3, -2, 0, -2, 1.05, 0.92), Bild(0.4, 2, 0, 2, 1.05, 0.92), Bild(0.5, -2, 0, -2, 1.05, 0.92), Bild(0.6, 2, 0, 2, 1.05, 0.92), Bild(0.76, 0, 0, 0, 1.02, 0.97), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .staunen:
            return Bewegung(dauer: 1.3, drehpunktX: 0.5, drehpunktY: 0.6, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.12, 0, 2, 0, 0.88, 0.88), Bild(0.34, 0, -5, 0, 1.22, 1.22), Bild(0.48, 0, -4, -3, 1.18, 1.18), Bild(0.6, 0, -4, 3, 1.18, 1.18), Bild(0.78, 0, 0, 0, 1.04, 1.04), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .wut:
            return Bewegung(dauer: 1.3, drehpunktX: 0.5, drehpunktY: 0.6, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.2, 0, 1, 0, 1.1, 1.06), Bild(0.28, -4, 1, -3, 1.1, 1.06), Bild(0.36, 4, 1, 3, 1.1, 1.06), Bild(0.44, -4, 1, -3, 1.1, 1.06), Bild(0.52, 4, 1, 3, 1.1, 1.06), Bild(0.6, -3, 1, -2, 1.08, 1.05), Bild(0.7, 2, 0, 1, 1.04, 1.03), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .winken:
            return Bewegung(dauer: 1.5, drehpunktX: 0.65, drehpunktY: 0.9, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.14, 0, 0, 18, 1.04, 1.04), Bild(0.28, 0, 0, -12, 1.04, 1.04), Bild(0.42, 0, 0, 18, 1.04, 1.04), Bild(0.56, 0, 0, -12, 1.04, 1.04), Bild(0.7, 0, 0, 12, 1.02, 1.02), Bild(0.84, 0, 0, -4, 1, 1), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .daumen:
            return Bewegung(dauer: 1.2, drehpunktX: 0.4, drehpunktY: 0.9, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.18, 0, 3, 16, 0.94, 0.94), Bild(0.42, 0, -7, -14, 1.18, 1.18), Bild(0.6, 0, -2, 5, 1.05, 1.05), Bild(0.78, 0, 0, -2, 1.01, 1.01), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .klatsch:
            return Bewegung(dauer: 1.3, drehpunktX: 0.5, drehpunktY: 0.7, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.12, 0, -3, -4, 1.15, 1.1), Bild(0.24, 0, 0, 0, 0.95, 1), Bild(0.38, 0, -3, -4, 1.15, 1.1), Bild(0.5, 0, 0, 0, 0.95, 1), Bild(0.64, 0, -3, -4, 1.13, 1.08), Bild(0.78, 0, 0, 0, 0.98, 1), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .feuer:
            return Bewegung(dauer: 1.5, drehpunktX: 0.5, drehpunktY: 1.0, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.14, 0, 0, -3, 0.95, 1.14), Bild(0.28, 0, 0, 3, 1.05, 0.95), Bild(0.42, 0, 0, -3, 0.94, 1.17), Bild(0.56, 0, 0, 3, 1.04, 0.97), Bild(0.7, 0, 0, -2, 0.97, 1.1), Bild(0.85, 0, 0, 1, 1.01, 0.99), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .feier:
            return Bewegung(dauer: 1.4, drehpunktX: 0.3, drehpunktY: 0.9, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.14, 0, 2, 12, 0.88, 0.88), Bild(0.32, 0, -6, -14, 1.2, 1.2), Bild(0.48, 0, -2, 9, 1.08, 1.08), Bild(0.64, 0, -3, -6, 1.06, 1.06), Bild(0.82, 0, 0, 3, 1.01, 1.01), Bild(1, 0, 0, 0, 1, 1)
            ])
        case .hopp:
            return Bewegung(dauer: 1.1, drehpunktX: 0.5, drehpunktY: 1.0, bilder: [
                Bild(0, 0, 0, 0, 1, 1), Bild(0.14, 0, 0, 0, 1.1, 0.86), Bild(0.36, 0, -16, 0, 0.96, 1.08), Bild(0.56, 0, 0, 0, 1.07, 0.92), Bild(0.74, 0, -5, 0, 0.99, 1.02), Bild(0.88, 0, 0, 0, 1.02, 0.98), Bild(1, 0, 0, 0, 1, 1)
            ])
        }
    }
}
