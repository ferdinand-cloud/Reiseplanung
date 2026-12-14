import Foundation

/// Alle Emojis nach Kategorien für „Mit anderem Emoji reagieren“ (Ferdinand 14.12.2026, Vorbild WhatsApp).
/// Aus Unicode-Bereichen gebaut (nur Zeichen, die von sich aus als Emoji erscheinen; ohne Hautfarben-Bausteine),
/// dazu einzelne Zeichen, die erst mit U+FE0F als Emoji erscheinen (❤️ ✅ …). Suche über den englischen
/// Unicode-Namen und deutsche Stichwörter.
public enum EmojiKatalog {
    public struct Kategorie: Sendable, Identifiable {
        public let id: String
        public let titel: String
        /// SF-Symbol für die Leiste unten
        public let symbol: String
        public let emojis: [String]
    }

    public static let kategorien: [Kategorie] = bauen()

    /// Suche: Treffer über englischen Namen oder deutsche Stichwörter (Groß/Klein und Akzente egal)
    public static func suchen(_ text: String) -> [String] {
        let q = text.trimmingCharacters(in: .whitespaces).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        guard !q.isEmpty else { return [] }
        var englisch: [String] = [q]
        for (de, en) in stichwoerter where de.hasPrefix(q) || q.hasPrefix(de) { englisch.append(contentsOf: en) }
        var out: [String] = []
        var gesehen = Set<String>()
        for k in kategorien {
            for e in k.emojis where !gesehen.contains(e) {
                let n = name(e)
                if e == text || englisch.contains(where: { n.contains($0) }) {
                    gesehen.insert(e)
                    out.append(e)
                }
            }
        }
        return out
    }

    /// englischer Unicode-Name in Kleinbuchstaben („red heart“ → „heavy black heart“ bei ❤️)
    public static func name(_ e: String) -> String {
        e.unicodeScalars.compactMap { $0.properties.name }.joined(separator: " ").lowercased()
    }

    // MARK: Aufbau

    private static let flaggenLaender = ["DE", "AT", "CH", "IT", "FR", "ES", "PT", "NL", "BE", "LU", "DK", "SE", "NO", "FI", "IS",
                                         "IE", "GB", "PL", "CZ", "SK", "HU", "SI", "HR", "GR", "TR", "CY", "MT", "EE", "LV", "LT",
                                         "US", "CA", "MX", "BR", "AR", "CL", "PE", "CO", "CU", "JP", "KR", "CN", "TH", "VN", "ID",
                                         "PH", "SG", "MY", "IN", "LK", "MV", "AE", "IL", "EG", "MA", "ZA", "KE", "TZ", "AU", "NZ"]

    private static func bauen() -> [Kategorie] {
        let plan: [(String, String, String, [ClosedRange<UInt32>], [String])] = [
            ("smileys", "Smileys & Personen", "face.smiling",
             [0x1F600...0x1F64F, 0x1F910...0x1F92F, 0x1F970...0x1F97F, 0x1FAE0...0x1FAFF, 0x1F440...0x1F487,
              0x1F90C...0x1F90F, 0x1F9D0...0x1F9DF, 0x1F930...0x1F939, 0x1F4AA...0x1F4AA, 0x1F9B5...0x1F9BB],
             ["☺️", "☹️", "✌️", "☝️", "✍️"]),
            ("natur", "Tiere & Natur", "pawprint",
             [0x1F400...0x1F43F, 0x1F980...0x1F9AE, 0x1FAB0...0x1FABF, 0x1F330...0x1F344, 0x1F490...0x1F490,
              0x1F311...0x1F320, 0x1F308...0x1F308],
             ["☀️", "☁️", "⛅", "⚡", "❄️", "☃️", "🌍", "🌎", "🌏"]),
            ("essen", "Essen & Trinken", "fork.knife",
             [0x1F345...0x1F37F, 0x1F950...0x1F96F, 0x1F9C0...0x1F9CB, 0x1FAD0...0x1FADF], ["☕"]),
            ("aktivitaet", "Aktivitäten", "soccerball",
             [0x1F380...0x1F3D3, 0x1F93A...0x1F94F, 0x1F9E9...0x1F9E9, 0x1FA80...0x1FA8F],
             ["⚽", "⚾", "⛳", "⛸️", "⛷️"]),
            ("reisen", "Reisen & Orte", "car",
             [0x1F680...0x1F6FF, 0x1F3D4...0x1F3F0, 0x1F5FA...0x1F5FF, 0x1F301...0x1F307, 0x1F309...0x1F310],
             ["⛰️", "⛪", "⛲", "⛺", "⛵", "⛴️", "✈️", "⛽"]),
            ("objekte", "Objekte", "lightbulb",
             [0x1F488...0x1F492, 0x1F4A0...0x1F4FF, 0x1F50B...0x1F51D, 0x1FA70...0x1FA7C, 0x1FA90...0x1FAAF, 0x1F9F0...0x1F9FF],
             ["⌚", "⏰", "⌛", "☎️", "✉️", "✏️", "✂️"]),
            ("symbole", "Symbole", "number",
             [0x1F493...0x1F49F, 0x1F51E...0x1F53D, 0x1F7E0...0x1F7EB, 0x1F90D...0x1F90E, 0x1F9E1...0x1F9E1,
              0x1FA75...0x1FA77],
             ["❤️", "🖤", "❣️", "💯", "✅", "☑️", "✔️", "❌", "❎", "➕", "➖", "➗", "❓", "❔", "❗", "❕", "⭐", "🌟",
              "✨", "⭕", "‼️", "⁉️", "♻️", "⚠️", "🚫", "🔞", "💤", "♥️", "➡️", "⬅️", "⬆️", "⬇️", "🔄", "🆗", "🆕", "🆒"]),
        ]
        var gesehen = Set<String>()
        var out: [Kategorie] = []
        for (id, titel, symbol, bereiche, extra) in plan {
            var liste: [String] = []
            for e in extra where !gesehen.contains(e) { gesehen.insert(e); liste.append(e) }
            for b in bereiche {
                for wert in b {
                    guard let s = Unicode.Scalar(wert) else { continue }
                    let p = s.properties
                    guard p.isEmojiPresentation, !p.isEmojiModifier else { continue }
                    let e = String(Character(s))
                    if gesehen.insert(e).inserted { liste.append(e) }
                }
            }
            out.append(Kategorie(id: id, titel: titel, symbol: symbol, emojis: liste))
        }
        let flaggen = flaggenLaender.map { code in
            String(String.UnicodeScalarView(code.unicodeScalars.compactMap { Unicode.Scalar(0x1F1E6 + $0.value - 65) }))
        }
        out.append(Kategorie(id: "flaggen", titel: "Flaggen", symbol: "flag",
                           emojis: (["🏳️", "🏴", "🏁", "🚩"] + flaggen).filter { gesehen.insert($0).inserted }))
        return out
    }

