import Foundation

/// Links in Nachrichten antippen (Ferdinand 25.12.2026, Messenger-Punkt 1). Gleiche Regel wie Web `chLinkTxt`/`chLinkEnde` in 08-chat.js:
/// erkannt werden nur `http://`, `https://` und `www.` – nie bloße Namen wie „hotel.de“ oder E-Mail-Adressen.
public enum ChatVerweise {
    public struct Verweis: Equatable, Sendable {
        public let bereich: Range<String.Index>
        public let url: URL
    }

    /// Schnelltest, damit normale Texte beim Zeichnen nichts kosten
    static func moeglich(_ t: String) -> Bool {
        t.range(of: "://") != nil || t.range(of: "www.", options: .caseInsensitive) != nil
    }

    public static func finden(_ t: String) -> [Verweis] {
        guard moeglich(t) else { return [] }
        var aus: [Verweis] = []
        var ab = t.startIndex
        while ab < t.endIndex, let r = t.range(of: "(?:https?://|www\\.)[^\\s<>\"']+", options: [.regularExpression, .caseInsensitive], range: ab..<t.endIndex) {
            ab = r.upperBound
            if r.lowerBound > t.startIndex {
                let davor = t[t.index(before: r.lowerBound)]
                // mitten in einem Wort, einer Adresse oder einem Pfad
                if davor.isLetter || davor.isNumber || "_@./-".contains(davor) { continue }
            }
            let ende = ende(t, r)
            guard ende > r.lowerBound else { continue }
            let roh = String(t[r.lowerBound..<ende])
            let klein = roh.lowercased()
            let www = klein.hasPrefix("www.")
            let rest = roh.dropFirst(www ? 4 : (klein.hasPrefix("https://") ? 8 : 7))
            guard !rest.isEmpty else { continue }
            if www, !rest.dropFirst().contains(".") { continue }
            guard let u = URL(string: www ? "https://" + roh : roh) else { continue }
            aus.append(Verweis(bereich: r.lowerBound..<ende, url: u))
        }
        return aus
    }

    /// Satzzeichen am Ende gehören zum Satz, eine Klammer nur, wenn sie im Link nicht geöffnet wurde
    private static func ende(_ t: String, _ r: Range<String.Index>) -> String.Index {
        var e = r.upperBound
        while e > r.lowerBound {
            let vor = t.index(before: e), z = t[vor]
            if ".,;:!?*_“”„…".contains(z) { e = vor; continue }
            if z == ")" {
                let s = t[r.lowerBound..<e]
                if s.filter({ $0 == ")" }).count > s.filter({ $0 == "(" }).count { e = vor; continue }
            }
            break
        }
        return e
    }
}
