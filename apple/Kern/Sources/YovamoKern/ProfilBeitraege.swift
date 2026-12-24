import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (neue Kern-Datei, apple/ZUSTAENDIGKEIT.md).

/// Ein veröffentlichter Ort: `recs/{uid}/items/{id}` (Freunde) oder `pub/{uid}_{…}` (alle), docs/DATENMODELL.md › Teilen und Entdecken
public struct Beitrag: Sendable, Equatable, Identifiable, Hashable {
    public let id: String
    /// uid der Person
    public let von: String
    public let roh: JSONWert

    public init(id: String, von: String, roh: JSONWert) {
        self.id = id
        self.von = (roh["by"]?.text).flatMap { $0.isEmpty ? nil : $0 } ?? von
        self.roh = roh
    }

    public var name: String { roh["n"]?.text ?? "" }
    public var kategorie: String { roh["c"]?.text ?? "" }
    public var reise: String { roh["trip"]?.text ?? "" }
    public var breite: Double? { roh["la"]?.zahl }
    public var laenge: Double? { roh["lo"]?.zahl }
    public var adresse: String? { roh["addr"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    public var notiz: String? { roh["note"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    /// Bewertung als Code (`rating`, siehe `Bewertung`)
    public var bewertung: Int? { roh["rating"]?.zahl.map { Int($0) } }
    public var highlight: Bool { roh["hl"]?.istWahr ?? false }
    /// Fotos als Base64-Bilder (höchstens 4)
    public var fotos: [String] { roh["photos"]?.textListe ?? [] }
    /// Zeitpunkt in ms
    public var um: Double { roh["at"]?.zahl ?? 0 }
    public var hatLage: Bool { breite != nil && laenge != nil }
    /// Beitrag eines Beispielkontos (`pub.demo`, tools/demo-konten)
    public var demo: Bool { (roh["demo"]?.zahl ?? 0) > 0 || (roh["demo"]?.istWahr ?? false) }
    /// Offizielle Empfehlung der App (`pub.off`, Konto @yovamo, tools/yovamo, 24.12.2026): zeigt „Offiziell · Stadt“
    public var offiziell: Bool { (roh["off"]?.zahl ?? 0) > 0 || (roh["off"]?.istWahr ?? false) }
    /// Urheber · Lizenz je Foto (`pub.cr`, nur Demo-Konten mit Wikimedia-Fotos), ohne Doppelte
    public var fotoNachweis: [String] { var g = Set<String>(); return (roh["cr"]?.textListe ?? []).filter { !$0.isEmpty && g.insert($0).inserted } }
}

/// Reise der Person = ihre veröffentlichten Orte mit demselben Reisenamen (`pfoTrips`)
public struct BeitragsReise: Sendable, Equatable, Identifiable {
    public let name: String
    public let beitraege: [Beitrag]
    public var id: String { name }
    public var zuletzt: Double { beitraege.map(\.um).max() ?? 0 }
    public var fotos: [String] { beitraege.flatMap(\.fotos) }
}

public enum Beitraege {
    /// Neueste zuerst (wie `done` in `pfoLoad`)
    public static func sortiert(_ l: [Beitrag]) -> [Beitrag] { l.sorted { $0.um > $1.um } }

    /// Nach Reisenamen gruppiert; Orte ohne Reisenamen als letzte Gruppe (Name leer = „Weitere Orte“)
    public static func reisen(_ l: [Beitrag]) -> [BeitragsReise] {
        var reihenfolge: [String] = []
        var gruppen: [String: [Beitrag]] = [:]
        for b in l {
            if gruppen[b.reise] == nil { reihenfolge.append(b.reise) }
            gruppen[b.reise, default: []].append(b)
        }
        let r = reihenfolge.map { BeitragsReise(name: $0, beitraege: gruppen[$0] ?? []) }
        return r.sorted { a, b in
            if a.name.isEmpty != b.name.isEmpty { return !a.name.isEmpty }
            return a.zuletzt > b.zuletzt
        }
    }

    /// Kategorien in der Reihenfolge der Liste, mit Anzahl
    public static func kategorien(_ l: [Beitrag]) -> [(String, Int)] {
        var z: [String: Int] = [:]
        var r: [String] = []
        for b in l where !b.kategorie.isEmpty {
            if z[b.kategorie] == nil { r.append(b.kategorie) }
            z[b.kategorie, default: 0] += 1
        }
        return r.map { ($0, z[$0] ?? 0) }
    }
}

/// Bewertungsskala wie `RATES` in der Web-App: Code → Name, Reihenfolge = Rang (Outstanding zuerst)
public enum Bewertung {
    public static let stufen: [(code: Int, name: String)] = [
        (1, "Outstanding"), (2, "Must Have"), (6, "Very Good"), (3, "Nice"), (4, "Okay"), (7, "Not So Good"), (8, "Bad")
    ]

    public static func name(_ code: Int?) -> String? {
        guard let code else { return nil }
        return stufen.first { $0.code == code }?.name
    }

    /// Rang 0 (beste) … 6, unbewertet 99 (`rateRank`)
    public static func rang(_ code: Int?) -> Int {
        guard let code, let i = stufen.firstIndex(where: { $0.code == code }) else { return 99 }
        return i
    }

    /// Farbe je Stufe wie `RATES` der Web-App (Hex)
    public static func farbe(_ code: Int?) -> UInt32? {
        guard let code else { return nil }
        return [1: 0xb8860b, 2: 0x5E9970, 6: 0x2E9E9A, 3: 0x007AFF, 4: 0x6b7785, 7: 0xE8853A, 8: 0xFF3B30][code]
    }

    /// Durchschnitt mehrerer Bewertungen als nächstliegende Stufe (`dcAvg`: Outstanding 7 … Bad 1), nil ohne Bewertung
    public static func durchschnitt(_ codes: [Int?]) -> (code: Int, anzahl: Int)? {
        let r = codes.map(rang).filter { $0 < 99 }
        guard !r.isEmpty else { return nil }
        let a = Double(r.reduce(0) { $0 + 7 - $1 }) / Double(r.count)
        let i = max(0, min(6, 7 - Int(a.rounded())))
        return (stufen[i].code, r.count)
    }
}
