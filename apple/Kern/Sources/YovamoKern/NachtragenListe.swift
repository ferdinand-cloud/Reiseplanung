import Foundation

/// „Mehrere auf einmal“ nachtragen (Web 09i `rnParse`/`rnMulti`): eine Zeile je Reise, feste Regeln.
/// Erkannt werden Jahr (1950 bis heute), Jahreszeit und Monate; ein kurzer großgeschriebener Rest (höchstens drei Wörter,
/// kein „Roadtrip“/„Urlaub“ …) gilt als Ort. „Porto mit Anna“ → Porto. Ohne Jahr ist die Zeile erst nicht angehakt.
extension Nachtragen {
    public struct ListenZeile: Equatable, Sendable, Identifiable {
        public let id: Int
        public var name: String
        public var ort: String?
        public var jahr: Int?
        public var jahreszeit: String?
        public var monate: [Int]
        public var an: Bool

        /// Zeit der Reise (`pz`), nil ohne Angabe
        public var zeit: Zeit? {
            let z = Zeit(jahr: jahr, jahreszeit: jahreszeit, monate: monate)
            return z.gesetzt ? z : nil
        }
    }

    static let listenJahreszeiten = ["frühling": "fr", "frühjahr": "fr", "sommer": "so", "herbst": "he", "winter": "wi"]
    static let reiseWoerter: Set<String> = ["roadtrip", "trip", "reise", "urlaub", "ferien", "tour", "rundreise", "kurztrip",
                                            "wochenende", "städtetrip", "staedtetrip"]

    static func normal(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
    }

    /// Zeilen lesen (höchstens 50)
    public static func listeLesen(_ text: String, jahrJetzt: Int) -> [ListenZeile] {
        var mon: [String: Int] = ["sept": 9]
        for (i, m) in monate.enumerated() {
            mon[normal(m)] = i + 1
            mon[normal(String(m.prefix(3)))] = i + 1
        }
        let jz = Dictionary(uniqueKeysWithValues: listenJahreszeiten.map { (normal($0.key), $0.value) })
        let woerter = Set(reiseWoerter.map(normal))
        let zeilen = text.split(whereSeparator: \.isNewline).map { zeileOhneAufzaehlung(String($0)) }.filter { !$0.isEmpty }.prefix(50)
        return zeilen.enumerated().map { i, zeile in
            var r = ListenZeile(id: i, name: String(zeile.prefix(60)), ort: nil, jahr: nil, jahreszeit: nil, monate: [], an: true)
            var rest: [String] = []
            let getrennt = zeile.map { ",;()".contains($0) ? " " : String($0) }.joined()
            for w in getrennt.split(whereSeparator: \.isWhitespace).map(String.init) {
                var n = normal(w)
                while let l = n.last, l == "." || l == ":" { n.removeLast() }
                if n.count == 4, let y = Int(n), y >= 1950, y <= jahrJetzt { r.jahr = y; continue }
                if let s = jz[n] { r.jahreszeit = s; continue }
                if let m = mon[n] { r.monate.append(m); continue }
                rest.append(w)
            }
            var schnitt = rest.joined(separator: " ")
            if let b = schnitt.range(of: #"\s+(mit|und|bei|zu)\s+"#, options: [.regularExpression, .caseInsensitive]) {
                schnitt = String(schnitt[..<b.lowerBound])
            }
            if let v = schnitt.range(of: #"^(in|nach|im|auf|am)\s+"#, options: [.regularExpression, .caseInsensitive]) {
                schnitt.removeSubrange(v)
            }
            schnitt = schnitt.trimmingCharacters(in: .whitespaces)
            let wd = schnitt.split(separator: " ")
            let reiseWort = wd.contains { woerter.contains(normal(String($0))) }
            if !wd.isEmpty, wd.count <= 3, !reiseWort, let f = schnitt.first, f.isUppercase { r.ort = schnitt }
            if r.jahr == nil { r.an = false }
            if r.jahreszeit != nil && !r.monate.isEmpty { r.jahreszeit = nil }
            return r
        }
    }

    /// Aufzählungszeichen und Nummerierung („- “, „• “, „1. “, „2) “) am Zeilenanfang weg
    static func zeileOhneAufzaehlung(_ s: String) -> String {
        var t = s.trimmingCharacters(in: .whitespaces)
        if let r = t.range(of: #"^([\-•*–]+|\d{1,2}[.)])\s*"#, options: .regularExpression) { t.removeSubrange(r) }
        return t.trimmingCharacters(in: .whitespaces)
    }

    /// Reise-JSON für eine Zeile (wie `rnMulti` → `rnMake`): Name, ggf. der Ort als Ziel, ungefähre Zeit
    public static func reise(id: String, zeile z: ListenZeile, breite: Double? = nil, laenge: Double? = nil) -> JSONWert {
        let ziele = z.ort.map { [Ziel(name: String($0.prefix(60)), breite: breite, laenge: laenge)] } ?? []
        return reise(id: id, name: z.name, ziele: ziele, handZeit: z.zeit)
    }
}
