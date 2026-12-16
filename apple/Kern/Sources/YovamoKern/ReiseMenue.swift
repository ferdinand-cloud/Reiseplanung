import Foundation

/// Inhalt des Reise-Menüs an der Reise-Kapsel der Karte (Web `tmHTML`/`tmResHTML`, 15-blatt-navigation.js, Stand 10.12.2026):
/// Welt: Als Nächstes · Freunde unterwegs · Weitere Reisen (3) · Alle Reisen › · Ziele · Neue Reise.
/// Reise gewählt: Knöpfe · Suchfeld · Freunde · Wechseln (Welt + 3 Reisen) · Alle Reisen › · Ziele · Neue Reise.
/// „Alle Reisen“ als eigene Seite: Aktuell und geplant · Beobachtet · je Jahr (vergangene).
public enum ReiseMenue {
    /// Web `tmLists`: eigene offene (`scopeNow`), eigene vergangene (`scopePast`), beobachtete (`scopeObs`)
    public struct Listen: Equatable, Sendable {
        public var jetzt: [ReiseKopf] = []
        public var vorbei: [ReiseKopf] = []
        public var beobachtet: [ReiseKopf] = []
        public init() {}
    }

    public static func listen(_ reisen: [ReiseKopf], uid: String, heute: String) -> Listen {
        var l = Listen()
        let offen = { (r: ReiseKopf) in r.status(heute: heute) != .vorbei }
        l.jetzt = ReiseKopf.sortiert(reisen.filter { offen($0) && !$0.istBeobachter(uid) }, heute: heute)
        l.vorbei = reisen.filter { !offen($0) && !$0.istBeobachter(uid) }.sorted { $0.ende > $1.ende }
        l.beobachtet = reisen.filter { $0.istBeobachter(uid) }.sorted { a, b in
            let aj = a.status(heute: heute) == .jetzt, bj = b.status(heute: heute) == .jetzt
            if aj != bj { return aj }
            return a.start > b.start
        }
        return l
    }

    /// Web `tmAllIds`: offene eigene, offene beobachtete, vergangene eigene, vergangene beobachtete
    public static func alle(_ l: Listen, heute: String) -> [ReiseKopf] {
        let offen = { (r: ReiseKopf) in r.status(heute: heute) != .vorbei }
        return l.jetzt + l.beobachtet.filter(offen) + l.vorbei + l.beobachtet.filter { !offen($0) }
    }

    /// Eine Person in „Freunde unterwegs“: geteilter Standort und/oder laufende Reise, die ich beobachte
    public struct FreundUnterwegs: Equatable, Sendable, Identifiable {
        public let uid: String
        public var position: FreundPosition?
        public var reise: ReiseKopf?
        public var id: String { uid }
    }

    /// Web `tmFriends`: erst Freunde mit sichtbarem Standort, dann Besitzer laufender beobachteter Reisen
    /// (steht jemand schon da, bekommt er die Reise dazu)
    public static func freundeUnterwegs(_ positionen: [FreundPosition], _ l: Listen, heute: String) -> [FreundUnterwegs] {
        var aus: [FreundUnterwegs] = []
        for p in positionen where !aus.contains(where: { $0.uid == p.uid }) {
            aus.append(FreundUnterwegs(uid: p.uid, position: p))
        }
        for r in l.beobachtet where !r.besitzer.isEmpty && r.status(heute: heute) == .jetzt {
            if let i = aus.firstIndex(where: { $0.uid == r.besitzer }) {
                if aus[i].reise == nil { aus[i].reise = r }
            } else {
                aus.append(FreundUnterwegs(uid: r.besitzer, reise: r))
            }
        }
        return aus
    }

    /// Web `tmNext`: laufende eigene Reise, sonst die nächste geplante (nur mit Zeitraum)
    public static func naechste(_ l: Listen, heute: String) -> ReiseKopf? {
        let mitDatum = l.jetzt.filter { ReiseKopf.istDatum($0.start) && ReiseKopf.istDatum($0.ende) }
        if let r = mitDatum.first(where: { $0.start <= heute && heute <= $0.ende }) { return r }
        return mitDatum.filter { $0.start > heute }.min { $0.start < $1.start }
    }

    /// Web: höchstens drei weitere offene Reisen (eigene, dann offene beobachtete), ohne die gezeigten
    public static func weitere(_ l: Listen, heute: String, ohne: Set<String>) -> [ReiseKopf] {
        Array((l.jetzt + l.beobachtet.filter { $0.status(heute: heute) != .vorbei }).filter { !ohne.contains($0.id) }.prefix(3))
    }

    /// Zeile „Als Nächstes“ (Web `tmHero`): „Läuft · Tag 3 von 6“ bzw. „In 5 Tagen · 2 von 6 Tagen geplant“
    public static func naechsteText(_ r: ReiseKopf, heute: String) -> String {
        let alle = tage(r.start, r.ende) + 1
        if r.start <= heute { return "Läuft · Tag \(tage(r.start, heute) + 1) von \(alle)" }
        let w = tage(heute, r.start)
        return (w == 1 ? "Morgen" : "In \(w) Tagen") + " · \(r.geplanteTage) von \(alle) Tagen geplant"
    }

