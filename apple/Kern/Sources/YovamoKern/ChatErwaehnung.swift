import Foundation

/// @-Erwähnung in Gruppen wie Web `08t-chat-erwaehnen.js` (Ferdinand 25.12.2026, Messenger-Punkt 8).
/// Beim Senden zählt nur der Text: Steht „@Name“ eines Mitglieds darin (auch von Hand getippt), bekommt die Nachricht `mn` = {uid: Name}
/// und das Chat-Dokument `mnt.{uid}` = Zeitpunkt.
public enum ChatErwaehnung {
    public static let hoechstens = 32

    public struct Person: Sendable, Hashable, Identifiable {
        public let uid: String
        public let name: String
        public var id: String { uid }
        public init(uid: String, name: String) {
            self.uid = uid
            self.name = name.hasPrefix("@") ? String(name.dropFirst()) : name
        }
    }

    /// Buchstabe, Ziffer oder _: davor bzw. danach ist „@Name“ Teil eines Worts (E-Mail, längerer Name)
    static func wort(_ c: Character?) -> Bool {
        guard let c, let u = c.unicodeScalars.first else { return false }
        return c == "_" || ("0"..."9").contains(c) || ("a"..."z").contains(c) || ("A"..."Z").contains(c) || (0xC0...0x24F).contains(u.value)
    }

    /// Welche Personen nennt der Text? Längste Namen zuerst („@Anna Lena“ ist nicht „@Anna“); Wert = Name, wie er im Text steht
    public static func finden(_ text: String, leute: [Person]) -> [String: String] {
        guard text.contains("@") else { return [:] }
        var t = Array(text), out: [String: String] = [:]
        let klein = { (c: Character) in String(c).lowercased() }
        for p in leute.filter({ !$0.name.isEmpty }).sorted(by: { $0.name.count != $1.name.count ? $0.name.count > $1.name.count : $0.uid < $1.uid }) {
            let s = Array("@" + p.name).map(klein)
            var i = 0
            while i + s.count <= t.count {
                guard t[i] == "@", !wort(i > 0 ? t[i - 1] : nil), !wort(i + s.count < t.count ? t[i + s.count] : nil),
                      (0..<s.count).allSatisfy({ klein(t[i + $0]) == s[$0] }) else { i += 1; continue }
                if out[p.uid] == nil, out.count < hoechstens { out[p.uid] = String(t[(i + 1)..<(i + s.count)]) }
                for k in i..<(i + s.count) { t[k] = " " }
                i += s.count
            }
        }
        return out
    }

    /// Stellen im Text zum Hervorheben
    public static func stellen(_ text: String, namen: [String]) -> [Range<String.Index>] {
        let L = Set(namen.filter { !$0.isEmpty }).map { "@" + $0 }.sorted { $0.count != $1.count ? $0.count > $1.count : $0 < $1 }
        guard !L.isEmpty else { return [] }
        var out: [Range<String.Index>] = [], ab = text.startIndex
        while let i = text[ab...].firstIndex(of: "@") {
            if let s = L.first(where: { text[i...].hasPrefix($0) }) {
                let e = text.index(i, offsetBy: s.count)
                out.append(i..<e); ab = e
            } else { ab = text.index(after: i) }
        }
        return out
    }

    /// Angefangene Erwähnung an der Schreibstelle: „@“ am Wortanfang und höchstens 30 Zeichen ohne Leerzeichen dahinter
    public struct Offen: Sendable, Equatable {
        /// Zeichen-Positionen von „@“ und Schreibstelle
        public let von: Int
        public let bis: Int
        public let suche: String
    }

    /// Die Schreibstelle ergibt sich aus dem Unterschied der beiden Texte (SwiftUI meldet sie nicht)
    public static func offen(vorher: String, jetzt: String) -> Offen? {
        guard jetzt.contains("@") else { return nil }
        let a = Array(vorher), b = Array(jetzt)
        var vorn = 0
        while vorn < min(a.count, b.count), a[vorn] == b[vorn] { vorn += 1 }
        var hinten = 0
        while hinten < min(a.count, b.count) - vorn, a[a.count - 1 - hinten] == b[b.count - 1 - hinten] { hinten += 1 }
        let bis = b.count - hinten
        var i = bis - 1
        while i >= 0, bis - i <= 31 {
            if b[i] == "@" {
                guard i == 0 || b[i - 1].isWhitespace || b[i - 1] == "(" else { return nil }
                return Offen(von: i, bis: bis, suche: String(b[(i + 1)..<bis]))
            }
            if b[i].isWhitespace { return nil }
            i -= 1
        }
        return nil
    }

    /// Passende Personen: Name fängt so an zuerst, dann nach Alphabet (Akzente und Großschreibung egal)
    public static func treffer(_ suche: String, leute: [Person]) -> [Person] {
        func n(_ s: String) -> String { s.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "de_DE")) }
        let q = n(suche)
        return leute.compactMap { p -> (Person, Bool)? in
            let x = n(p.name)
            return q.isEmpty || x.hasPrefix(q) ? (p, true) : x.contains(q) ? (p, false) : nil
        }.sorted { $0.1 != $1.1 ? $0.1 : n($0.0.name) < n($1.0.name) }.map(\.0)
    }

    /// „@Name “ an die Stelle der angefangenen Erwähnung
    public static func einsetzen(_ text: String, _ o: Offen, _ p: Person) -> String {
        let t = Array(text)
        guard o.von >= 0, o.von <= o.bis, o.bis <= t.count else { return text }
        var rest = String(t[o.bis...])
        if rest.hasPrefix(" ") { rest.removeFirst() }
        return String(t[..<o.von]) + "@" + p.name + " " + rest
    }

    /// Wurde ich in der letzten Nachricht erwähnt? (Hinweis auch bei stummer Gruppe)
    public static func neu(_ c: Chat, ich: String) -> Bool {
        guard c.gruppe, let l = c.letzte, l.at > 0 else { return false }
        return c.erwaehnt[ich] == l.at
    }

    /// Ungelesene Erwähnung: „@“ in der Übersicht, bis ich gelesen habe
    public static func ungelesen(_ c: Chat, ich: String, gelesenBis: Int64) -> Bool { c.gruppe && (c.erwaehnt[ich] ?? 0) > gelesenBis }
}
