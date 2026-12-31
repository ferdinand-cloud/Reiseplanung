import Foundation

// Standort mit Freunden teilen – Logik ohne Firebase/Oberfläche (Web-Vorbild: src/teile/23-freunde-standort.js, Regeln 16).
// Daten: fl/{empfänger}/von/{absender} = {la, lo, g:'e'|'c', city, at (Serverzeit), ex (Ablauf ≤ 25 Std.)},
//        flcfg/{uid} = {on, dur, bis, pause, nf, je:{uid:'e'|'c'|'off'}, show, hid:{uid: true | Zeitpunkt in ms}, at}.
// Zeitpunkte hier immer in Millisekunden seit 1970 (wie die Web-App); die App wandelt Firestore-Timestamps vorher um.

/// Wie genau eine Person dich sieht
public enum StandortGenauigkeit: String, Sendable, CaseIterable {
    case genau = "e", stadt = "c", aus = "off"

    public var titel: String {
        switch self {
        case .genau: "Genau"
        case .stadt: "Stadt"
        case .aus: "Aus"
        }
    }
}

/// Wie lange geteilt wird (`dur`)
public enum StandortDauer: String, Sendable, CaseIterable {
    case stunde = "1h", heute = "heute", immer = "immer"

    public var titel: String {
        switch self {
        case .stunde: "1 Std."
        case .heute: "Heute"
        case .immer: "Immer"
        }
    }
}

/// Eigene Einstellungen (`flcfg/{uid}`)
public struct StandortEinstellung: Sendable, Equatable {
    public var an = false
    public var dauer: StandortDauer = .immer
    /// Ende des Teilens (ms), nil = ohne Ende
    public var bis: Double?
    /// pausiert bis (ms)
    public var pause: Double?
    /// was Freunde ohne eigene Auswahl sehen (Standard Aus)
    public var neueFreunde: StandortGenauigkeit = .aus
    public var je: [String: StandortGenauigkeit] = [:]
    /// Freunde auf der Karte zeigen (nur eigene Anzeige)
    public var zeigen = true
    /// auf der eigenen Karte ausgeblendete Freunde (bis man es ändert, `hid[uid] = true`)
    public var ausgeblendet: Set<String> = []
    /// befristet ausgeblendet (Ferdinand 20.12.2026): `hid[uid]` = Zeitpunkt in ms, bis zu dem die Person ausgeblendet bleibt
    public var ausgeblendetBis: [String: Double] = [:]

    public init() {}

    /// Aus Firestore-Feldern; `bis`/`pause` bereits als ms (Double) oder fehlend.
    public init(felder d: [String: Any]) {
        an = d["on"] as? Bool ?? false
        dauer = StandortDauer(rawValue: d["dur"] as? String ?? "") ?? .immer
        bis = Self.zahl(d["bis"])
        pause = Self.zahl(d["pause"])
        neueFreunde = (d["nf"] as? String) == "c" ? .stadt : .aus
        for (u, w) in d["je"] as? [String: Any] ?? [:] {
            if let s = w as? String, let g = StandortGenauigkeit(rawValue: s) { je[u] = g }
        }
        if let s = d["show"] as? Bool { zeigen = s }
        for (u, w) in d["hid"] as? [String: Any] ?? [:] {
            if let b = w as? Bool { if b { ausgeblendet.insert(u) } } else if let x = Self.zahl(w) { ausgeblendetBis[u] = x }
        }
    }

    /// Gerade ausgeblendet: dauerhaft oder die Frist läuft noch
    public func istAusgeblendet(_ uid: String, jetzt: Double) -> Bool {
        ausgeblendet.contains(uid) || (ausgeblendetBis[uid] ?? 0) > jetzt
    }

    /// Alle gerade Ausgeblendeten (abgelaufene Fristen zählen nicht mehr)
    public func ausgeblendete(jetzt: Double) -> Set<String> {
        ausgeblendet.union(ausgeblendetBis.filter { $0.value > jetzt }.keys)
    }

    static func zahl(_ v: Any?) -> Double? {
        if let n = v as? NSNumber { let x = n.doubleValue; return x > 0 ? x : nil }
        return nil
    }

    /// eingeschaltet und Dauer nicht abgelaufen (wie die Regel flOn)
    public func aktiv(jetzt: Double) -> Bool { an && (bis == nil || bis! > jetzt) }

