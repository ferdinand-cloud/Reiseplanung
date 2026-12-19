import Foundation

/// Gruppen und persönliche Chat-Einstellungen wie die Web-App (`08-chat.js` chGrp…, `08i-chat-gesten.js`, `08b-chat-info.js`).
/// Freigabe Ferdinand 13.12.2026 15:24: „alles wie die Web-App“.
public enum ChatGruppen {
    /// höchstens Mitglieder je Gruppe (CHGMAX)
    public static let mitgliederMax = 32
    public static let nameMax = 60

    /// Kennung „g“ + Zufall, nur a-z0-9 (Zweier-Chats haben „_“)
    public static func neueId(zufall: String = UUID().uuidString) -> String {
        "g" + zufall.lowercased().filter { ("a"..."z").contains(String($0)) || ("0"..."9").contains(String($0)) }
    }

    /// chats/{g…} beim Anlegen (chGrpCreate)
    public static func gruppeFelder(ich: String, auswahl: [String], namen: [String: String], name: String, at: Int64) -> [String: Any] {
        let mitglieder = [ich] + auswahl.filter { $0 != ich }
        var n: [String: String] = [:]
        for u in mitglieder { n[u] = namen[u] ?? "" }
        return [
            "grp": true,
            "name": String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(nameMax)),
            "members": mitglieder,
            "admin": ich,
            "names": n,
            "at": at,
            "last": ["t": "Gruppe erstellt", "from": ich, "at": at, "place": "", "ph": false] as [String: Any],
        ]
    }

    /// Systemzeile `{from, t:"", at, sys}`
    public static func systemNachricht(ich: String, at: Int64, art: String, name: String? = nil, personen: [String]? = nil) -> [String: Any] {
        var s: [String: Any] = ["k": art]
        if let name { s["n"] = name }
        if let personen { s["u"] = personen }
        return ["from": ich, "t": "", "at": at, "sys": s]
    }

    /// Felder fürs Chat-Dokument zu einer Systemzeile (chGrpSys): at + last (Text ohne „Du hast “)
    public static func systemChatFelder(ich: String, at: Int64, nachricht: [String: Any], name: (String) -> String) -> [String: Any] {
        let m = ChatNachricht(id: "x", felder: nachricht)
        var t = ChatLogik.systemText(m, ich: ich, name: name)
        if t.hasPrefix("Du hast ") { t.removeFirst(8) }
        return ["at": at, "last": ["t": String(t.prefix(ChatSenden.vorschauMax)), "from": ich, "at": at, "place": "", "ph": false] as [String: Any]]
    }

    /// Verlassen: ohne mich; geht der Admin, wird das am längsten dabei gewesene Mitglied Admin (nicht im Reisechat)
    public static func verlassen(_ c: Chat, ich: String) -> [String: Any] {
        let rest = c.mitglieder.filter { $0 != ich }
        var o: [String: Any] = ["members": rest]
        if !c.istReisechat, c.admin == ich, let n = rest.first { o["admin"] = n }
        return o
    }

    public static func istAdmin(_ c: Chat, ich: String) -> Bool { c.gruppe && !c.istReisechat && c.admin == ich }

    /// Name ändern darf jedes Mitglied, Hinzufügen/Entfernen nur der Admin (Regeln Gruppen)
    public static func darfVerwalten(_ c: Chat, ich: String) -> Bool { istAdmin(c, ich: ich) }
}

/// Persönliche Einstellungen `chcfg/{uid}/c/{chatId}` – `nil` im Wert heißt Feld löschen (FieldValue.delete)
public enum ChatEinstellen {
    public static let fixiertMax = ChatLogik.fixiertMax

