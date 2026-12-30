import Foundation

/// Ereignis im Chat-Dokument (`ev`, Web 08c-chat-hinweis.js chEvSend/chEvSeen): Reaktion (`rx`) oder Stimme (`pv`) auf eine
/// Nachricht. Reaktionen ändern nur die Nachricht (`msgs/{mid}.rx`), die Geräte beobachten aber nur die Chat-Dokumente – darum
/// schreibt die reagierende Person zusätzlich `ev = {k, from, to (Verfasser/in), at, mid, e (Emoji) | t (Ausschnitt/Frage), o (Antworten)}`.
/// Nur „to“ bekommt den Hinweis in der App (Fehlerprotokoll 18.12.2026: iPhone schrieb und las `ev` nicht).
public struct ChatEreignis: Sendable, Hashable {
    public enum Art: String, Sendable { case reaktion = "rx", stimme = "pv" }
    public let art: Art
    public let von: String
    public let an: String
    public let at: Int64
    public let nachricht: String
    public let emoji: String
    public let ausschnitt: String
    public let antworten: String

    public init?(_ v: Any?) {
        guard let d = v as? [String: Any], let a = Art(rawValue: ChatFeld.text(d["k"])) else { return nil }
        art = a
        von = ChatFeld.text(d["from"])
        an = ChatFeld.text(d["to"])
        at = ChatFeld.ms(d["at"])
        nachricht = ChatFeld.text(d["mid"])
        emoji = ChatFeld.text(d["e"])
        ausschnitt = ChatFeld.text(d["t"])
        antworten = ChatFeld.text(d["o"])
        if von.isEmpty || an.isEmpty || at <= 0 { return nil }
    }

    /// Soll ich dafür einen Hinweis bekommen? (an mich, nicht von mir)
    public func fuerMich(_ ich: String) -> Bool { !ich.isEmpty && an == ich && von != ich }

    /// Hinweistext wie `cbnText` in der Web-App
    public var text: String {
        switch art {
        case .reaktion: return "hat mit \(emoji) auf „\(ausschnitt.isEmpty ? "deine Nachricht" : ausschnitt)“ reagiert"
        case .stimme: return "hat in „\(ausschnitt.isEmpty ? "Abstimmung" : ausschnitt)“ abgestimmt" + (antworten.isEmpty ? "" : ": \(antworten)")
        }
    }

    /// Ausschnitt einer Nachricht für `t` (`chEvSnip`): Text, Frage, „Foto“, Ortsname, „Sprachnachricht“, höchstens 80 Zeichen
    public static func ausschnitt(_ m: ChatNachricht) -> String {
        var t = m.text
        if t.isEmpty, let u = m.umfrage { t = u.frage }
        if t.isEmpty, m.foto != nil || m.bild != nil || !m.album.isEmpty { t = "Foto" }
        if t.isEmpty, let o = m.ort { t = o.name.isEmpty ? "Ort" : o.name }
        if t.isEmpty, m.sprache != nil { t = "Sprachnachricht" }
        let eine = t.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
        return String(eine.prefix(80))
    }

    /// Felder für `chats/{cid}.ev` beim Reagieren (nur wenn die Nachricht von jemand anderem ist und eine Reaktion gesetzt wird)
    public static func reaktion(auf m: ChatNachricht, emoji: String, ich: String, at: Int64) -> [String: Any]? {
        guard !emoji.isEmpty, !m.von.isEmpty, m.von != ich, !ich.isEmpty else { return nil }
        return ["k": Art.reaktion.rawValue, "from": ich, "to": m.von, "at": at, "mid": m.id, "e": emoji, "t": ausschnitt(m)]
    }

    /// Felder für `chats/{cid}.ev` beim Abstimmen (wie Web `chVote`): nur mit gesetzter Stimme und an die Person, die gefragt hat
    public static func stimme(zu m: ChatNachricht, antworten: [String], ich: String, at: Int64) -> [String: Any]? {
        guard let u = m.umfrage, !antworten.isEmpty, !m.von.isEmpty, m.von != ich, !ich.isEmpty else { return nil }
        let namen = u.antworten.filter { antworten.contains($0.schluessel) }.map(\.text).filter { !$0.isEmpty }.joined(separator: ", ")
        return ["k": Art.stimme.rawValue, "from": ich, "to": m.von, "at": at, "mid": m.id,
                "t": String(u.frage.prefix(80)), "o": String(namen.prefix(80))]
    }
}