    /// Gruppen der Seite „Alle Reisen“ (Web tmResHTML `all`): Aktuell und geplant · Beobachtet · Jahre (mit Anzahl)
    public struct Gruppe: Identifiable, Equatable, Sendable {
        public let titel: String
        /// Anzahl rechts in der Überschrift (nur bei Jahren)
        public let anzahl: Int?
        public let reisen: [ReiseKopf]
        public var id: String { titel }
    }

    public static func gruppen(_ l: Listen) -> [Gruppe] {
        var g: [Gruppe] = []
        if !l.jetzt.isEmpty { g.append(Gruppe(titel: "Aktuell und geplant", anzahl: nil, reisen: l.jetzt)) }
        if !l.beobachtet.isEmpty { g.append(Gruppe(titel: "Beobachtet", anzahl: nil, reisen: l.beobachtet)) }
        var jahre: [String] = [], je: [String: [ReiseKopf]] = [:]
        for r in l.vorbei {
            let j = String((r.ende.isEmpty ? r.start : r.ende).prefix(4))
            let k = j.isEmpty ? "Ohne Datum" : j
            if je[k] == nil { jahre.append(k) }
            je[k, default: []].append(r)
        }
        for j in jahre { g.append(Gruppe(titel: j, anzahl: je[j]?.count, reisen: je[j] ?? [])) }
        return g
    }

    /// Suche (Web `tmFrn`): Name und Jahr des Beginns
    public static func passt(_ r: ReiseKopf, _ suche: String) -> Bool {
        let q = suche.trimmingCharacters(in: .whitespaces).lowercased()
        guard !q.isEmpty else { return true }
        return "\(r.name) \(r.start.prefix(4))".lowercased().contains(q)
    }

    /// Untertitel im Kopf in der Welt (Web: „3 Reisen · 2 Ziele · 1 Freunde unterwegs“)
    public static func weltText(reisen: Int, ziele: Int, freunde: Int) -> String {
        [reisen == 1 ? "1 Reise" : "\(reisen) Reisen",
         ziele == 0 ? "" : ziele == 1 ? "1 Ziel" : "\(ziele) Ziele",
         freunde == 0 ? "" : "\(freunde) Freunde unterwegs"].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// Status-Wort wie `TSTAT` der Web-App
    public static func statusText(_ s: ReiseKopf.Status) -> String {
        switch s {
        case .option: "Option"
        case .geplant: "In Planung"
        case .jetzt: "Aktuell"
        case .vorbei: "Abgeschlossen"
        }
    }

    /// Anfangsbuchstaben wie `tripInitials`: zwei Wörter → zwei Buchstaben, sonst einer
    public static func kuerzel(_ name: String) -> String {
        let w = name.split(whereSeparator: { $0 == " " || $0 == "-" || $0 == "–" })
        if w.count > 1 { return (String(w[0].prefix(1)) + String(w[1].prefix(1))).uppercased() }
        return String((w.first ?? "?").prefix(1)).uppercased()
    }

    /// Pastellfarbe der Reise wie `tripColor` (eigene Farbe aus `cover.col`, sonst aus der ID)
    public static let farben: [UInt32] = [0x8DA4D0, 0x9D9BCB, 0xAC98D0, 0xD69189, 0xD8A06C, 0x7FB0B4, 0x86B496, 0xA3A3A8]
    /// frühere kräftige Farben (`CV_OLD`) zeigt die Web-App als Pastell an derselben Stelle (`cvPastel`)
    static let alteFarben: [UInt32] = [0x0A84FF, 0x5E5CE6, 0xBF5AF2, 0xFF375F, 0xFF9F0A, 0x30B0C7, 0x34C759, 0x8E8E93]
    public static func farbe(id: String, eigene: String?) -> UInt32 {
        if let e = eigene, e.hasPrefix("#"), e.count == 7, let v = UInt32(e.dropFirst(), radix: 16) {
            if let i = alteFarben.firstIndex(of: v) { return farben[i] }
            return v
        }
        var h: UInt32 = 0
        for c in id.utf16 { h = h &* 31 &+ UInt32(c) }
        return farben[Int(h % UInt32(farben.count))]
    }

    /// Tage zwischen zwei `JJJJ-MM-TT` (Web `stsDays`)
    static func tage(_ a: String, _ b: String) -> Int {
        guard let x = datum(a), let y = datum(b) else { return 0 }
        return Int((y.timeIntervalSince(x) / 86_400).rounded())
    }

    static func datum(_ s: String) -> Date? {
        guard ReiseKopf.istDatum(s) else { return nil }
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "UTC")!
        let t = s.split(separator: "-").compactMap { Int($0) }
        return k.date(from: DateComponents(year: t[0], month: t[1], day: t[2]))
    }
}