    public static func stumm(_ an: Bool) -> [String: Any?] { ["mute": an] }
    public static func archivieren(_ an: Bool) -> [String: Any?] { an ? ["arc": true, "pin": nil] : ["arc": nil] }
    public static func fixieren(_ an: Bool, at: Int64) -> [String: Any?] { an ? ["pin": at, "arc": nil] : ["pin": nil] }
    public static func ungelesen(_ an: Bool) -> [String: Any?] { an ? ["unr": true] : ["unr": nil] }
    /// Leeren: ältere Nachrichten nur für mich weg; Löschen: zusätzlich aus der Liste, bis jemand neu schreibt
    public static func leeren(at: Int64, loeschen: Bool) -> [String: Any?] {
        loeschen ? ["clr": at, "del": at, "pin": nil] : ["clr": at]
    }
    public static func verbergen(_ nachricht: String) -> [String: Any?] { ["hide": [nachricht: true]] }
    /// mehrere auf einmal (Auswahl zum Löschen, 19.12.2026)
    public static func verbergen(_ nachrichten: [String]) -> [String: Any?] {
        ["hide": Dictionary(nachrichten.map { ($0, true) }, uniquingKeysWith: { a, _ in a })]
    }
    /// Stern an einer Nachricht (`star.{id}`); `false` = Eintrag entfernen (die App schreibt dafür FieldValue.delete)
    public static func markieren(_ nachricht: String, _ an: Bool) -> [String: Any?] { ["star": [nachricht: an]] }
    /// Fixierte Chats umsortieren (chFdSave): die vorhandenen Zeitstempel in neuer Reihenfolge verteilen,
    /// gleiche eindeutig machen; zurück kommen nur die Chats, deren Wert sich ändert
    public static func reihenfolge(_ ids: [String], zeiten: [String: Int64]) -> [String: Int64] {
        var ts = ids.map { zeiten[$0] ?? 0 }.sorted()
        if zeiten.isEmpty || ts.isEmpty { return [:] }
        if zip(ts, ts.dropFirst()).contains(where: { $0 == $1 }) { ts = ts.indices.map { ts[0] + Int64($0) } }
        var neu: [String: Int64] = [:]
        for (i, id) in ids.enumerated() where zeiten[id] != ts[i] { neu[id] = ts[i] }
        return neu
    }
    /// Gezogenen Chat vor bzw. hinter das Ziel setzen (Reihenfolge der Kreise)
    public static func verschieben(_ ids: [String], von: String, zu: String) -> [String] {
        guard von != zu, let a = ids.firstIndex(of: von), let b = ids.firstIndex(of: zu) else { return ids }
        var r = ids
        r.remove(at: a)
        r.insert(von, at: b)
        return r
    }
}

/// Reisechat je Reise (Web rcOpen/rcSync): Mitglieder = Mitreisende ohne Beobachter, folgen der Reise
public enum Reisechat {
    public static func mitreisende(mitglieder: [String], beobachter: [String]) -> [String] {
        mitglieder.filter { !beobachter.contains($0) }
    }

    /// Fehlertext, wenn kein Reisechat möglich ist (sonst nil)
    public static func hindernis(ich: String, mitglieder: [String], beobachter: [String]) -> String? {
        if beobachter.contains(ich) { return "Den Reisechat haben nur Mitreisende" }
        let m = mitreisende(mitglieder: mitglieder, beobachter: beobachter)
        if !m.contains(ich) { return "Den Reisechat haben nur Mitreisende" }
        if m.count < 2 { return "Lade zuerst Mitreisende ein" }
        if m.count > ChatGruppen.mitgliederMax { return "Zu viele Mitreisende für einen Chat" }
        return nil
    }

    public static func felder(reise: String, ich: String, mitreisende: [String], namen: [String: String], at: Int64) -> [String: Any] {
        var n: [String: String] = [:]
        for u in mitreisende { n[u] = namen[u] ?? "" }
        return ["grp": true, "trip": reise, "name": "", "members": mitreisende, "admin": ich, "names": n, "at": at,
                "last": ["t": "Reisechat erstellt", "from": ich, "at": at, "place": "", "ph": false] as [String: Any]]
    }

    /// Abgleich nötig? (gleiche Menge = nein)
    public static func abweichend(_ c: Chat, soll: [String]) -> Bool { Set(c.mitglieder) != Set(soll) }
}
