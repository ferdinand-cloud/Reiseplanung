import Foundation

/// Standort mit Mitreisenden teilen (Web: locTargets/locShare/drawLocs in src/teile/07-ziele-suche.js).
/// Ziel: `trips/{id}/loc/{uid}` mit `{la, lo, acc, at, name}`; lesen dürfen alle der Reise (Regeln: tripMember).
public enum MitreisendeLogik {
    /// Reisen, an die der eigene Standort geht (Web locTargets): eigene Rolle nicht Beobachter, kein Ziel-Eintrag,
    /// gemeinsam (mehr als ein Mitglied oder Beobachter) und heute zwischen Beginn − 1 Tag und Ende + 1 Tag.
    public static func ziele(_ reisen: [ReiseKopf], uid: String, jetzt: Date = Date(), kalender: Calendar = .current) -> [String] {
        reisen.filter { r in
            guard !r.geloescht, !r.istZiel, !r.archiviert, !r.istBeobachter(uid) else { return false }
            let ohneMich = r.beobachter.filter { $0 != uid }
            guard r.mitglieder.count > 1 || !ohneMich.isEmpty else { return false }
            if ReiseKopf.istDatum(r.start), ReiseKopf.istDatum(r.ende),
               let a = tag(r.start, kalender), let e = tag(r.ende, kalender) {
                let von = a.addingTimeInterval(-86_400)
                let bis = (kalender.date(byAdding: .day, value: 1, to: e) ?? e).addingTimeInterval(86_400)
                if jetzt < von || jetzt >= bis { return false }
            }
            return true
        }.map(\.id)
    }

    private static func tag(_ s: String, _ k: Calendar) -> Date? {
        let t = s.split(separator: "-").compactMap { Int($0) }
        guard t.count == 3 else { return nil }
        return k.date(from: DateComponents(year: t[0], month: t[1], day: t[2]))
    }

    /// Letzter Schreibstand
    public struct Stand: Sendable, Equatable {
        public var zeit: Double = 0
        public var breite: Double?
        public var laenge: Double?
        public init() {}
    }

    /// Schreiben wie Web locShare: höchstens alle 8 s; innerhalb von 20 s nur bei ≥ 25 m Bewegung.
    /// `erzwingen` (Privatsphäre aus, Rückkehr in die App, alle 5 Min.) schreibt sofort.
    public static func senden(stand: Stand, breite: Double, laenge: Double, jetzt: Double, erzwingen: Bool = false) -> Bool {
        if erzwingen { return true }
        let seit = jetzt - stand.zeit
        if seit < 8_000 { return false }
        if seit < 20_000, let la = stand.breite, let lo = stand.laenge,
           StandortLogik.entfernung(la, lo, breite, laenge) < 25 { return false }
        return true
    }

    /// Gespeicherter Eintrag (5 Nachkommastellen ≈ 1 m wie Web)
    public static func eintrag(breite: Double, laenge: Double, genauigkeit: Double, jetzt: Double, name: String) -> [String: Any] {
        let r = { (v: Double) in (v * 100_000).rounded() / 100_000 }
        return ["la": r(breite), "lo": r(laenge), "acc": Int(max(0, genauigkeit).rounded()), "at": jetzt, "name": name]
    }

    /// Position einer anderen Person aus `loc/{uid}`
    public struct Position: Sendable, Equatable, Identifiable {
        public let uid: String
        public let breite: Double
        public let laenge: Double
        public let um: Double
        public let name: String
        public var id: String { uid }
        public init(uid: String, breite: Double, laenge: Double, um: Double, name: String) {
            self.uid = uid; self.breite = breite; self.laenge = laenge; self.um = um; self.name = name
        }

        /// Älter als 10 Minuten → blasser (Web opacity .6)
        public func alt(jetzt: Double) -> Bool { jetzt - um > 600_000 }
    }

    /// Dokument lesen; ohne Lage/Zeit oder älter als 45 Minuten → nil (Web drawLocs)
    public static func position(uid: String, daten: [String: Any], jetzt: Double) -> Position? {
        func zahl(_ k: String) -> Double? { (daten[k] as? NSNumber)?.doubleValue }
        guard let la = zahl("la"), let lo = zahl("lo"), let at = zahl("at"), la != 0 || lo != 0,
              Lage.gueltig(la, bis: 90) != nil, Lage.gueltig(lo, bis: 180) != nil,
              jetzt - at <= 45 * 60_000 else { return nil }
        return Position(uid: uid, breite: la, laenge: lo, um: at, name: daten["name"] as? String ?? "")
    }

    /// „gerade eben“ · „vor 5 Min.“ · „vor 2 Std.“ (Web locAgo)
    public static func vor(_ um: Double, jetzt: Double) -> String {
        let m = Int(sicher: ((jetzt - um) / 60_000).rounded())
        if m < 1 { return "gerade eben" }
        if m < 60 { return "vor \(m) Min." }
        return "vor \(Int((Double(m) / 60).rounded())) Std."
    }
}