    /// pausiert bis (ms) oder nil
    public func pausiertBis(jetzt: Double) -> Double? {
        guard let p = pause, p > jetzt else { return nil }
        return p
    }

    public func genauigkeit(_ uid: String) -> StandortGenauigkeit { je[uid] ?? neueFreunde }

    /// Freunde, die eine Kopie bekommen, mit Genauigkeit
    public func empfaenger(freunde: [String]) -> [String: StandortGenauigkeit] {
        var r: [String: StandortGenauigkeit] = [:]
        for f in freunde {
            let g = genauigkeit(f)
            if g != .aus { r[f] = g }
        }
        return r
    }
}

/// Wie lange eine Person auf der eigenen Karte ausgeblendet wird (Web FRL_HID, Ferdinand 20.12.2026)
public enum AusblendDauer: String, Sendable, CaseIterable {
    case stunde = "1h", heute = "heute", woche = "woche", immer = "immer"

    public var titel: String {
        switch self {
        case .stunde: "1 Stunde"
        case .heute: "Bis heute Abend"
        case .woche: "1 Woche"
        case .immer: "Bis ich es ändere"
        }
    }

    /// Ende der Frist in ms, nil = bis man es ändert (`hid[uid] = true`)
    public func bis(jetzt: Date, kalender: Calendar = .current) -> Double? {
        switch self {
        case .stunde: (jetzt.timeIntervalSince1970 + 3600) * 1000
        case .heute: (kalender.startOfDay(for: jetzt).timeIntervalSince1970 + 86_399) * 1000
        case .woche: (jetzt.timeIntervalSince1970 + 7 * 86_400) * 1000
        case .immer: nil
        }
    }
}

/// Position eines Freundes aus dem eigenen Briefkasten
public struct FreundPosition: Sendable, Equatable, Identifiable {
    public let uid: String
    public let breite: Double
    public let laenge: Double
    public let genauigkeit: StandortGenauigkeit
    public let stadt: String
    /// Zeitpunkt (ms)
    public let um: Double
    /// Ablauf (ms), 0 = unbekannt
    public let ablauf: Double
    public var id: String { uid }

    public init(uid: String, breite: Double, laenge: Double, genauigkeit: StandortGenauigkeit, stadt: String, um: Double, ablauf: Double) {
        self.uid = uid; self.breite = breite; self.laenge = laenge
        self.genauigkeit = genauigkeit; self.stadt = stadt; self.um = um; self.ablauf = ablauf
    }

    /// Aus Firestore-Feldern, `at`/`ex` bereits als ms. nil bei unbrauchbaren Daten.
    public init?(uid: String, felder d: [String: Any]) {
        guard let la = (d["la"] as? NSNumber)?.doubleValue, let lo = (d["lo"] as? NSNumber)?.doubleValue,
              la.isFinite, lo.isFinite, abs(la) <= 90, abs(lo) <= 180,
              let at = StandortEinstellung.zahl(d["at"]) else { return nil }
        self.init(uid: uid, breite: la, laenge: lo, genauigkeit: (d["g"] as? String) == "e" ? .genau : .stadt,
                  stadt: d["city"] as? String ?? "", um: at, ablauf: StandortEinstellung.zahl(d["ex"]) ?? 0)
    }
}

/// Was in fl/{freund}/von/{ich} geschrieben wird (ohne at/ex, die setzt die App mit Serverzeit)
public struct StandortEintrag: Sendable, Equatable {
    public let breite: Double
    public let laenge: Double
    public let genauigkeit: StandortGenauigkeit
    public let stadt: String
}

public enum StandortLogik {
    /// „Gerade auf Reise“ im Menü einer Person (Web frlTripOf): laufende Reise, bei der sie mitreist und die ich sehen darf
    public static func reiseVon(_ uid: String, reisen: [ReiseKopf], heute: String) -> ReiseKopf? {
        reisen.first { !$0.istZiel && !$0.geloescht && $0.mitglieder.contains(uid) && $0.status(heute: heute) == .jetzt }
    }

    /// „Tag 3 von 6“ (Web frlTripSub): Tag der Reise heute und ihre Länge; nil ohne gültigen Zeitraum
    public static func tagVon(start: String, ende: String, heute: String) -> (tag: Int, von: Int)? {
        guard let a = tagZahl(start), let b = tagZahl(ende), let h = tagZahl(heute), b >= a else { return nil }
        let n = b - a + 1
        return (min(n, max(1, h - a + 1)), n)
    }

