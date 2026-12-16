import Foundation

/// „Zuletzt gesucht“ der Kartensuche (Web 10-karte.js `srHist`/`srHistAdd`, Gerätespeicher `rp-sr-hist`):
/// höchstens 5 Einträge, neuester zuerst, derselbe Ort nur einmal. Gleiche Felder wie die Web-App.
public enum SuchVerlauf {
    public struct Eintrag: Codable, Equatable, Sendable {
        /// "place" = Ort der Reise (id), sonst gefundener Ort (poi/adr)
        public var kind: String
        public var id: String?
        public var n: String
        public var sub: String?
        public var la: Double?
        public var lo: Double?
        public var c: String?
        public var addr: String?

        public init(kind: String, id: String? = nil, n: String, sub: String? = nil, la: Double? = nil, lo: Double? = nil, c: String? = nil, addr: String? = nil) {
            self.kind = kind; self.id = id; self.n = n; self.sub = sub; self.la = la; self.lo = lo; self.c = c; self.addr = addr
        }

        /// Web `k(x)`: Ort der Reise über die ID, sonst Name (klein, ohne Akzente) + Lage
        public var schluessel: String {
            if kind == "place" { return "p:" + (id ?? "") }
            let name = n.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).trimmingCharacters(in: .whitespaces)
            return name + "@" + (la.map { String($0) } ?? "") + "," + (lo.map { String($0) } ?? "")
        }
    }

    public static let hoechstens = 5

    /// Web `srHistAdd`: neu vorne, alte Fassung desselben Orts weg, höchstens 5
    public static func hinzu(_ e: Eintrag, zu liste: [Eintrag]) -> [Eintrag] {
        guard !e.n.isEmpty else { return liste }
        return Array(([e] + liste.filter { $0.schluessel != e.schluessel }).prefix(hoechstens))
    }

    /// Web `srHist`: nur mit Namen, Orte der Reise nur, solange es sie gibt
    public static func sichtbar(_ liste: [Eintrag], gibtOrt: (String) -> Bool) -> [Eintrag] {
        Array(liste.filter { !$0.n.isEmpty && ($0.kind != "place" || gibtOrt($0.id ?? "")) }.prefix(hoechstens))
    }

    public static func lesen(_ d: Data?) -> [Eintrag] {
        guard let d, let l = try? JSONDecoder().decode([Eintrag].self, from: d) else { return [] }
        return l
    }

    public static func daten(_ l: [Eintrag]) -> Data? { try? JSONEncoder().encode(l) }
}
