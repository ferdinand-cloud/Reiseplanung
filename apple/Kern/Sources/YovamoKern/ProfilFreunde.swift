import Foundation

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (neue Kern-Datei, apple/ZUSTAENDIGKEIT.md).

/// Eine Zeile aus `follows/{von}_{an}` (docs/DATENMODELL.md › Personen)
public struct Folgen: Sendable, Equatable {
    public let von: String
    public let an: String
    /// `'req'` = Anfrage, `'ok'` oder fehlt = angenommen
    public let stand: String
    public let um: Double

    public init(von: String, an: String, stand: String = "", um: Double = 0) {
        self.von = von
        self.an = an
        self.stand = stand
        self.um = um
    }

    public init(felder v: [String: Any]) {
        von = v["from"] as? String ?? ""
        an = v["to"] as? String ?? ""
        stand = v["st"] as? String ?? ""
        um = (v["at"] as? NSNumber)?.doubleValue ?? 0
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

    public init() {}

    /// - Parameters:
    ///   - zuMir: Dokumente mit `to == ich`
    ///   - vonMir: Dokumente mit `from == ich`
    public init(zuMir: [Folgen], vonMir rausgehend: [Folgen]) {
        let rein = Set(zuMir.filter(\.angenommen).map(\.von))
        let raus = Set(rausgehend.filter(\.angenommen).map(\.an))
        let istFreund: (String) -> Bool = { rein.contains($0) && raus.contains($0) }
        freunde = Self.eindeutig(zuMir.filter { istFreund($0.von) }.map(\.von))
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
