import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (neue Kern-Datei, apple/ZUSTAENDIGKEIT.md).

/// Eine Zeile aus `follows/{von}_{an}` (docs/DATENMODELL.md › Personen)
public struct Folgen: Sendable, Equatable {
    public let von: String
    public let an: String
    /// `'req'` = Anfrage, `'ok'` oder fehlt = angenommen
    public let stand: String
    public let um: Double
    /// E-Mail der Person `von` (`fromEmail`), für Einladungen in Reisen (`FR.friends[].email`)
    public let vonMail: String

    public init(von: String, an: String, stand: String = "", um: Double = 0, vonMail: String = "") {
        self.von = von
        self.an = an
        self.stand = stand
        self.um = um
        self.vonMail = vonMail.lowercased()
    }

    public init(felder v: [String: Any]) {
        von = v["from"] as? String ?? ""
        an = v["to"] as? String ?? ""
        stand = v["st"] as? String ?? ""
        um = (v["at"] as? NSNumber)?.doubleValue ?? 0
        vonMail = (v["fromEmail"] as? String ?? "").lowercased()
    }

    var angenommen: Bool { stand != "req" }
}

/// Freunde und Anfragen wie `frWatch`/`frState` in der Web-App (04-konto-freunde.js):
/// Freunde = beide Dokumente angenommen. Jedes einseitige Dokument ist eine offene Anfrage an die andere Person.
public struct Freundeskreis: Sendable, Equatable {
    public enum Beziehung: Sendable, Equatable {
        case keine, freund, anfrageAnMich, angefragt
    }

    public private(set) var freunde: [String] = []
    public private(set) var anMich: [String] = []
    public private(set) var vonMir: [String] = []
    /// E-Mail je Freund (aus `fromEmail` seines Dokuments an mich), fehlt bei alten Dokumenten
    public private(set) var mails: [String: String] = [:]

    public init() {}

    /// - Parameters:
    ///   - zuMir: Dokumente mit `to == ich`
    ///   - vonMir: Dokumente mit `from == ich`
    public init(zuMir: [Folgen], vonMir rausgehend: [Folgen]) {
        let rein = Set(zuMir.filter(\.angenommen).map(\.von))
        let raus = Set(rausgehend.filter(\.angenommen).map(\.an))
        let istFreund: (String) -> Bool = { rein.contains($0) && raus.contains($0) }
        freunde = Self.eindeutig(zuMir.filter { istFreund($0.von) }.map(\.von))
        for f in zuMir where istFreund(f.von) && !f.vonMail.isEmpty { mails[f.von] = f.vonMail }
        anMich = Self.eindeutig(zuMir.sorted { $0.um > $1.um }.filter { !istFreund($0.von) }.map(\.von))
        let anMichSet = Set(anMich)
        vonMir = Self.eindeutig(rausgehend.filter { !istFreund($0.an) && !anMichSet.contains($0.an) }.map(\.an))
    }

    public func beziehung(_ uid: String) -> Beziehung {
        if freunde.contains(uid) { return .freund }
        if anMich.contains(uid) { return .anfrageAnMich }
        if vonMir.contains(uid) { return .angefragt }
        return .keine
    }

    private static func eindeutig(_ l: [String]) -> [String] {
        var g = Set<String>()
        return l.filter { !$0.isEmpty && g.insert($0).inserted }
    }
}

/// Abonnieren wie die Web-App (04-konto-freunde.js `ABO`, `aboOn`, `aboSet`, `aboSync`):
/// `abos/{ich}` = {c: abonnierte Creator (keine Freunde), off: Freunde, die ich NICHT abonniert habe,
/// cnt: Creator, bei denen ich in der Abonnenten-Zahl mitgezählt bin}. Nur ich lese das Dokument.
/// Freunde sind standardmäßig abonniert; Nicht-Freunde lassen sich nur abonnieren, wenn sie ein Creator-Konto haben.
public struct Abos: Sendable, Equatable {
    public var creator: [String] = []
    public var aus: [String] = []
    public var gezaehlt: [String] = []

    public init(creator: [String] = [], aus: [String] = [], gezaehlt: [String] = []) {
        self.creator = creator; self.aus = aus; self.gezaehlt = gezaehlt
    }

    public init(felder v: [String: Any]?) {
        let l: (String) -> [String] = { k in (v?[k] as? [Any] ?? []).compactMap { $0 as? String }.filter { !$0.isEmpty } }
        creator = l("c"); aus = l("off"); gezaehlt = l("cnt")
    }

    public func felder(jetzt: Int64) -> [String: Any] { ["c": creator, "off": aus, "cnt": gezaehlt, "at": jetzt] }

    /// `aboOn`
    public func an(_ u: String, freund: Bool) -> Bool { freund ? !aus.contains(u) : creator.contains(u) }

    /// `aboSet`; nil = nicht erlaubt (kein Freund und kein Creator)
    public func setzen(_ u: String, an: Bool, freund: Bool, istCreator: Bool) -> Abos? {
        var n = self
        if freund {
            n.aus.removeAll { $0 == u }
            if !an { n.aus.append(u) }
        } else {
            if an && !istCreator { return nil }
            n.creator.removeAll { $0 == u }
            if an { n.creator.append(u) }
        }
        return n
    }

    /// Nach dem Annehmen einer Freundschaft: neue Freunde sind abonniert
    public func freundAngenommen(_ u: String) -> Abos {
        var n = self
        n.aus.removeAll { $0 == u }
        return n
    }

    /// Abonnierte Creator ohne Freundschaft (`aboCreators`)
    public func creatorOhneFreundschaft(freunde: [String]) -> [String] { creator.filter { !freunde.contains($0) } }

    /// `aboSync`: wo die Abonnenten-Zahl +1 bzw. −1 braucht (nur Abos ohne Freundschaft zählen; `istCreator` = Creator-Konto bestätigt)
    public func zaehlen(freunde: [String], istCreator: (String) -> Bool) -> (plus: [String], minus: [String]) {
        let kand = Set(creatorOhneFreundschaft(freunde: freunde))
        let plus = kand.filter { istCreator($0) && !gezaehlt.contains($0) }.sorted()
        let minus = gezaehlt.filter { !kand.contains($0) }
        return (plus, minus)
    }
}
