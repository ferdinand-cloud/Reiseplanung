import Foundation

/// Einmal berechnete Nachschlage-Tabellen einer Reise für Seiten, die oft neu gezeichnet werden (Karte).
/// Gleiche Ergebnisse wie `Reise.orte`, `.tage`, `.stopps(_:)`, `.erledigt(_:)` und `.tag(von:)` –
/// diese bauen bei jedem Aufruf alle Orte bzw. alle Tage (mit Kalender) neu auf. In einer Schleife über
/// Tage × Orte kostete das bei großen Reisen viele Millisekunden je Neuzeichnen (Fehlerprotokoll 16.12.2026).
public struct ReiseIndex: Sendable {
    public let orte: [String: Ort]
    public let tage: [Tag]
    /// Tag nach Schlüssel
    public let tagNach: [String: Tag]
    private let reihen: [String: [String]]
    private let tagVon: [String: String]
    private let erledigtMenge: Set<String>

    public init(_ r: Reise) {
        orte = r.orte
        tage = r.tage
        var nach: [String: Tag] = [:]
        var reihen: [String: [String]] = [:]
        var von: [String: String] = [:]
        for t in tage {
            nach[t.schluessel] = t
            let l = r.roh["order"]?[t.schluessel]?.textListe ?? []
            reihen[t.schluessel] = l
            // erster Tag in Reihenfolge der Tage gewinnt (wie Reise.tag(von:))
            for id in l where von[id] == nil { von[id] = t.schluessel }
        }
        tagNach = nach
        self.reihen = reihen
        tagVon = von
        erledigtMenge = Set((r.roh["done"]?.objekt ?? [:]).filter { $0.value.istWahr }.map(\.key))
    }

    /// wie `Reise.stopps(_:)`
    public func stopps(_ tag: String) -> [Ort] { (reihen[tag] ?? []).compactMap { orte[$0] } }
    /// wie `Reise.erledigt(_:)`
    public func erledigt(_ id: String) -> Bool { erledigtMenge.contains(id) }
    /// wie `Reise.tag(von:)`
    public func tag(von id: String) -> String? { tagVon[id] }
}
