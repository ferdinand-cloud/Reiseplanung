import Foundation

/// Wann Reisefotos hochgeladen werden (Speicherkonzept, Ferdinand 17.12.2026):
/// Unterwegs aufgenommene Fotos bleiben zunächst auf dem iPhone und gehen hoch, „wenn es passt“.
/// - Standard „Nur über WLAN“; „Auch mobile Daten“ schaltet man in Einstellungen › Offline und Speicher ein.
/// - Ohne WLAN fragt die App beim ersten Mal einmal, ob mobile Daten genutzt werden dürfen (danach nie wieder).
/// - Pause bei Stromsparmodus und „Wenig Daten“ (iOS: Datensparmodus, gilt auch im WLAN).
/// - „Jetzt hochladen“ von Hand übergeht alles außer fehlendem Netz.
public enum HochladenRegel {
    public enum Netz: Sendable, Equatable { case keins, wlan, mobil }

    /// Antwort auf „Mobile Daten nutzen?“: noch nie gefragt, erlaubt, nur WLAN
    public enum Mobil: String, Sendable, Equatable { case offen, erlaubt, nurWlan }

    public struct Lage: Sendable, Equatable {
        public var netz: Netz
        public var wenigDaten: Bool
        public var stromsparen: Bool
        public init(netz: Netz, wenigDaten: Bool = false, stromsparen: Bool = false) {
            self.netz = netz; self.wenigDaten = wenigDaten; self.stromsparen = stromsparen
        }
    }

    public enum Grund: Sendable, Equatable {
        case keinNetz, wlan, wenigDaten, stromsparen

        /// Kurztext für Hinweise („3 Fotos warten auf WLAN“)
        public var text: String {
            switch self {
            case .keinNetz: "warten auf Internet"
            case .wlan: "warten auf WLAN"
            case .wenigDaten: "pausiert (Datensparmodus)"
            case .stromsparen: "pausiert (Stromsparmodus)"
            }
        }
    }

    public enum Entscheidung: Sendable, Equatable {
        case jetzt
        /// einmal nach mobilen Daten fragen (Fotos liegen bis zur Antwort auf dem iPhone)
        case fragen
        case warten(Grund)
    }

    public static func entscheiden(_ l: Lage, mobil: Mobil, vonHand: Bool = false) -> Entscheidung {
        if l.netz == .keins { return .warten(.keinNetz) }
        if vonHand { return .jetzt }
        if l.stromsparen { return .warten(.stromsparen) }
        if l.wenigDaten { return .warten(.wenigDaten) }
        if l.netz == .wlan { return .jetzt }
        switch mobil {
        case .erlaubt: return .jetzt
        case .offen: return .fragen
        case .nurWlan: return .warten(.wlan)
        }
    }

    /// „1 Foto wartet auf WLAN“ / „3 Fotos warten auf WLAN“
    public static func hinweis(anzahl n: Int, grund: Grund) -> String {
        n == 1 ? "1 Foto " + grund.text.replacingOccurrences(of: "warten", with: "wartet")
               : "\(n) Fotos " + grund.text
    }
}
