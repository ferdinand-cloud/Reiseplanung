import Foundation

/// Löschen im Chat wie Web `08m-chat-auswahl.js` (Ferdinand 19.12.2026, Bilder IMG_3528/3529):
/// Auswahl mit Kreisen, Rückfrage von unten „Für alle löschen“ (nur eigene) · „Für mich löschen“.
/// Für alle = die Nachricht wird zu `{from, at, del:true}` (DATENMODELL), Dateien in Storage löscht der Absender mit.
public enum ChatLoeschen {
    /// wählbar: echte Nachrichten (keine Systemzeilen)
    public static func waehlbar(_ m: ChatNachricht) -> Bool { m.system == nil }

    /// „Für alle löschen“ nur, wenn alle gewählten eigene, noch nicht gelöschte Nachrichten sind (und der Chat schreibbar ist)
    public static func fuerAlleMoeglich(_ auswahl: [ChatNachricht], ich: String, kannSchreiben: Bool = true) -> Bool {
        kannSchreiben && !auswahl.isEmpty && auswahl.allSatisfy { $0.von == ich && !$0.geloescht && $0.system == nil }
    }

    /// Titel der Rückfrage
    public static func titel(_ anzahl: Int) -> String {
        anzahl == 1 ? "Nachricht löschen?" : "\(anzahl) Nachrichten löschen?"
    }

    /// „N ausgewählt“ in der Leiste unten
    public static func leiste(_ anzahl: Int) -> String { "\(anzahl) ausgewählt" }

    /// Inhalt, der die Nachricht ersetzt (setData ohne merge)
    public static func hinweis(_ m: ChatNachricht) -> [String: Any] { ["from": m.von, "at": m.at, "del": true] }

    /// Dateien der Nachricht in Storage (Fotos im neuen Format, Sprachnachricht, PDF)
    public static func dateien(_ m: ChatNachricht, cid: String) -> [String] {
        var p = m.album.filter(\.imSpeicher).map { "chats/\(cid)/img/\($0.id)" }
        if let v = m.sprache, v.imSpeicher { p.append("chats/\(cid)/vo/\(v.id)") }
        if let d = m.dokument { p.append("chats/\(cid)/docs/\(d.id)") }
        return p
    }

    /// Text in der Blase
    public static func blasenText(eigen: Bool) -> String {
        eigen ? "Du hast diese Nachricht gelöscht." : "Diese Nachricht wurde gelöscht."
    }

    /// War eine der Nachrichten die letzte des Chats: neue `last` für die Übersicht
    public static func letzte(_ geloescht: [ChatNachricht], chat: Chat, ich: String) -> [String: Any]? {
        guard let l = chat.letzte, l.von == ich, let m = geloescht.first(where: { $0.at == l.at && $0.von == ich }) else { return nil }
        return ["t": "Nachricht gelöscht", "from": ich, "at": m.at, "place": "", "ph": false]
    }
}
