import Foundation

/// Löschen im Chat wie Web `08m-chat-auswahl.js` (Ferdinand 19.12.2026, Bilder IMG_3528/3529):
/// Auswahl mit Kreisen, Rückfrage von unten „Für alle löschen“ (nur eigene) · „Für mich löschen“.
/// Für alle = die Nachricht wird zu `{from, at, del:true}` (DATENMODELL), Dateien in Storage löscht der Absender mit.
public enum ChatLoeschen {
    /// wählbar: echte Nachrichten (keine Systemzeilen)
    public static func waehlbar(_ m: ChatNachricht) -> Bool { m.system == nil }

    /// Wofür die Auswahl läuft (Web `CHSEL.art`): Halten › Löschen (IMG_3580), Halten › Weiterleiten (IMG_3579, 20.12.2026),
    /// ⋯ › Nachrichten auswählen (beides)
    public enum Art: Sendable { case loeschen, weiterleiten, alle }

    /// wählbar je Art: beim Weiterleiten nur, was sich weiterleiten lässt (Text, Ort, Foto/Album; keine gelöschten,
    /// Sprachnachrichten, Abstimmungen)
    public static func waehlbar(_ m: ChatNachricht, art: Art) -> Bool {
        guard waehlbar(m) else { return false }
        return art != .weiterleiten || weiterleitbar(m)
    }

    public static func weiterleitbar(_ m: ChatNachricht) -> Bool {
        !m.geloescht && m.einmal == nil && (!m.album.isEmpty || m.dokument != nil || ChatTeilen.weiterleitung(m) != nil)
    }

    /// Gewählte in Chat-Reihenfolge (so werden sie weitergeleitet)
    public static func inReihenfolge(_ alle: [ChatNachricht], _ ids: Set<String>, art: Art) -> [ChatNachricht] {
        alle.filter { ids.contains($0.id) && waehlbar($0, art: art) }
    }

    /// Text fürs Teilen-Blatt: je Nachricht Text und Ortsname, Absätze dazwischen
    public static func teilenText(_ ms: [ChatNachricht]) -> String {
        ms.map { m in [m.text, m.ort?.name ?? m.foto?.name ?? ""].filter { !$0.isEmpty }.joined(separator: "\n") }
            .filter { !$0.isEmpty }.joined(separator: "\n\n")
    }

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

    /// höchstens so viele Einträge in `gel` (Web GELMAX)
    public static let gelMax = 200

    /// Felder am Chat zu „für alle gelöscht“ (Web `chGelSet`): So erfahren alle Geräte davon, auch wenn die Nachricht älter ist als die
    /// 100 geladenen. nil = Eintrag entfernen (die ältesten über `gelMax`)
    public static func gelFelder(_ ids: [String], bisher: [String: Int64], at: Int64) -> [String: Int64?] {
        var g = bisher, o: [String: Int64?] = [:]
        for id in ids { g[id] = at; o["gel." + id] = .some(at) }
        for (id, _) in g.sorted(by: { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }).dropFirst(gelMax) { o["gel." + id] = .some(nil) }
        return o
    }

    /// Dateien der Nachricht in Storage (Fotos im neuen Format, Sprachnachricht, PDF)
    public static func dateien(_ m: ChatNachricht, cid: String) -> [String] {
        var p = m.album.filter(\.imSpeicher).map { "chats/\(cid)/img/\($0.id)" }
        if let v = m.sprache, v.imSpeicher { p.append("chats/\(cid)/vo/\(v.id)") }
        if let d = m.dokument { p.append("chats/\(cid)/docs/\(d.id)") }
        if let e = m.einmal { p.append(ChatEinmal.pfad(cid: cid, id: e.id)) }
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
