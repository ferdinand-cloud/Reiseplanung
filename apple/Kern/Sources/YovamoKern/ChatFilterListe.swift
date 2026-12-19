import Foundation

/// Chat-Übersicht filtern (Ferdinand 19.12.2026, Bild Projektdateien chat-filter/runde-2.png), gleich wie Web 08p-chat-filter.js:
/// Filterknopf rechts neben den Kapseln mit „Alle Chats“, „Favoriten“ und den Freundesgruppen („Enge Freunde“ zuerst).
/// Favoriten hängen nur am Chat (`chcfg.fav`), Freundesgruppen/Enge Freunde an der Person (`users/{ich}/fgroups`, „enge“ = feste ID).
public enum ChatFilterListe: Hashable, Sendable {
    case keine
    case favoriten
    case gruppe(String)

    /// Feste ID und Name der Freundesgruppe „Enge Freunde“
    public static let engeID = "enge"
    public static let engeName = "Enge Freunde"

    /// Passt der Chat zur gewählten Liste? Freundesgruppen zeigen nur Zweier-Chats mit Mitgliedern.
    public func passt(_ c: Chat, ich: String, favorit: Bool, mitglieder: (String) -> Set<String>) -> Bool {
        switch self {
        case .keine: return true
        case .favoriten: return favorit
        case .gruppe(let g):
            if c.gruppe { return false }
            return mitglieder(g).contains(c.partner(ich: ich))
        }
    }

    /// Gruppen-IDs in Anzeigereihenfolge: „Enge Freunde“ immer zuerst (auch ohne Dokument), dann nach Name
    public static func reihenfolge(_ gruppen: [(id: String, name: String)]) -> [(id: String, name: String)] {
        var g = gruppen.filter { $0.id != engeID }
            .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        g.insert((id: engeID, name: engeName), at: 0)
        return g
    }
}

public extension ChatEinstellen {
    /// Favorit an/aus (`fav`; nil = Eintrag entfernen)
    static func favorit(_ an: Bool) -> [String: Any?] { an ? ["fav": true] : ["fav": nil] }
}
