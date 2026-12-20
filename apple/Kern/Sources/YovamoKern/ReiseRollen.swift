import Foundation

/// Rollen und Rechte einer Reise wie die Web-App (`roleOf`, `canManage`, `canManageUid`, `invSend`, 03/05-…js).
/// Felder am Reise-Dokument: owner, members, viewers, admins, invites (E-Mails), viewInvites (E-Mails, Teilmenge von invites).
public struct ReiseRollen: Sendable, Equatable {
    public enum Rolle: String, Sendable { case besitzer, admin, mitreisend, beobachter }

    public var besitzer: String
    public var mitglieder: [String]
    public var beobachter: [String]
    public var admins: [String]
    public var einladungen: [String]
    public var beobachterEinladungen: [String]
    public var emails: [String: String]

    public init(besitzer: String = "", mitglieder: [String] = [], beobachter: [String] = [], admins: [String] = [],
                einladungen: [String] = [], beobachterEinladungen: [String] = [], emails: [String: String] = [:]) {
        self.besitzer = besitzer; self.mitglieder = mitglieder; self.beobachter = beobachter; self.admins = admins
        self.einladungen = einladungen; self.beobachterEinladungen = beobachterEinladungen; self.emails = emails
    }

    /// `roleOf`
    public func rolle(_ u: String) -> Rolle {
        u == besitzer ? .besitzer : beobachter.contains(u) ? .beobachter : admins.contains(u) ? .admin : .mitreisend
    }
    /// Mitreisende einladen, Name und Status ändern: Besitzer und Admins (`canManage`)
    public func darfVerwalten(_ ich: String) -> Bool {
        !ich.isEmpty && mitglieder.contains(ich) && (ich == besitzer || (admins.contains(ich) && !beobachter.contains(ich)))
    }
    /// Beobachter einladen: alle Mitreisenden (nicht Beobachter)
    public func darfBeobachterEinladen(_ ich: String) -> Bool { !ich.isEmpty && mitglieder.contains(ich) && !beobachter.contains(ich) }
    /// Person verwalten (`canManageUid`): nie sich selbst, nie den Besitzer; Besitzer alle, Admins nur Nicht-Admins
    public func darfAendern(_ ich: String, an u: String) -> Bool {
        guard !ich.isEmpty, u != ich, u != besitzer, mitglieder.contains(ich), !beobachter.contains(ich) else { return false }
        if ich == besitzer { return true }
        return admins.contains(ich) && !admins.contains(u)
    }
    /// Admin-Rolle umschalten geht nur unter Mitreisenden (nicht bei Beobachtern)
    public func darfAdminSetzen(_ ich: String, an u: String) -> Bool { darfAendern(ich, an: u) && !beobachter.contains(u) }
    /// Verlassen: alle außer dem Besitzer
    public func darfVerlassen(_ ich: String) -> Bool { !ich.isEmpty && ich != besitzer && mitglieder.contains(ich) }

    /// Adresse prüfen wie `invSend` (+ einfache Form wie `rsFilter`); nil = einladen
    public func einladungPruefen(_ mail: String, meineMail: String?) -> String? {
        let m = Self.normal(mail)
        if !Self.gueltig(m) { return "Bitte gib eine gültige E-Mail-Adresse ein." }
        if let meineMail, Self.normal(meineMail) == m { return "Das bist du selbst." }
        if einladungen.contains(m) { return "Schon eingeladen." }
        if let u = emails.first(where: { Self.normal($0.value) == m })?.key, mitglieder.contains(u) { return "Diese Person ist schon in der Reise." }
        return nil
    }

    /// Freunde, die sich einladen lassen (`FR.friends` mit E-Mail): nicht schon in der Reise, nicht schon eingeladen
    public func einladbareFreunde(_ kreis: Freundeskreis) -> [(uid: String, mail: String)] {
        kreis.freunde.compactMap { u in
            guard let m = kreis.mails[u], Self.gueltig(m), !mitglieder.contains(u), !beobachter.contains(u),
                  !einladungen.contains(Self.normal(m)) else { return nil }
            return (u, Self.normal(m))
        }
    }

    /// Bereich „Einladen“ (Web `invpCand`/`invpRes`, Entwurf B 20.12.2026): wählbare Freunde passend zur Suche nach Name oder E-Mail,
    /// ohne schon Gewählte, nach Name sortiert. Schon Beteiligte und Eingeladene erscheinen nicht (`einladbareFreunde`).
    public func einladenTreffer(_ kreis: Freundeskreis, suche: String, ohne: Set<String> = [], name: (String) -> String) -> [(uid: String, mail: String)] {
        var q = Self.normal(suche)
        if q.hasPrefix("@") { q.removeFirst() }
        let qn = q.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return einladbareFreunde(kreis)
            .filter { !ohne.contains($0.mail) }
            .filter { q.isEmpty || name($0.uid).folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).contains(qn) || $0.mail.contains(q) }
            .sorted { name($0.uid).localizedCaseInsensitiveCompare(name($1.uid)) == .orderedAscending }
    }

    /// Eingetippte E-Mail-Adresse als eigene wählbare Zeile (Web: „Noch nicht in deinen Freunden“): nil, wenn keine gültige Adresse
    /// oder die Adresse einem wählbaren Freund gehört (der steht dann in der Liste); `gesperrt` nennt den Grund (selbst, schon eingeladen, schon dabei).
    public func einladenAdresse(_ suche: String, kreis: Freundeskreis, meineMail: String?) -> (mail: String, gesperrt: String?)? {
        let m = Self.normal(suche)
        guard Self.gueltig(m), !einladbareFreunde(kreis).contains(where: { $0.mail == m }) else { return nil }
        return (m, einladungPruefen(m, meineMail: meineMail))
    }

    public static func normal(_ mail: String) -> String { mail.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() }
    /// wie /^[^@\s]+@[^@\s]+\.[^@\s]+$/
    public static func gueltig(_ mail: String) -> Bool {
        let t = mail.split(separator: "@", omittingEmptySubsequences: false)
        guard t.count == 2, !t[0].isEmpty, !mail.contains(where: \.isWhitespace) else { return false }
        let d = t[1].split(separator: ".", omittingEmptySubsequences: false)
        return d.count >= 2 && d.allSatisfy { !$0.isEmpty }
    }
}
