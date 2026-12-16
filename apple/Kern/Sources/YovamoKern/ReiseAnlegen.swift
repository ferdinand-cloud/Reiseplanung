import Foundation

/// Neue Reise anlegen wie die Web-App (`newTripObj`, `saveTrip` „new“, `nwSplit`/`ortInit`) und nach dem Vertrag
/// docs/DATENMODELL.md › „Reise schreiben ohne eigenen Filter“ Punkt 2: erst `trips/{id}` mit `json` = {id, name, start, end},
/// dann `priv/data` mit der vollständigen Reise und größerem `updatedAt`.
public enum ReiseAnlegen {
    public struct Ziel: Sendable, Equatable {
        public let name: String
        public let breite: Double?
        public let laenge: Double?
        public init(name: String, breite: Double?, laenge: Double?) { self.name = name; self.breite = breite; self.laenge = laenge }
    }

    /// Fehlertext wie `tfSubmit` Schritt 1; nil = in Ordnung. Ohne Zeitraum = Option („Weiß ich noch nicht“)
    public static func fehler(name: String, start: String?, ende: String?) -> String? {
        if name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Bitte gib der Reise einen Namen." }
        guard let start, let ende else { return nil }
        if !ReiseBearbeiten.gueltig(start) || !ReiseBearbeiten.gueltig(ende) { return "Bitte wähle den Zeitraum – oder „Weiß ich noch nicht“." }
        if ende < start { return "Die Abreise liegt vor der Anreise." }
        if Datum.naechte(start, ende) > 59 { return "Eine Reise kann höchstens 60 Tage haben." }
        return nil
    }

    /// Vollständige Reise (`newTripObj`), Nächte bei mehreren Zielen gleichmäßig verteilt (Rest vorne)
    /// Nächte gleichmäßig auf `anzahl` Ziele (Rest vorne) wie `ortInit` beim Anlegen
    public static func naechteVorschlag(start: String, ende: String, anzahl: Int) -> [Int] {
        guard anzahl > 0 else { return [] }
        let n = max(0, Datum.naechte(start, ende)), q = n / anzahl, r = n - q * anzahl
        return (0..<anzahl).map { q + ($0 < r ? 1 : 0) }
    }

    /// Zeitraum je Ziel aus den Nächten (`ortChain`): lückenlos ab Anreise; ohne Kette leer
    public static func zeitraeume(start: String, ende: String, naechte: [Int]) -> [(von: String, bis: String)] {
        guard naechte.count > 1, Tag.datum(start) != nil, Tag.datum(ende) != nil, ende >= start else { return [] }
        var k = start, rest = max(0, Datum.naechte(start, ende))
        return naechte.map { n0 in
            let n = max(0, min(n0, rest)); rest -= n
            defer { k = Datum.plus(k, n) }
            return (k, Datum.plus(k, n))
        }
    }

    /// `naechte`: Nächte je Ziel aus Schritt 2 (− / +); nil = gleichmäßig verteilen
    public static func reise(id: String, name: String, start: String?, ende: String?, ziele: [Ziel],
                             zielIds: [String]? = nil, naechte: [Int]? = nil) -> JSONWert {
        let opt = start == nil || ende == nil
        var orte: [ReiseBearbeiten.ZielE] = []
        for (i, z) in ziele.enumerated() where !z.name.trimmingCharacters(in: .whitespaces).isEmpty {
            var r: [String: JSONWert] = [
                "id": .text(zielIds?[safe: i] ?? ReiseBearbeiten.neueId("o")),
                "n": .text(String(z.name.trimmingCharacters(in: .whitespaces).prefix(60))),
                "from": .text(""), "to": .text("")
            ]
            if let la = z.breite, let lo = z.laenge { r["la"] = .zahl(la); r["lo"] = .zahl(lo) }
            orte.append(.init(roh: r, nn: nil))
        }
        var d = ReiseBearbeiten.Entwurf(start: start ?? "", ende: ende ?? "", opt: opt, orte: orte)
        if !opt && orte.count > 1 {
            if let naechte, naechte.count == orte.count {
                for i in d.orte.indices { d.orte[i].nn = naechte[i] }
                ReiseBearbeiten.kette(&d)
            } else {
                ReiseBearbeiten.init_(&d, erzwingen: true)
            }
        }
        var o: [String: JSONWert] = [
            "id": .text(id), "name": .text(String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))),
            "start": .text(start ?? ""), "end": .text(ende ?? ""), "arr": .text(""), "dep": .text(""),
            "hotels": .liste([]), "orte": .liste(d.orte.map { .objekt($0.roh) }), "journal": .objekt([:]), "places": .objekt([:]),
            "lists": .liste([.objekt(["id": .text("l_main"), "name": .text("Wunschliste")])]),
            "order": .objekt([:]), "done": .objekt([:]), "times": .objekt([:])
        ]
        if opt { o["opt"] = .wahr(true) }
        return .objekt(o)
    }

    /// Kurzfassung für das Reise-Dokument (nie leer, leer heißt „gelöscht“)
    public static func kurzJSON(_ reise: JSONWert) -> JSONWert {
        var k: [String: JSONWert] = [:]
        for s in ["id", "name", "start", "end"] { k[s] = reise[s] ?? .text("") }
        return .objekt(k)
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}
