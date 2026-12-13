import Foundation

/// Store-Pflicht Apple 1.2 (docs/STORE.md): Wortfilter, Melden, Blockieren – gleich wie die Web-App
/// (`src/teile/09n-melden.js`: UGC_BAD, UGC_SUB, ugcNorm, ugcBad, REPWHY; `09f-kontakt.js`: blkSet).
public enum Wortfilter {
    /// Grobe Beleidigungen, Hetze, Drohungen – nur als ganzes Wort.
    public static let woerter = ["arschloch", "wichser", "hurensohn", "huso", "fotze", "missgeburt", "spast", "spasti", "schlampe", "nutte", "drecksau", "kanake", "kanacke", "neger", "nigger", "nigga",
        "judensau", "untermensch", "sieg heil", "heil hitler", "vergasen", "ich bring dich um", "ich töte dich", "kill yourself", "kys", "faggot", "retard", "cunt", "motherfucker", "whore", "slut", "tranny"]
    /// Eindeutige, die auch als Wortteil zählen („Riesenarschloch“).
    public static let wortteile = ["arschloch", "wichser", "hurensohn", "missgeburt", "drecksau", "judensau", "untermensch", "motherfucker", "nigger"]
    static let ersatz: [Character: Character] = ["0": "o", "1": "i", "3": "e", "4": "a", "5": "s", "7": "t", "8": "b", "@": "a", "$": "s"]
    static let erlaubt = Set("abcdefghijklmnopqrstuvwxyzäöüß ")

    /// wie ugcNorm: klein, Zahlen-Ersatz, nur Buchstaben, 3+ gleiche Zeichen → 2, mit Leerzeichen am Rand
    public static func normiert(_ t: String) -> String {
        var s = ""
        var vorher = false
        for c in t.lowercased() {
            let z = ersatz[c] ?? c
            if erlaubt.contains(z) && z != " " { s.append(z); vorher = false }
            else if !vorher { s.append(" "); vorher = true }
        }
        var aus = ""
        var letzte: Character? = nil
        var anzahl = 0
        for c in s {
            if c == letzte { anzahl += 1 } else { letzte = c; anzahl = 1 }
            if anzahl <= 2 || c == " " { aus.append(c) }
        }
        let teile = aus.split(separator: " ", omittingEmptySubsequences: true)
        return " " + teile.joined(separator: " ") + " "
    }

    public static func anstoessig(_ t: String) -> Bool {
        let s = normiert(t)
        return woerter.contains { s.contains(" \($0) ") } || wortteile.contains { s.contains($0) }
    }

    public static let hinweis = "Das können wir so nicht veröffentlichen – bitte ohne Beleidigungen oder Hetze (Nutzungsbedingungen)."
}

/// Meldung `reports/{ich}_{ziel}` (docs/DATENMODELL.md, Regeln (22)).
public struct Meldung: Equatable, Sendable {
    public enum Art: String, Sendable { case person = "user", nachricht = "msg", kommentar = "cmt", story = "story", beitrag = "pub"
        public var titel: String {
            switch self { case .person: "Person"; case .nachricht: "Nachricht"; case .kommentar: "Kommentar"; case .story: "Story"; case .beitrag: "Beitrag" }
        }
    }
    public static let gruende = ["Belästigung oder Beleidigung", "Anstößige oder unangemessene Inhalte", "Hass, Gewalt oder Gefahr", "Spam oder Betrug", "Persönliche Daten anderer", "Sonstiges"]

    public let art: Art
    public let ziel: String
    public let besitzer: String
    public let name: String
    public let vorschau: String
    public let pfad: String

    public init(art: Art, ziel: String, besitzer: String, name: String, vorschau: String, pfad: String) {
        self.art = art; self.ziel = ziel; self.besitzer = besitzer; self.name = name; self.vorschau = vorschau; self.pfad = pfad
    }

    public static func person(_ uid: String, name: String) -> Meldung {
        Meldung(art: .person, ziel: "u~\(uid)", besitzer: uid, name: name, vorschau: "", pfad: "profiles/\(uid)")
    }
    public static func nachricht(chat: String, id: String, von: String, name: String, text: String) -> Meldung {
        Meldung(art: .nachricht, ziel: "m~\(chat)~\(id)", besitzer: von, name: name, vorschau: text, pfad: "chats/\(chat)/msgs/\(id)")
    }
    public static func kommentar(reise: String, id: String, sammlung: String = "comments", von: String, name: String, text: String) -> Meldung {
        Meldung(art: .kommentar, ziel: "c~\(reise)~\(id)", besitzer: von, name: name, vorschau: text, pfad: "trips/\(reise)/\(sammlung)/\(id)")
    }
    public static func story(besitzer: String, id: String, name: String, text: String) -> Meldung {
        Meldung(art: .story, ziel: "s~\(besitzer)~\(id)", besitzer: besitzer, name: name, vorschau: text.isEmpty ? "Story" : text, pfad: "stories/\(besitzer)/items/\(id)")
    }
    public static func beitrag(id: String, von: String, name: String, text: String) -> Meldung {
        Meldung(art: .beitrag, ziel: id, besitzer: von, name: name, vorschau: text, pfad: "pub/\(id)")
    }

    public func dokId(ich: String) -> String { "\(ich)_\(ziel)" }

    /// Felder genau wie repGo (Regeln: hasOnly by,target,owner,reason,n,at,k,ref; Längen gekürzt)
    public func felder(ich: String, grund: Int, at: Int64) -> [String: Any] {
        var d: [String: Any] = [
            "by": ich,
            "target": String(ziel.prefix(300)),
            "owner": String(besitzer.prefix(128)),
            "reason": Self.gruende.indices.contains(grund) ? Self.gruende[grund] : "Sonstiges",
            "n": String((vorschau.isEmpty ? name : vorschau).prefix(200)),
            "at": at,
            "k": art.rawValue,
        ]
        if !pfad.isEmpty { d["ref"] = String(pfad.prefix(300)) }
        return d
    }
}

/// Blockieren `blocks/{ich}_{person}` = {by, to, at, name ≤ 60}; dazu beide `follows/{a}_{b}` löschen.
public enum Blockieren {
    public static func dokId(ich: String, person: String) -> String { "\(ich)_\(person)" }
    public static func folgen(ich: String, person: String) -> [String] { ["\(ich)_\(person)", "\(person)_\(ich)"] }
    public static func felder(ich: String, person: String, name: String, at: Int64) -> [String: Any] {
        ["by": ich, "to": person, "at": at, "name": String(name.prefix(60))]
    }
}
