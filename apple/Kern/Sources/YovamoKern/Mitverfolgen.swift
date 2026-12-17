import Foundation

/// Link zum Mitverfolgen einer Reise wie die Web-App (04-konto-freunde.js `vlKey`, `vlUrl`, `vlWatch`, `vlAnswer`;
/// Entscheidung Ferdinand 16.12.2026: iPhone-App bekommt den Link und das Annehmen von Anfragen wie im Web).
/// Ablauf: Der Besitzer schaltet den Link ein → `vlinks/{schlüssel}` = {trip, owner, name, at} und `trips/{id}.vlink`.
/// Wer den Link öffnet, braucht ein Konto und fragt an (`vreqs/{reise}_{person}`); der Besitzer bestätigt jede Person,
/// erst dann ist sie Beobachter (members + viewers). Ausschalten/Neuer Link löscht den alten Schlüssel.
public enum Mitverfolgen {
    /// Zeichen wie `vlKey` (ohne l, o, 0, 1), 16 Stellen
    public static let zeichen = Array("abcdefghijkmnpqrstuvwxyz23456789")
    public static let laenge = 16

    public static func schluessel() -> String {
        var g = SystemRandomNumberGenerator()
        return schluessel(mit: &g)
    }
    public static func schluessel<G: RandomNumberGenerator>(mit g: inout G) -> String {
        String((0..<laenge).map { _ in zeichen[Int(g.next(upperBound: UInt32(zeichen.count)))] })
    }
    public static func gueltig(_ k: String) -> Bool {
        k.count == laenge && k.allSatisfy { zeichen.contains($0) }
    }

    /// Adresse wie `vlUrl`: …/?folgen=<schlüssel>&von=<Name>&n=<Reise> (Name ohne @, je höchstens 60 Zeichen).
    /// Name und Reise zeigt die Anmeldeseite als Hinweis „Lena lädt dich ein, „Lissabon“ mitzuverfolgen“.
    public static func adresse(schluessel k: String, von: String, reise: String,
                               basis: String = "https://ferdinand-cloud.github.io/Reiseplanung/") -> String {
        var erlaubt = CharacterSet.alphanumerics
        erlaubt.insert(charactersIn: "-._~")
        func c(_ s: String) -> String {
            var t = s
            if t.hasPrefix("@") { t.removeFirst() }
            return String(t.prefix(60)).addingPercentEncoding(withAllowedCharacters: erlaubt) ?? ""
        }
        let v = c(von), n = c(reise)
        return basis + "?folgen=" + k + (v.isEmpty ? "" : "&von=" + v) + (n.isEmpty ? "" : "&n=" + n)
    }

    /// Text zum Teilen wie `vlShare`
    public static func teilenText(reise: String) -> String {
        "Verfolge meine Reise „\(reise.isEmpty ? "Reise" : reise)“ in Yovamo."
    }

    /// „lenas“ / „Hans’“ für „lenas Reise“ in der Reise-Story von Beobachtern (Web `trsWhose`); ohne Namen nil
    public static func wessen(_ name: String) -> String? {
        var n = name.trimmingCharacters(in: .whitespaces)
        if n.hasPrefix("@") { n.removeFirst() }
        guard let z = n.last else { return nil }
        return "sxzß".contains(z.lowercased()) ? n + "’" : n + "s"
    }

    /// Zeile „Link zum Mitverfolgen“ in den Reise-Einstellungen: „Aus“ · „An“ · „An · 2 Anfragen“
    public static func zustand(an: Bool, anfragen n: Int) -> String {
        guard an else { return "Aus" }
        return n == 0 ? "An" : "An · \(n) " + (n == 1 ? "Anfrage" : "Anfragen")
    }
}

/// Eine Anfrage `vreqs/{reise}_{person}` = {trip, owner, from, key, name, email, tname, at}
public struct MitverfolgenAnfrage: Identifiable, Equatable, Sendable {
    public let id: String
    public let reise: String
    public let von: String
    public let name: String
    public let email: String
    public let reiseName: String
    public let at: Double

    public init(id: String, reise: String, von: String, name: String = "", email: String = "", reiseName: String = "", at: Double = 0) {
        self.id = id; self.reise = reise; self.von = von; self.name = name; self.email = email; self.reiseName = reiseName; self.at = at
    }

    /// nil, wenn Reise oder Person fehlen (wie der Filter in `vlWatch`)
    public init?(id: String, felder: JSONWert) {
        guard let r = felder["trip"]?.text, !r.isEmpty, let f = felder["from"]?.text, !f.isEmpty else { return nil }
        self.init(id: id, reise: r, von: f, name: felder["name"]?.text ?? "", email: felder["email"]?.text ?? "",
                  reiseName: felder["tname"]?.text ?? "", at: felder["at"]?.zahl ?? 0)
    }

    /// Anzeigename: @Name, sonst E-Mail, sonst „Unbekannt“
    public var anzeige: String {
        if !name.isEmpty { return name.hasPrefix("@") ? name : "@" + name }
        return email.isEmpty ? "Unbekannt" : email
    }
}
