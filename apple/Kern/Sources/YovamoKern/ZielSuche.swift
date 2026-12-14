import Foundation

// Zuständig: Thread „Wunschliste und Rückblick in der iPhone-App bauen“ (docs/funktionen/07 Nr. 2).
/// Ziele und gemerkte Orte in der Suche (Leiste) wie `renderGs` der Web-App:
/// „Ziele“ nach Namen, „Gemerkte Orte“ nach Name, Adresse, Notiz und Kategorie (höchstens 40, ohne weitere Besuche `of`).
public enum ZielSuche {
    /// Ziele (ohne gelöschte `arch`), deren Name passt
    public static func ziele(_ ziele: [Reise], _ anfrage: String) -> [Reise] {
        ziele.filter { $0.roh["arch"] == nil && AppSuche.passt($0.name, anfrage) }
    }

    public struct OrtTreffer: Sendable, Equatable, Identifiable {
        public let ziel: String
        public let zielName: String
        public let ort: Ort
        public var id: String { ziel + "/" + ort.id }
    }

    /// „Gemerkte Orte“: `kategorieNamen` = Anzeigenamen der Kategorien (Tabelle liegt in der App)
    public static func orte(_ ziele: [Reise], _ anfrage: String, hoechstens: Int = 40,
                            kategorieNamen: [String: String] = [:]) -> [OrtTreffer] {
        var r: [OrtTreffer] = []
        for z in ziele where z.roh["arch"] == nil {
            let orte = z.orte.values.filter { $0.unterortVon == nil && !$0.istPlatzhalter }
                .sorted { Gemerkt.norm($0.name) < Gemerkt.norm($1.name) }
            for o in orte {
                let text = [o.name, o.adresse ?? "", o.roh["note"]?.text ?? "", kategorieNamen[o.kategorie] ?? ""].joined(separator: " ")
                guard AppSuche.passt(text, anfrage) else { continue }
                r.append(OrtTreffer(ziel: z.id, zielName: z.name, ort: o))
                if r.count >= hoechstens { return r }
            }
        }
        return r
    }
}
