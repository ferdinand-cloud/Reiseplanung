import Foundation

/// Flughäfen aus OurAirports (gemeinfrei, `airports.json` der Web-App: [Code, Name, Stadt, Land, Breite, Länge, Größe 3/2/1])
public enum Flughaefen {
    public static let adresse = "https://ferdinand-cloud.github.io/Reiseplanung/airports.json"

    /// Suche wie `apFind`: Code genau, Stadt genau/Anfang, Name Anfang/enthält; größere Flughäfen zuerst; höchstens 6
    public static func finden(_ frage: String, in liste: [JSONWert]) -> [JSONWert] {
        let q = Gemerkt.norm(frage).trimmingCharacters(in: .whitespaces)
        guard q.count >= 2 else { return [] }
        let gross = q.uppercased()
        var treffer: [(Double, Int, JSONWert)] = []
        for (i, r) in liste.enumerated() {
            guard let z = r.liste, z.count >= 7 else { continue }
            let code = z[0].text ?? "", ci = Gemerkt.norm(z[2].text ?? ""), nm = Gemerkt.norm(z[1].text ?? "")
            var sc = 0.0
            if code == gross { sc = 100 }
            else if ci == q { sc = 60 }
            else if ci.hasPrefix(q) { sc = 40 }
            else if nm.hasPrefix(q) { sc = 35 }
            else if nm.contains(q) || ci.contains(q) { sc = 15 }
            if sc > 0 { treffer.append((sc + (z[6].zahl ?? 0) * 3, i, r)) }
        }
        return treffer.sorted { $0.0 != $1.0 ? $0.0 > $1.0 : $0.1 < $1.1 }.prefix(6).compactMap { objekt($0.2) }
    }

    /// Zeile → gespeicherter Flughafen `{c, n, ci, cc, la, lo}` (`apObj`)
    public static func objekt(_ r: JSONWert) -> JSONWert? {
        guard let z = r.liste, z.count >= 6, let c = z[0].text, let la = z[4].zahl, let lo = z[5].zahl else { return nil }
        return .objekt(["c": .text(c), "n": .text(z[1].text ?? c), "ci": .text(z[2].text ?? ""), "cc": .text(z[3].text ?? ""),
                        "la": .zahl(la), "lo": .zahl(lo)])
    }
}

/// Ein Flug im Formular (`flFormBlk`), daraus der gespeicherte Eintrag (`flFromDraft`)
public struct FlugEntwurf: Sendable, Equatable {
    public var id: String
    public var von: JSONWert?
    public var nach: JSONWert?
    public var abTag = ""
    public var abZeit = ""
    public var anTag = ""
    public var anZeit = ""
    public var nummer = ""
    public var buchung = ""
    public var sitz = ""

    public init(id: String, von: JSONWert? = nil, nach: JSONWert? = nil, abTag: String = "") {
        self.id = id; self.von = von; self.nach = nach; self.abTag = abTag
    }

    /// Bestehender Flug mit seinen privaten Buchungsdaten (`flB`)
    public init(flug f: Flug, buchung b: JSONWert?) {
        id = f.id; von = f.roh["a"]; nach = f.roh["b"]
        abTag = f.abTag; abZeit = f.abZeit; anTag = f.anTag; anZeit = f.anZeit; nummer = f.nummer
        buchung = b?["bc"]?.text ?? ""; sitz = b?["seat"]?.text ?? ""
    }

    /// Gespeicherter Flug + Buchungsdaten, oder Fehlertext
    public func eintrag() -> Result<(flug: JSONWert, buchung: JSONWert?), FlugFehler> {
        guard let a = von, let b = nach, a["c"]?.text != nil, b["c"]?.text != nil else { return .failure(.init("Bitte Abflug- und Zielflughafen wählen.")) }
        if a["c"]?.text == b["c"]?.text { return .failure(.init("Abflug- und Zielflughafen sind gleich.")) }
        guard Tag.datum(abTag) != nil else { return .failure(.init("Bitte das Abflugdatum eintragen.")) }
        var ad = Tag.datum(anTag) != nil ? anTag : abTag
        if ad < abTag { return .failure(.init("Die Ankunft liegt vor dem Abflug.")) }
        if Tag.datum(anTag) == nil, !abZeit.isEmpty, !anZeit.isEmpty, anZeit < abZeit { ad = Datum.plus(abTag, 1) }
        var o: [String: JSONWert] = ["id": .text(id), "a": a, "b": b, "dd": .text(abTag), "ad": .text(ad)]
        if !abZeit.isEmpty { o["dt"] = .text(abZeit) }
        if !anZeit.isEmpty { o["at"] = .text(anZeit) }
        let no = String(nummer.uppercased().split(whereSeparator: \.isWhitespace).joined(separator: " ").prefix(10))
        if !no.isEmpty { o["no"] = .text(no) }
        let bc = String(buchung.uppercased().trimmingCharacters(in: .whitespaces).prefix(12))
        let se = String(sitz.uppercased().trimmingCharacters(in: .whitespaces).prefix(8))
        var bk: [String: JSONWert] = [:]
        if !bc.isEmpty { bk["bc"] = .text(bc) }
        if !se.isEmpty { bk["seat"] = .text(se) }
        return .success((.objekt(o), bk.isEmpty ? nil : .objekt(bk)))
    }
}

public struct FlugFehler: Error, Equatable, Sendable {
    public let text: String
    init(_ t: String) { text = t }
}

extension ReiseBearbeiten {
    /// Flug speichern (neu oder ersetzen), sortiert nach Abflug (`flSort`); Buchungsdaten privat in `flB`
    static func flugSpeichern(_ o: inout O, _ f: JSONWert, _ bk: JSONWert?) {
        guard let id = f["id"]?.text, !id.isEmpty else { return }
        var l = (o["flights"]?.liste ?? []).filter { $0["id"]?.text != id }
        l.append(f)
        l.sort { (($0["dd"]?.text ?? "") + ($0["dt"]?.text ?? "")) < (($1["dd"]?.text ?? "") + ($1["dt"]?.text ?? "")) }
        o["flights"] = .liste(l)
        var b = o["flB"]?.objekt ?? [:]
        b[id] = bk
        o["flB"] = b.isEmpty ? nil : .objekt(b)
    }

    static func flugLoeschen(_ o: inout O, _ id: String) {
        o["flights"] = .liste((o["flights"]?.liste ?? []).filter { $0["id"]?.text != id })
        var b = o["flB"]?.objekt ?? [:]
        b[id] = nil
        o["flB"] = b.isEmpty ? nil : .objekt(b)
    }
}

public extension Reise {
    /// Private Buchungsdaten eines Flugs (`flBk`)
    func flugBuchung(_ id: String) -> JSONWert? { roh["flB"]?[id] }
}
