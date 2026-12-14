import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/01 Nr. 1–2).
/// Regeln für „Konto erstellen“ und „Passwort vergessen“ wie die Web-App (09-profil.js validName, suCheck, fgSent/fgState).
public enum KontoRegeln {
    /// 3–20 Zeichen: Buchstaben, Zahlen, Punkt, Minus, Unterstrich (validName); ein führendes @ wird ignoriert
    public static func benutzername(_ roh: String) -> String {
        var n = roh.trimmingCharacters(in: .whitespaces)
        if n.hasPrefix("@") { n.removeFirst() }
        return n
    }

    public static func benutzernameGueltig(_ roh: String) -> Bool {
        let n = benutzername(roh)
        guard (3...20).contains(n.count) else { return false }
        return n.unicodeScalars.allSatisfy { ($0.isASCII && CharacterSet.alphanumerics.contains($0)) || ".-_".unicodeScalars.contains($0) }
    }

    public static func emailGueltig(_ roh: String) -> Bool {
        roh.trimmingCharacters(in: .whitespaces).range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil
    }

    /// Fehlertext „stimmen nicht überein“ erst, wenn das zweite Feld so lang ist wie das erste (oder beim Absenden)
    public static func passwoerterFalsch(_ p1: String, _ p2: String, endgueltig: Bool) -> Bool {
        !p2.isEmpty && (endgueltig || p2.count >= p1.count) && p1 != p2
    }
}

/// Sendungen „Passwort vergessen“ je Adresse (rp-fgsent): 1 Minute Wartezeit, höchstens 3 Mails je Stunde.
public struct MailSendungen: Sendable, Equatable {
    public static let warten: Double = 60_000
    public static let hoechstens = 3
    public static let stunde: Double = 3_600_000

    /// Zeitpunkte (ms) je Adresse (klein geschrieben)
    public var zeiten: [String: [Double]]

    public init(zeiten: [String: [Double]] = [:]) { self.zeiten = zeiten }

    public mutating func bereinigen(jetzt: Double) {
        zeiten = zeiten.compactMapValues { l in
            let r = l.filter { jetzt - $0 < Self.stunde }.sorted()
            return r.isEmpty ? nil : r
        }
    }

    public mutating func gesendet(_ mail: String, jetzt: Double) {
        bereinigen(jetzt: jetzt)
        zeiten[mail.lowercased(), default: []].append(jetzt)
    }

    public struct Zustand: Sendable, Equatable {
        public let anzahl: Int
        public let grenze: Bool
        /// ab wann wieder gesendet werden darf (ms)
        public let ab: Double
    }

    /// `sperreBis`: Server meldete „zu viele“ (RESOURCE_EXHAUSTED) bis zu diesem Zeitpunkt
    public func zustand(_ mail: String, jetzt: Double, sperreBis: Double? = nil) -> Zustand {
        let l = (zeiten[mail.lowercased()] ?? []).filter { jetzt - $0 < Self.stunde }.sorted()
        let n = l.count
        let voll = n >= Self.hoechstens
        if voll || sperreBis != nil {
            let ausListe = voll ? l[n - Self.hoechstens] + Self.stunde : 0
            return Zustand(anzahl: n, grenze: true, ab: max(sperreBis ?? 0, ausListe))
        }
        return Zustand(anzahl: n, grenze: false, ab: (l.last ?? -Self.warten) + Self.warten)
    }

    /// Text des Knopfs „Erneut senden“ (fgAgainTxt); `uhr` formatiert eine Uhrzeit
    public func knopfText(_ mail: String, jetzt: Double, sperreBis: Double? = nil, uhr: (Double) -> String) -> String {
        let z = zustand(mail, jetzt: jetzt, sperreBis: sperreBis)
        let rest = z.ab - jetzt
        if rest <= 0 { return "Erneut senden" }
        if z.grenze { return "Erneut senden ab " + uhr(z.ab) }
        let s = Int((rest / 1000).rounded(.up))
        return "Erneut senden in \(s / 60):" + String(format: "%02d", s % 60)
    }
}