    /// deutsche Stichwörter → Teile englischer Unicode-Namen
    private static let stichwoerter: [String: [String]] = [
        "herz": ["heart"], "liebe": ["heart", "kiss", "love"], "lach": ["laugh", "joy", "grin", "rolling"],
        "lächeln": ["smil"], "lacheln": ["smil"], "froh": ["smil", "grin"], "glücklich": ["smil", "grin"], "gluecklich": ["smil", "grin"],
        "traurig": ["sad", "cry", "frown", "disappointed"], "wein": ["cry", "wine"], "wütend": ["angry", "pouting", "rage"],
        "wuetend": ["angry", "pouting", "rage"], "sauer": ["angry", "pouting"], "überrascht": ["astonished", "open mouth", "hushed"],
        "schock": ["astonished", "scream"], "kuss": ["kiss"], "daumen": ["thumbs"], "gut": ["thumbs up", "ok hand"],
        "schlecht": ["thumbs down"], "hand": ["hand", "clap", "wave"], "klatsch": ["clap"], "beten": ["folded hands"],
        "danke": ["folded hands"], "bitte": ["folded hands"], "feuer": ["fire"], "party": ["party", "confetti", "balloon"],
        "feiern": ["party", "confetti", "champagne", "clinking"], "geschenk": ["gift", "present"], "stern": ["star"],
        "sonne": ["sun"], "regen": ["rain", "umbrella"], "schnee": ["snow"], "wolke": ["cloud"], "mond": ["moon"],
        "hund": ["dog"], "katze": ["cat"], "affe": ["monkey"], "vogel": ["bird"], "fisch": ["fish"], "baum": ["tree"],
        "blume": ["flower", "rose", "tulip", "blossom"], "essen": ["fork", "plate"], "kaffee": ["coffee", "hot beverage"],
        "bier": ["beer"], "pizza": ["pizza"], "eis": ["ice", "cream"], "kuchen": ["cake"], "auto": ["car", "automobile"],
        "zug": ["train", "railway"], "bus": ["bus"], "flugzeug": ["airplane"], "flug": ["airplane"], "schiff": ["ship", "boat"],
        "fahrrad": ["bicycle"], "strand": ["beach", "umbrella on ground"], "berg": ["mountain"], "haus": ["house"],
        "hotel": ["hotel"], "koffer": ["luggage"], "karte": ["map"], "welt": ["globe", "earth"], "geld": ["money", "dollar", "euro"],
        "handy": ["mobile phone"], "kamera": ["camera"], "foto": ["camera"], "musik": ["music", "note"], "ball": ["ball"],
        "fußball": ["soccer"], "fussball": ["soccer"], "ja": ["check mark"], "haken": ["check mark"], "ok": ["ok", "check mark"],
        "nein": ["cross mark", "no entry", "prohibited"], "kreuz": ["cross mark"], "frage": ["question"], "achtung": ["warning", "exclamation"],
        "rakete": ["rocket"], "cool": ["sunglasses"], "brille": ["glasses"], "müde": ["sleep", "yawn", "tired"], "muede": ["sleep", "yawn", "tired"],
        "krank": ["mask", "thermometer", "sneez", "nauseated"], "kalt": ["cold", "freezing"], "heiß": ["hot"], "heiss": ["hot"],
        "teufel": ["devil", "imp"], "engel": ["angel", "halo"], "geist": ["ghost"], "kacke": ["pile of poo"], "hundert": ["hundred"],
        "flagge": ["flag"], "uhr": ["clock", "watch"], "zeit": ["clock", "hourglass"], "licht": ["light bulb"], "idee": ["light bulb"],
    ]
}
