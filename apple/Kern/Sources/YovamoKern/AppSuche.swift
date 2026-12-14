import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/07 Nr. 2, 7.2).
/// Treffer der Suche (Leiste) wie renderGs der Web-App: jedes Wort der Anfrage muss vorkommen (ohne Akzente, klein).
public enum AppSuche {
    public static func woerter(_ anfrage: String) -> [String] {
        Gemerkt.norm(anfrage).split(whereSeparator: { $0 == " " }).map(String.init)
    }

    public static func passt(_ text: String, _ anfrage: String) -> Bool {
        let w = woerter(anfrage)
        guard !w.isEmpty else { return false }
        let h = Gemerkt.norm(text)
        return w.allSatisfy { h.contains($0) }
    }

    /// „Reisen“: eigene und beobachtete Reisen (ohne Ziele) nach Namen
    public static func reisen(_ k: [ReiseKopf], _ anfrage: String) -> [ReiseKopf] {
        k.filter { !$0.istZiel && passt($0.name, anfrage) }
    }

    public struct OrtTreffer: Sendable, Equatable, Identifiable {
        public let reise: String
        public let reiseName: String
        public let ort: ReiseKopf.OrtPunkt
        public var id: String { reise + "/" + ort.id }
    }

    /// „Orte in deinen Reisen“: höchstens 40
    public static func orte(_ k: [ReiseKopf], _ anfrage: String, hoechstens: Int = 40) -> [OrtTreffer] {
        var r: [OrtTreffer] = []
        for kopf in k where !kopf.istZiel {
            for p in kopf.ortPunkte where passt(p.name, anfrage) {
                r.append(OrtTreffer(reise: kopf.id, reiseName: kopf.name, ort: p))
                if r.count >= hoechstens { return r }
            }
        }
        return r
    }
}
