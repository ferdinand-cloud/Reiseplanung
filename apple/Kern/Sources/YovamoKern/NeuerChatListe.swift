import Foundation

/// Abschnitt „A“, „B“ … mit den Freunden darunter
public struct NeuerChatAbschnitt: Hashable, Sendable {
    public let buchstabe: String
    public let uids: [String]
}

/// „Neuer Chat“ wie WhatsApp (Ferdinand 19.12.2026), gleiche Ordnung wie Web `08o-neuer-chat.js`:
/// Neue Freunde (5 zuletzt hinzugefügte), Meine Freunde A–Z mit Index (#: alles ohne Buchstaben am Anfang),
/// Zuletzt kontaktiert (8 Zweier-Chats mit Freunden, neueste zuerst). Ohne Firebase und Oberfläche, damit `swift test` sie prüft.
public enum NeuerChatListe {
    /// Buchstaben des Index rechts (NCABC)
    public static let alphabet: [String] = "ABCDEFGHIJKLMNOPQRSTUVWXYZ#".map { String($0) }
    /// so viele neue Freunde (NCNEU)
    public static let neuMax = 5
    /// so viele zuletzt kontaktierte (NCZUL)
    public static let zuletztMax = 8

    /// erster Buchstabe ohne Akzente und ohne „@“ (Ä → A wie Web `norm`), sonst „#“
    public static func buchstabe(_ name: String) -> String {
        let n = name.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "@", with: "")
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de_DE"))
        guard let c = n.first else { return "#" }
        let s = String(c).uppercased()
        return s.count == 1 && s >= "A" && s <= "Z" ? s : "#"
    }

    /// Freunde nach Buchstaben, je Abschnitt alphabetisch; Reihenfolge wie `alphabet`
    public static func abschnitte(_ uids: [String], name: (String) -> String) -> [NeuerChatAbschnitt] {
        var by: [String: [String]] = [:]
        for u in sortiert(uids, name: name) { by[buchstabe(name(u)), default: []].append(u) }
        return alphabet.compactMap { b in by[b].map { NeuerChatAbschnitt(buchstabe: b, uids: $0) } }
    }

    public static func sortiert(_ uids: [String], name: (String) -> String) -> [String] {
        uids.sorted { name($0).localizedCaseInsensitiveCompare(name($1)) == .orderedAscending }
    }

    /// die zuletzt hinzugefügten Freunde (`seit` = Zeitpunkt des Freundschafts-Dokuments an mich, wie Web `FR.friends[].at`)
    public static func neueFreunde(_ uids: [String], seit: [String: Double], max: Int = neuMax) -> [String] {
        Array(uids.sorted { (seit[$0] ?? 0) > (seit[$1] ?? 0) }.prefix(max))
    }

    /// Zweier-Chats mit Freunden, neueste letzte Nachricht zuerst
    public static func zuletzt(_ chats: [Chat], ich: String, freunde: Set<String>, max: Int = zuletztMax) -> [String] {
        var L: [String] = []
        for c in chats.filter({ !$0.gruppe }).sorted(by: { ($0.letzte?.at ?? $0.at) > ($1.letzte?.at ?? $1.at) }) {
            let u = c.partner(ich: ich)
            if freunde.contains(u) && !L.contains(u) { L.append(u) }
            if L.count >= max { break }
        }
        return L
    }

    /// Abschnitt zum angetippten Buchstaben: er selbst oder der nächste vorhandene, sonst der letzte
    public static func ziel(_ b: String, vorhanden: [String]) -> String? {
        guard let i = alphabet.firstIndex(of: b) else { return vorhanden.last }
        for k in i..<alphabet.count where vorhanden.contains(alphabet[k]) { return alphabet[k] }
        return vorhanden.last
    }
}
