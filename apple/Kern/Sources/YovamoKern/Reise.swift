import Foundation

/// Ganze Reise zum Anzeigen (nur lesen). Quelle: `json` aus `trips/{id}` bzw. `priv/data`.
/// Schlüssel laut docs/DATENMODELL.md; der vollständige Baum bleibt in `roh`.
public struct Reise: Sendable, Equatable {
    public let id: String
    public let roh: JSONWert

    public init(id: String, roh: JSONWert) {
        self.id = id
        self.roh = roh
    }

    public init(id: String, jsonText: String) throws {
        self.init(id: id, roh: try JSONWert(jsonText: jsonText))
    }

    public var name: String { roh["name"]?.text ?? "" }
    public var start: String { roh["start"]?.text ?? "" }
    public var ende: String { roh["end"]?.text ?? "" }

    /// Orte (`places`), nach ID
    public var orte: [String: Ort] {
        var r: [String: Ort] = [:]
        for (id, w) in roh["places"]?.objekt ?? [:] { r[id] = Ort(id: id, roh: w) }
        return r
    }

    /// Ziele der Reise (`orte[]`)
    public var ziele: [Ziel] { (roh["orte"]?.liste ?? []).map(Ziel.init) }

    /// Unterkünfte (`hotels[]`)
    public var unterkuenfte: [Unterkunft] { (roh["hotels"]?.liste ?? []).map(Unterkunft.init) }

    /// Tage von `start` bis `ende` (höchstens 60, wie `days()` der Web-App)
    public var tage: [Tag] {
        guard let a = Tag.datum(start), let b = Tag.datum(ende), a <= b else { return [] }
        var r: [Tag] = []
        var d = a
        var k = Tag.utc
        k.timeZone = TimeZone(identifier: "UTC")!
        while d <= b && r.count < 60 {
            r.append(Tag(schluessel: Tag.schluessel(d), nummer: r.count + 1))
            guard let n = k.date(byAdding: .day, value: 1, to: d) else { break }
            d = n
        }
        return r
    }

    /// Stopps eines Tages in Reihenfolge (`order[Tag]`), nur vorhandene Orte, ohne Platzhalter-Alternativen
    public func stopps(_ tag: String) -> [Ort] {
        let alle = orte
        return (roh["order"]?[tag]?.textListe ?? []).compactMap { alle[$0] }
    }

    public func erledigt(_ ortId: String) -> Bool { roh["done"]?[ortId]?.istWahr ?? false }
    public func uhrzeit(_ ortId: String) -> String? { roh["times"]?[ortId]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    public func notiz(_ ortId: String) -> String? { roh["notes"]?[ortId]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    public func fotos(_ ortId: String) -> [String] { roh["photos"]?[ortId]?.textListe ?? [] }
    public func tagebuch(_ tag: String) -> String? { roh["journal"]?[tag]?["text"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    public func istHighlightTag(_ tag: String) -> Bool { roh["journal"]?[tag]?["hl"]?.istWahr ?? false }
}

public struct Ort: Sendable, Equatable, Identifiable {
    public let id: String
    public let roh: JSONWert
    public var name: String { roh["n"]?.text ?? "" }
    public var breite: Double? { roh["la"]?.alsBreite }
    public var laenge: Double? { roh["lo"]?.alsLaenge }
    public var kategorie: String { roh["c"]?.text ?? "" }
    public var adresse: String? { roh["addr"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    /// Herkunft: `photo` Fotospot, `slot` Platzhalter, `own`/`spot` …
    public var art: String? { roh["k"]?.text }
    public var istPlatzhalter: Bool { art == "slot" }
    /// Unterort von (`of`)
    public var unterortVon: String? { roh["of"]?.text }
    public var hatLage: Bool { breite != nil && laenge != nil }

    /// Ort, der noch nicht in der Reise steht (z. B. Suchtreffer vor dem Einplanen, Web PLANCTX.poi)
    public init(id: String, roh: JSONWert) {
        self.id = id
        self.roh = roh
    }
}

public struct Ziel: Sendable, Equatable {
    public let roh: JSONWert
    public var name: String { roh["n"]?.text ?? "" }
    public var von: String { roh["from"]?.text ?? "" }
    public var bis: String { roh["to"]?.text ?? "" }
    public var breite: Double? { roh["la"]?.alsBreite }
    public var laenge: Double? { roh["lo"]?.alsLaenge }
}

public struct Unterkunft: Sendable, Equatable {
    public let roh: JSONWert
    public var name: String { roh["n"]?.text ?? "" }
    public var von: String { roh["from"]?.text ?? "" }
    public var bis: String { roh["to"]?.text ?? "" }
    public var breite: Double? { roh["la"]?.alsBreite }
    public var laenge: Double? { roh["lo"]?.alsLaenge }
}

public struct Tag: Sendable, Equatable, Identifiable, Hashable {
    public let schluessel: String
    public let nummer: Int
    public var id: String { schluessel }

    static let utc: Calendar = {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "UTC")!
        return k
    }()

    static func datum(_ s: String) -> Date? {
        guard ReiseKopf.istDatum(s) else { return nil }
        let t = s.split(separator: "-").compactMap { Int($0) }
        guard t.count == 3 else { return nil }
        return utc.date(from: DateComponents(year: t[0], month: t[1], day: t[2]))
    }

    static func schluessel(_ d: Date) -> String {
        let t = utc.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", t.year ?? 0, t.month ?? 0, t.day ?? 0)
    }

    public var datum: Date? { Tag.datum(schluessel) }
}
