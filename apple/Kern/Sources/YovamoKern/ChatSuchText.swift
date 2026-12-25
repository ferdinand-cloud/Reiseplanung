import Foundation

/// Suche in Nachrichten (Übersicht und Chat) wie Web `chsText`: Wörter, Abstimmung, Ort, Foto, Tag, PDF, Kontakt, Reise
/// (die letzten drei seit 25.12.2026, Messenger-Punkt 27).
public enum ChatSuchText {
    public static func text(_ m: ChatNachricht) -> String {
        if m.system != nil || m.geloescht { return "" }
        var t = [m.text]
        if let u = m.umfrage { t.append(u.frage); t.append(u.antworten.map(\.text).joined(separator: " ")) }
        if let o = m.ort { t.append(o.name) }
        if let f = m.foto { t.append(f.name) }
        if let d = m.tag { t.append(d.stopps.map(\.name).joined(separator: " ")) }
        if let d = m.dokument { t.append(d.name) }
        if let k = m.kontakt { t.append(k.name) }
        if let r = m.reise { t.append(r.name) }
        return t.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    public static func falten(_ s: String) -> String {
        s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE"))
    }

    /// Kennungen der Treffer, neueste zuerst (`nachrichten` aufsteigend nach Zeit)
    public static func finden(_ q: String, in nachrichten: [ChatNachricht]) -> [String] {
        let f = falten(q.trimmingCharacters(in: .whitespaces))
        guard !f.isEmpty else { return [] }
        return nachrichten.reversed().filter { falten(text($0)).contains(f) }.map(\.id)
    }

    /// Eintrag für die Suche in der Übersicht: schon gefaltet, ohne Bilder, damit alle Chats zusammen klein bleiben
    public struct Eintrag: Sendable, Equatable, Identifiable {
        public let id: String, cid: String, von: String, at: Int64, text: String
        let gefaltet: String
        public init?(_ m: ChatNachricht, cid: String) {
            let t = ChatSuchText.text(m)
            guard !t.isEmpty else { return nil }
            id = m.id; self.cid = cid; von = m.von; at = m.at; text = t; gefaltet = falten(t)
        }
    }

    /// Treffer in allen Chats, neueste zuerst, höchstens `hoechstens`. `erlaubt`: nicht ausgeblendet, Chat in der Liste
    public static func treffer(_ q: String, in alle: [Eintrag], hoechstens: Int = 80, erlaubt: (Eintrag) -> Bool) -> [Eintrag] {
        let f = falten(q.trimmingCharacters(in: .whitespaces))
        guard !f.isEmpty else { return [] }
        return Array(alle.filter { $0.gefaltet.contains(f) && erlaubt($0) }.sorted { $0.at > $1.at }.prefix(hoechstens))
    }
}
