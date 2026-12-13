import Foundation

/// Beliebiger JSON-Wert. Die Reise wird so gelesen, dass **kein Schlüssel verloren geht**
/// (DATENMODELL.md: unbekannte Schlüssel unverändert mitschreiben). Typisierte Sichten
/// (`Reise`) lesen daraus, schreiben später zurück in denselben Baum.
public enum JSONWert: Sendable, Equatable, Hashable {
    case objekt([String: JSONWert])
    case liste([JSONWert])
    case text(String)
    case zahl(Double)
    case wahr(Bool)
    case null

    /// Liest per JSONSerialization, damit Zahlen (1) und Wahrheitswerte (true) sicher getrennt bleiben.
    public init(jsonText: String) throws {
        let objekt = try JSONSerialization.jsonObject(with: Data(jsonText.utf8), options: [.fragmentsAllowed])
        self = JSONWert(beliebig: objekt)
    }

    /// Aus Foundation-Werten (z. B. `DocumentSnapshot.data()` oder JSONSerialization)
    public init(beliebig wert: Any?) {
        switch wert {
        case .none, is NSNull: self = .null
        case let s as String: self = .text(s)
        case let n as NSNumber:
            self = CFGetTypeID(n) == CFBooleanGetTypeID() ? .wahr(n.boolValue) : .zahl(n.doubleValue)
        case let l as [Any]: self = .liste(l.map { JSONWert(beliebig: $0) })
        case let o as [String: Any]: self = .objekt(o.mapValues { JSONWert(beliebig: $0) })
        default: self = .null
        }
    }

    public func jsonText() throws -> String {
        let e = JSONEncoder()
        e.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        return String(decoding: try e.encode(self), as: UTF8.self)
    }

    public subscript(_ schluessel: String) -> JSONWert? {
        if case .objekt(let o) = self { return o[schluessel] }
        return nil
    }

    public var objekt: [String: JSONWert]? { if case .objekt(let o) = self { return o }; return nil }
    public var liste: [JSONWert]? { if case .liste(let l) = self { return l }; return nil }
    public var text: String? { if case .text(let s) = self { return s }; return nil }
    public var zahl: Double? {
        switch self {
        case .zahl(let d): return d
        case .text(let s): return Double(s)
        default: return nil
        }
    }
    /// Wahrheit wie in JavaScript (für 1/true/"x")
    public var istWahr: Bool {
        switch self {
        case .wahr(let b): return b
        case .zahl(let d): return d != 0
        case .text(let s): return !s.isEmpty
        case .null: return false
        case .objekt, .liste: return true
        }
    }
    public var textListe: [String] { liste?.compactMap(\.text) ?? [] }
}

extension JSONWert: Codable {
    public init(from decoder: Decoder) throws {
        let c = try decoder.singleValueContainer()
        if c.decodeNil() { self = .null }
        else if let b = try? c.decode(Bool.self) { self = .wahr(b) }
        else if let d = try? c.decode(Double.self) { self = .zahl(d) }
        else if let s = try? c.decode(String.self) { self = .text(s) }
        else if let l = try? c.decode([JSONWert].self) { self = .liste(l) }
        else { self = .objekt(try c.decode([String: JSONWert].self)) }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .objekt(let o): try c.encode(o)
        case .liste(let l): try c.encode(l)
        case .text(let s): try c.encode(s)
        case .zahl(let d):
            if d.rounded() == d && abs(d) < 9.0e15 { try c.encode(Int64(d)) } else { try c.encode(d) }
        case .wahr(let b): try c.encode(b)
        case .null: try c.encodeNil()
        }
    }
}
