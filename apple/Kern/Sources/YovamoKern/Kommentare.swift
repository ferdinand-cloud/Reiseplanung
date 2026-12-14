import Foundation

/// Kommentar an einem Ort `trips/{reise}/comments|pcomments/{id}` (Web `06-kommentare-entdecken.js`, `18-aktionen.js` cmForm).
/// `pid` = Ort-ID; Sonderformen `ph:{foto}` (Foto), `lk:{foto}` (Gefällt mir), `lc:{kommentar}` (Herz) sind keine Kommentare.
public struct Kommentar: Identifiable, Sendable, Hashable {
    public let id: String
    public let ort: String
    public let text: String
    public let von: String
    public let at: Int64
    public let erwaehnt: [String]
    public let antwortAuf: String
    public let antwortAn: String
    public let privat: Bool
    /// „Auch für Freunde“ (`share`): true/false gewählt, nil = noch nicht entschieden
    public let teilen: Bool?

    public init(id: String, felder d: [String: Any], privat: Bool) {
        self.id = id
        ort = ChatFeld.text(d["pid"])
        text = ChatFeld.text(d["text"])
        von = ChatFeld.text(d["by"])
        at = ChatFeld.ms(d["at"])
        erwaehnt = ChatFeld.texte(d["mentions"])
        antwortAuf = ChatFeld.text(d["replyTo"])
        antwortAn = ChatFeld.text(d["replyToUid"])
        self.privat = privat
        teilen = d["share"] as? Bool
    }

    /// echter Kommentar (kein Like/Herz/Foto-Kommentar)
    public var istText: Bool { !ort.hasPrefix("lk:") && !ort.hasPrefix("lc:") && !text.isEmpty }
}

public enum KommentarLogik {
    public static let textMax = 1000

    /// @Name-Token (2–20 Zeichen A-Za-z0-9._-) wie mentionUids; Namen ohne Groß/klein
    public static func erwaehnungen(_ text: String, personen: [String: String]) -> [String] {
        guard let re = try? NSRegularExpression(pattern: "@([A-Za-z0-9._-]{2,20})") else { return [] }
        var aus: [String] = []
        for m in re.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
            guard let r = Range(m.range(at: 1), in: text) else { continue }
            let n = text[r].lowercased()
            for (u, name) in personen where name.lowercased() == n && !aus.contains(u) { aus.append(u) }
        }
        return aus
    }

    /// Dokument beim Schreiben (cmForm). Antwort nur, wenn der Text das @Name der Person noch enthält.
    public static func felder(ort: String, text: String, ich: String, email: String, at: Int64, personen: [String: String],
                              antwort: (id: String, uid: String, name: String)? = nil) -> [String: Any]? {
        let t = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(textMax))
        guard !t.isEmpty, !ort.isEmpty else { return nil }
        var d: [String: Any] = ["pid": ort, "text": t, "by": ich, "email": email, "at": at,
                                "mentions": erwaehnungen(t, personen: personen)]
        if let a = antwort, t.contains("@" + a.name) {
            d["replyTo"] = a.id
            d["replyToUid"] = a.uid
        }
        return d
    }

    /// Faden: oberste Kommentare in Zeitfolge, Antworten darunter (Antwort auf Antwort hängt am obersten)
    public static func faden(_ L: [Kommentar]) -> [(Kommentar, [Kommentar])] {
        let s = L.filter(\.istText).sorted { $0.at < $1.at }
        let ids = Dictionary(s.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
        func wurzel(_ k: Kommentar) -> String {
            var k = k
            var n = 0
            while !k.antwortAuf.isEmpty, let p = ids[k.antwortAuf], n < 20 { k = p; n += 1 }
            return k.id
        }
        var kinder: [String: [Kommentar]] = [:]
        var oben: [Kommentar] = []
        for k in s {
            let w = wurzel(k)
            if w == k.id { oben.append(k) } else { kinder[w, default: []].append(k) }
        }
        return oben.map { ($0, kinder[$0.id] ?? []) }
    }

    /// Mögliche Erwähnungen beim Tippen: Wort nach dem letzten „@“
    public static func erwaehnungsAnfang(_ text: String) -> String? {
        guard let i = text.lastIndex(of: "@") else { return nil }
        let rest = text[text.index(after: i)...]
        if rest.contains(" ") || rest.contains("\n") { return nil }
        if i > text.startIndex, let v = text[..<i].last, !v.isWhitespace { return nil }
        return String(rest)
    }
}
