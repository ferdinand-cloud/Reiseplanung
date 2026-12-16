import Foundation

/// Routenoptionen einer Etappe (Web `legOpt`, Schlüssel „Tag|>Ziel-Ort“ wie `legMode`):
/// `{t:"now|dep|arr", tm:"HH:MM", p:["bus","sub","ferry"], av:""|"toll"|"motorway"}`.
/// ÖPNV-Teil (Zeit, Bevorzugen) und Auto-Teil (Meiden) liegen im selben Objekt; Speichern der einen Art
/// lässt die andere stehen (`loptSave`).
public struct WegOptionen: Sendable, Equatable {
    public enum Zeit: String, Sendable, CaseIterable { case jetzt = "now", abfahrt = "dep", ankunft = "arr" }

    public var zeit: Zeit = .jetzt
    public var uhr = ""
    public var bevorzugt: [String] = []
    public var meiden = ""

    public init(zeit: Zeit = .jetzt, uhr: String = "", bevorzugt: [String] = [], meiden: String = "") {
        self.zeit = zeit; self.uhr = uhr; self.bevorzugt = bevorzugt; self.meiden = meiden
    }

    /// Bevorzugen (`LOKINDS`)
    public static let arten: [(String, String)] = [("bus", "Bus"), ("sub", "U-Bahn"), ("ferry", "Fähre")]
    /// Meiden fürs Auto (`CARAV`)
    public static let meidenArten: [(String, String)] = [("", "Nichts"), ("toll", "Mautstraßen"), ("motorway", "Autobahnen")]

    public init(json: JSONWert?) {
        let o = json?.objekt ?? [:]
        zeit = Zeit(rawValue: o["t"]?.text ?? "") ?? .jetzt
        uhr = o["tm"]?.text ?? ""
        bevorzugt = (o["p"]?.liste ?? []).compactMap(\.text)
        let a = o["av"]?.text ?? ""
        meiden = a == "toll" || a == "motorway" ? a : ""
    }

    /// Fester Zeitpunkt nur mit Uhrzeit (`legXq`)
    public var festeZeit: (uhr: String, ankunft: Bool)? {
        zeit != .jetzt && !uhr.isEmpty ? (uhr, zeit == .ankunft) : nil
    }

    /// Kurztext im Etappen-Menü (`loptSum`)
    public func text(auto: Bool, heute: Bool) -> String {
        if auto {
            return "Optionen: " + (meiden == "toll" ? "Mautstraßen meiden" : meiden == "motorway" ? "Autobahnen meiden" : "Schnellster Weg")
        }
        let t = zeit == .abfahrt && !uhr.isEmpty ? "Abfahrt \(uhr)"
            : zeit == .ankunft && !uhr.isEmpty ? "Ankunft bis \(uhr)"
            : heute ? "Abfahrt jetzt" : "Abfahrt wie geplant"
        let p = bevorzugt.map { k in Self.arten.first { $0.0 == k }?.1 ?? k }
        return "Optionen: " + t + (p.isEmpty ? "" : " · " + p.joined(separator: ", ") + " bevorzugt")
    }

    /// Speichern wie `loptSave`: nur der Teil der gewählten Art wird ersetzt
    public static func uebernehmen(alt: WegOptionen, neu: WegOptionen, auto: Bool) -> WegOptionen {
        var o = alt
        if auto { o.meiden = neu.meiden } else {
            if neu.zeit != .jetzt && !neu.uhr.isEmpty { o.zeit = neu.zeit; o.uhr = neu.uhr } else { o.zeit = .jetzt; o.uhr = "" }
            o.bevorzugt = neu.bevorzugt
        }
        return o
    }

    /// Als `legOpt`-Eintrag; leer → nil (Eintrag fällt weg)
    public var json: JSONWert? {
        var o: [String: JSONWert] = [:]
        if zeit != .jetzt && !uhr.isEmpty { o["t"] = .text(zeit.rawValue); o["tm"] = .text(uhr) }
        if !bevorzugt.isEmpty { o["p"] = .liste(bevorzugt.map { .text($0) }) }
        if !meiden.isEmpty { o["av"] = .text(meiden) }
        return o.isEmpty ? nil : .objekt(o)
    }

    /// Art einer Fahrt für „Bevorzugen“ (`lineKind`): bus, sub, ferry; sonst nil
    public static func art(_ motis: String) -> String? {
        switch motis {
        case "BUS", "COACH": return "bus"
        case "SUBWAY", "METRO": return "sub"
        case "FERRY": return "ferry"
        default: return nil
        }
    }

    /// Verbindungen nach Vorliebe ordnen (wie der Aufschlag in `transitAlts`: jede Fahrt, die nicht bevorzugt ist, zählt 15 Minuten mehr).
    /// Ohne Vorliebe bleibt die Reihenfolge des Fahrplans.
    public func ordnen(_ v: [OEPNV.Verbindung]) -> [OEPNV.Verbindung] {
        guard !bevorzugt.isEmpty else { return v }
        func wert(_ x: OEPNV.Verbindung) -> Int {
            x.dauer + x.fahrten.reduce(0) { s, f in
                guard let k = Self.art(f.art) else { return s + 900 }
                return s + (bevorzugt.contains(k) ? 0 : 900)
            }
        }
        return v.enumerated().sorted { a, b in
            let wa = wert(a.element), wb = wert(b.element)
            return wa != wb ? wa < wb : a.offset < b.offset
        }.map(\.element)
    }
}

public extension Reise {
    /// Routenoptionen einer Etappe (`legOptOf`, alter Schlüssel „Tag|a>b“ als Rückfall)
    func wegOptionen(tag: String, nach b: String) -> WegOptionen {
        guard let m = roh["legOpt"]?.objekt else { return WegOptionen() }
        if let v = m["\(tag)|>\(b)"] { return WegOptionen(json: v) }
        let alt = m.keys.sorted().first { $0.hasPrefix("\(tag)|") && !$0.contains("|>") && $0.hasSuffix(">\(b)") }
        return WegOptionen(json: alt.flatMap { m[$0] })
    }
}