    /// Tage seit 1970 für „JJJJ-MM-TT“
    static func tagZahl(_ s: String) -> Int? {
        let t = s.split(separator: "-").compactMap { Int($0) }
        guard t.count == 3 else { return nil }
        var c = DateComponents(); c.year = t[0]; c.month = t[1]; c.day = t[2]
        var k = Calendar(identifier: .gregorian)
        k.timeZone = TimeZone(identifier: "UTC") ?? .current
        guard let d = k.date(from: c) else { return nil }
        return Int((d.timeIntervalSince1970 / 86_400).rounded())
    }

    /// Kapsel „Du teilst: …“ im Menü einer Person (Web frlShareLbl): Text und ob gerade wirklich gesendet wird
    public static func teilenText(_ e: StandortEinstellung, fuer uid: String, jetzt: Double, verborgen: Bool = false) -> (text: String, an: Bool) {
        let g = e.genauigkeit(uid)
        guard e.aktiv(jetzt: jetzt), g != .aus else { return ("Du teilst nicht", false) }
        let halt = e.pausiertBis(jetzt: jetzt) != nil || verborgen
        return ("Du teilst: \(g.titel)" + (halt ? " · pausiert" : ""), !halt)
    }

    /// Kopie läuft nach 24 Std. ohne Aktualisierung ab (Regel: höchstens 25 Std.)
    public static let ablauf: Double = 86_400_000

    /// Stadt-Genauigkeit: auf 0,05° (~5 km) gerundet – die Regel prüft genau das
    public static func runden(_ x: Double) -> Double { (x * 20).rounded() / 20 }

    /// 5 Nachkommastellen (~1 m) für „Genau“, wie `toFixed(5)`
    public static func fuenf(_ x: Double) -> Double { (x * 100_000).rounded() / 100_000 }

    /// Ende des Teilens für eine Dauer (`frlBisFor`); nil = immer
    public static func bis(_ dauer: StandortDauer, jetzt: Date, kalender: Calendar = .current) -> Date? {
        switch dauer {
        case .stunde: return jetzt.addingTimeInterval(3600)
        case .heute:
            var t = kalender.dateComponents([.year, .month, .day], from: jetzt)
            t.hour = 23; t.minute = 59; t.second = 59
            return kalender.date(from: t)
        case .immer: return nil
        }
    }

    /// Entfernung in Metern (Haversine)
    public static func entfernung(_ la1: Double, _ lo1: Double, _ la2: Double, _ lo2: Double) -> Double {
        let r = 6_371_000.0, p = Double.pi / 180
        let dla = (la2 - la1) * p, dlo = (lo2 - lo1) * p
        let a = sin(dla / 2) * sin(dla / 2) + cos(la1 * p) * cos(la2 * p) * sin(dlo / 2) * sin(dlo / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    /// Eintrag für einen Empfänger. Bei „Stadt“ wird der genaue Wert nie gespeichert.
    /// `nurUngefaehr`: das iPhone liefert nur den ungefähren Standort → alle bekommen höchstens die Stadt.
    public static func eintrag(breite: Double, laenge: Double, genauigkeit: StandortGenauigkeit,
                               stadt: String, bezirk: String, nurUngefaehr: Bool = false) -> StandortEintrag? {
        let g: StandortGenauigkeit = nurUngefaehr && genauigkeit == .genau ? .stadt : genauigkeit
        switch g {
        case .aus: return nil
        case .genau:
            let ort = [stadt, bezirk].filter { !$0.isEmpty }.joined(separator: ", ")
            return StandortEintrag(breite: fuenf(breite), laenge: fuenf(laenge), genauigkeit: .genau, stadt: String(ort.prefix(120)))
        case .stadt:
            return StandortEintrag(breite: runden(breite), laenge: runden(laenge), genauigkeit: .stadt, stadt: String(stadt.prefix(120)))
        }
    }

    /// Stand des letzten Sendens
    public struct Sendestand: Sendable, Equatable {
        public var zeit: Double = 0
        public var signatur = ""
        public var breite: Double?
        public var laenge: Double?
        public init() {}
    }

    public static func signatur(_ e: [String: StandortGenauigkeit]) -> String {
        e.keys.sorted().map { "\($0)=\(e[$0]!.rawValue)" }.joined(separator: ",")
    }

    /// Senden? Höchstens alle 2 Min.; sonst bei Bewegung > 300 m (genau) bzw. Wechsel der 0,05°-Zelle (Stadt), spätestens alle 15 Min.
    /// Geänderte Empfänger/Genauigkeit oder `erzwingen` senden sofort.
    public static func senden(stand s: Sendestand, empfaenger: [String: StandortGenauigkeit],
                              breite: Double, laenge: Double, jetzt: Double, erzwingen: Bool = false) -> Bool {
        if empfaenger.isEmpty { return false }
        let geaendert = signatur(empfaenger) != s.signatur
        if geaendert || erzwingen { return true }
        if jetzt - s.zeit < 120_000 { return false }
        guard let la0 = s.breite, let lo0 = s.laenge else { return true }
        let mitGenau = empfaenger.values.contains(.genau)
        let bewegt = mitGenau
            ? entfernung(la0, lo0, breite, laenge) > 300
            : (runden(la0) != runden(breite) || runden(lo0) != runden(laenge))
        return bewegt || jetzt - s.zeit >= 15 * 60_000
    }

    /// Sichtbare Freunde: noch befreundet, nicht abgelaufen, jünger als 24 Std., nicht ausgeblendet (außer `alle`)
    public static func sichtbar(_ liste: [FreundPosition], freunde: Set<String>, ausgeblendet: Set<String>,
                                jetzt: Double, alle: Bool = false) -> [FreundPosition] {
        liste.filter { v in
            freunde.contains(v.uid) && (v.ablauf == 0 || v.ablauf > jetzt) && jetzt - v.um < ablauf
                && (alle || !ausgeblendet.contains(v.uid))
        }
    }

    /// Gruppe nah beieinander liegender Freunde (neueste Position vorn)
    public struct Gruppe: Sendable, Equatable, Identifiable {
        public var mitglieder: [FreundPosition]
        public var breite: Double { mitglieder[0].breite }
        public var laenge: Double { mitglieder[0].laenge }
        public var id: String { mitglieder.map(\.uid).joined(separator: "+") }
    }

    /// Bündeln: Freunde, die näher als `abstand` Meter an der ersten Person einer Gruppe liegen, kommen in diese Gruppe.
    /// `abstand` ergibt sich aus der Kartenbreite (≈ 40 pt auf dem Bildschirm, wie die Web-App).
    public static func buendeln(_ liste: [FreundPosition], abstand: Double) -> [Gruppe] {
        var g: [Gruppe] = []
        for v in liste.sorted(by: { $0.um > $1.um }) {
            if let i = g.firstIndex(where: { entfernung($0.breite, $0.laenge, v.breite, v.laenge) < abstand }) {
                g[i].mitglieder.append(v)
            } else {
                g.append(Gruppe(mitglieder: [v]))
            }
        }
        return g
    }

    /// „gerade eben“, „vor 5 Min.“, „vor 2 Std.“, „gestern“
    public static func vorZeit(_ um: Double, jetzt: Double) -> String {
        let m = Int(sicher: ((jetzt - um) / 60_000).rounded())
        if m < 1 { return "gerade eben" }
        if m < 60 { return "vor \(m) Min." }
        if m < 24 * 60 { return "vor \(Int((Double(m) / 60).rounded())) Std." }
        return "gestern"
    }

    /// „< 1 km“, „3,4 km“, „120 km“
    public static func kmText(_ meter: Double, meilen: Bool = Einheiten.meilen) -> String {
        if meilen { return meter < 1609 ? "< 1 mi" : Einheiten.meilenText(meter) }
        let d = meter / 1000
        if d < 1 { return "< 1 km" }
        if d < 10 { return String(format: "%.1f km", d).replacingOccurrences(of: ".", with: ",") }
        return "\(Int(sicher: d.rounded())) km"
    }

    /// Text zum eigenen Teilen: „Aus“, „Pausiert bis 14:05“, „An · 3 Freunde · bis 18:00“
    public static func zusammenfassung(_ e: StandortEinstellung, freunde: [String], jetzt: Double, uhr: (Double) -> String) -> String {
        guard e.aktiv(jetzt: jetzt) else { return "Aus" }
        if let p = e.pausiertBis(jetzt: jetzt) { return "Pausiert bis \(uhr(p))" }
        let n = e.empfaenger(freunde: freunde).count
        let dauer = e.bis == nil ? "immer" : e.dauer == .heute ? "bis heute Abend" : "bis \(uhr(e.bis!))"
        return ["An", n == 1 ? "1 Freund" : "\(n) Freunde", dauer].joined(separator: " · ")
    }
}
