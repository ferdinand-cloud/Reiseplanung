import Foundation

// Startseite je nach Lage – Logik ohne Firebase/Oberfläche.
// Web-Vorbild: src/teile/19b-willkommen.js (stsPick, stsWeltIds) und 19c-beobachter-start.js (obsNew, obsLast, obsZiel, obsWxTxt).
// ENTSCHIEDEN Ferdinand 08.12.2026: keine Reise bald = Welt, bis 14 Tage vor einer Reise = Reise, auf Reise = Tag;
// Beobachter 10.12.2026: laufende beobachtete Reise = Lebenszeichen („folge“), ≤ 3 Tage davor „bald“, ≤ 2 Tage danach „zurück“.

public enum StartModus: String, Sendable, Equatable {
    case tag, folge, reise, bald, zurueck, welt
}

public struct StartWahl: Sendable, Equatable {
    public let modus: StartModus
    /// betroffene Reise („welt“: Reise, zu der sich der Globus dreht; kann leer sein)
    public let id: String
    /// bei „folge“: eigene Reise, die in ≤ 14 Tagen beginnt (kleine Zeile darunter)
    public let eigene: String?

    public init(modus: StartModus, id: String, eigene: String? = nil) {
        self.modus = modus; self.id = id; self.eigene = eigene
    }
}

public enum StartLage {
    /// Startseite erst nach 5 Std. Pause, sonst „dort, wo ich aufgehört habe“
    public static let pause: Double = 5 * 3_600_000
    public static let nah = 14, bald = 3, zurueck = 2

    /// Nach einer längeren Pause (oder ohne gemerkten Zeitpunkt) gilt die Startseite
    public static func nachPause(verlassen: Double?, jetzt: Double) -> Bool {
        guard let v = verlassen, v > 0 else { return true }
        return jetzt - v >= pause
    }

    /// Tage von a bis b (JJJJ-MM-TT), 0 bei ungültigem Datum
    public static func tage(_ a: String, _ b: String) -> Int {
        guard let x = Tag.datum(a), let y = Tag.datum(b) else { return 0 }
        return Int((y.timeIntervalSince(x) / 86_400).rounded())
    }

    static func mitDatum(_ r: ReiseKopf) -> Bool { ReiseKopf.istDatum(r.start) && ReiseKopf.istDatum(r.ende) }

    /// Lage wählen (`stsPick`). `neu`: Anzahl Neues je beobachteter Reise (mehr Neues zuerst).
    public static func waehlen(_ reisen: [ReiseKopf], ich: String, heute: String, gewaehlt: String? = nil,
                               neu: (String) -> Int = { _ in 0 }) -> StartWahl? {
        let alle = ReiseKopf.sichtbar(reisen)
        if alle.isEmpty { return nil }
        let ids = alle.filter(mitDatum)
        let eigene = ids.filter { !$0.istBeobachter(ich) }, fremde = ids.filter { $0.istBeobachter(ich) }
        let laeuft = { (r: ReiseKopf) in r.start <= heute && heute <= r.ende }

        let lauf = eigene.filter(laeuft)
        if !lauf.isEmpty {
            let id = lauf.contains { $0.id == gewaehlt } ? gewaehlt! : lauf.sorted { $0.start > $1.start }[0].id
            return StartWahl(modus: .tag, id: id)
        }
        let kommend = eigene.filter { $0.start > heute }.sorted { $0.start < $1.start }
        let nahe = kommend.first.flatMap { tage(heute, $0.start) <= nah ? $0.id : nil }

        let flauf = fremde.filter(laeuft)
        if !flauf.isEmpty {
            let s = flauf.sorted { a, b in
                let na = neu(a.id), nb = neu(b.id)
                if na != nb { return na > nb }
                if (a.id == gewaehlt) != (b.id == gewaehlt) { return a.id == gewaehlt }
                return a.start > b.start
            }
            return StartWahl(modus: .folge, id: s[0].id, eigene: nahe)
        }
        if let nahe { return StartWahl(modus: .reise, id: nahe) }
        let fbald = fremde.filter { let w = tage(heute, $0.start); return w > 0 && w <= bald }.sorted { $0.start < $1.start }
        if let b = fbald.first { return StartWahl(modus: .bald, id: b.id) }
        let fzurueck = fremde.filter { let w = tage($0.ende, heute); return w > 0 && w <= zurueck }.sorted { $0.ende > $1.ende }
        if let z = fzurueck.first { return StartWahl(modus: .zurueck, id: z.id) }
        let vorbei = eigene.filter { $0.ende < heute }.sorted { $0.ende > $1.ende }
        return StartWahl(modus: .welt, id: kommend.first?.id ?? vorbei.first?.id ?? "")
    }

    /// Reisen für „Die Welt“ (`stsWeltIds`): laufende, kommende (nächste zuerst), vergangene (jüngste zuerst), ohne Datum;
    /// eigene vor beobachteten.
    public static func weltReisen(_ reisen: [ReiseKopf], ich: String, heute: String) -> [ReiseKopf] {
        let alle = ReiseKopf.sichtbar(reisen)
        let lauf = alle.filter { mitDatum($0) && $0.start <= heute && heute <= $0.ende }.sorted { $0.start > $1.start }
        let kommend = alle.filter { mitDatum($0) && $0.start > heute }.sorted { $0.start < $1.start }
        let vorbei = alle.filter { mitDatum($0) && $0.ende < heute }.sorted { $0.ende > $1.ende }
        let ohne = alle.filter { !mitDatum($0) }
        let l = lauf + kommend + vorbei + ohne
        return l.filter { !$0.istBeobachter(ich) } + l.filter { $0.istBeobachter(ich) }
    }

    /// Kapsel auf der Bildkarte: „Läuft gerade“, „Morgen“, „In 5 Tagen“, „Mai 2027“, „Ohne Datum“
    public static func kapsel(_ r: ReiseKopf, heute: String) -> String {
        guard mitDatum(r) else { return "Ohne Datum" }
        if r.start <= heute && heute <= r.ende { return "Läuft gerade" }
        let w = tage(heute, r.start)
        if w == 1 { return "Morgen" }
        if w > 1 && w <= 60 { return "In \(w) Tagen" }
        return "\(monat(r.start)) \(r.start.prefix(4))"
    }

    static let monate = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
    static let wochentage = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]

    static func monat(_ s: String) -> String {
        let m = Int(s.dropFirst(5).prefix(2)) ?? 1
        return monate[max(0, min(11, m - 1))]
    }

    /// „3.–9. Dez.“, „28. Dez. – 4. Jan. 2027“ (`stsRange`)
    public static func zeitraum(_ start: String, _ ende: String, heute: String) -> String {
        guard ReiseKopf.istDatum(start), ReiseKopf.istDatum(ende) else { return "" }
        let ta = Int(start.suffix(2)) ?? 0, tb = Int(ende.suffix(2)) ?? 0
        let ma = String(monat(start).prefix(3)), mb = String(monat(ende).prefix(3))
        let jahr = ende.prefix(4) != heute.prefix(4) ? " \(ende.prefix(4))" : ""
        if start.prefix(7) == ende.prefix(7) {
            return start == ende ? "\(ta). \(mb)\(jahr)" : "\(ta).–\(tb). \(mb)\(jahr)"
        }
        return "\(ta). \(ma) – \(tb). \(mb)\(jahr)"  // Web stsDate: Monat ohne Punkt
    }

    /// Wochentag kurz („Mo“) eines Datums JJJJ-MM-TT
    public static func wochentag(_ s: String) -> String {
        guard let d = Tag.datum(s) else { return "" }
        return wochentage[Tag.utc.component(.weekday, from: d) - 1]
    }

    // MARK: Die Reise / Der Tag

    /// Tage mit mindestens einem Stopp (ohne Unterkunft)
    public static func geplanteTage(_ r: Reise) -> Set<String> {
        Set(r.tage.filter { t in r.stopps(t.schluessel).contains { $0.art != "hotel" } }.map(\.schluessel))
    }

    /// Nächster offener Stopp heute (`stsTagHTML`): (Ort, ist erster Stopp) oder nil
    public static func alsNaechstes(_ r: Reise, tag: String) -> (ort: Ort, erster: Bool)? {
        let s = r.stopps(tag).filter { $0.art != "hotel" }
        guard let i = s.firstIndex(where: { !r.erledigt($0.id) }) else { return nil }
        return (s[i], i == 0)
    }
}

// MARK: - Beobachter (19c)

public enum Beobachten {
    /// Was der Reisende Beobachtern zeigt (`obsCfg`, Standard: Lebenszeichen und Ort an)
    public struct Sicht: Sendable, Equatable {
        public let aktiv: Bool
        public let ort: Bool
    }

    public static func sicht(_ r: Reise) -> Sicht {
        let c = r.roh["obsV"]
        return Sicht(aktiv: !Self.falsch(c?["akt"]), ort: !Self.falsch(c?["ort"]))
    }

    /// nur ausdrücklich `false` schaltet ab (wie `c.akt!==false`)
    static func falsch(_ w: JSONWert?) -> Bool {
        if case .wahr(false)? = w { return true }
        return false
    }

    public struct Foto: Sendable, Equatable, Hashable {
        public let foto: String
        public let ort: String
        public let zeit: Double
    }

    /// Fotos der Reise mit Zeitpunkt (aus `akt` oder der Kennung), neueste zuerst (`obsPhotos`)
    public static func fotos(_ r: Reise, jetzt: Double) -> [Foto] {
        let akt = r.roh["akt"]?.objekt ?? [:], orte = r.roh["places"]?.objekt ?? [:]
        var out: [Foto] = []
        for (pid, l) in r.roh["photos"]?.objekt ?? [:] where orte[pid] != nil {
            for x in l.textListe {
                let at = akt["ph_\(x)"]?["at"]?.zahl ?? Aktivitaeten.zeitAusId(x, "ph", jetzt: jetzt)
                out.append(Foto(foto: x, ort: pid, zeit: at))
            }
        }
        return out.sorted { $0.zeit != $1.zeit ? $0.zeit > $1.zeit : $0.foto < $1.foto }
    }

    /// Neues seit dem letzten Besuch (beim ersten Mal: letzte 36 Std.) – Fotos und Tagebuch-Tage (`obsNew`)
    public static func neu(_ r: Reise, gesehen: Double?, heute: String, jetzt: Double, kalender: Calendar = .current) -> (fotos: [Foto], tagebuch: [String], erstes: Bool) {
        let seit = gesehen ?? (jetzt - 36 * 3_600_000)
        let sk = heuteSchluessel(Date(timeIntervalSince1970: seit / 1000), kalender: kalender)
        let f = fotos(r, jetzt: jetzt).filter { $0.zeit > seit }
        let j = (r.roh["journal"]?.objekt ?? [:]).compactMap { (k, w) -> String? in
            let t = (w["text"]?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            return k >= sk && k <= heute && !t.isEmpty ? k : nil
        }.sorted()
        return (f, j, gesehen == nil)
    }

    /// Zuletzt aktiv: jüngstes Ereignis einer anderen Person (`obsLast`), 0 = unbekannt
    public static func zuletztAktiv(_ r: Reise, ich: String, jetzt: Double) -> Double {
        Aktivitaeten.liste(r, kommentare: [], jetzt: jetzt)
            .filter { $0.von != ich && $0.zeit <= jetzt + 60_000 }
            .map(\.zeit).max() ?? 0
    }

    /// „gerade aktiv“, „vor 5 Min. aktiv“, „vor 3 Std. aktiv“, „vor 2 Tagen aktiv“
    public static func aktivText(_ at: Double, jetzt: Double) -> String {
        let m = Int(sicher: ((jetzt - at) / 60_000).rounded())
        if m < 2 { return "gerade aktiv" }
        if m < 60 { return "vor \(m) Min. aktiv" }
        if m < 48 * 60 { return "vor \(Int((Double(m) / 60).rounded())) Std. aktiv" }
        return "vor \(Int((Double(m) / 1440).rounded())) Tagen aktiv"
    }

    /// Ort von heute (`obsZiel`): Ziel mit heute im Zeitraum; sonst das Ziel nahe am zuletzt Erlebten; sonst das erste
    public static func ziel(_ r: Reise, heute: String, jetzt: Double) -> Ziel? {
        let zs = r.ziele.filter { !$0.name.isEmpty }
        if let z = zs.first(where: { !$0.von.isEmpty && !$0.bis.isEmpty && $0.von <= heute && heute <= $0.bis }) { return z }
        let mitLage = zs.filter { $0.breite != nil && $0.laenge != nil }
        if mitLage.count > 1, let f = fotos(r, jetzt: jetzt).first, let p = r.orte[f.ort], let la = p.breite, let lo = p.laenge {
            return mitLage.min { abs($0.breite! - la) + abs($0.laenge! - lo) < abs($1.breite! - la) + abs($1.laenge! - lo) }
        }
        return zs.first
    }

    /// Tag x von y (0 = heute kein Reisetag)
    public static func tag(_ r: Reise, heute: String) -> (nummer: Int, von: Int) {
        let t = r.tage
        return (t.first { $0.schluessel == heute }?.nummer ?? 0, t.count)
    }
}

// MARK: - Wetter (MET Norway Locationforecast 2.0 compact)

public enum MetWetter {
    public struct Jetzt: Sendable, Equatable {
        public let temperatur: Int?
        public let symbol: String
        public var text: String { MetWetter.text(symbol) }
    }

    /// Koordinaten für die Anfrage: MET erlaubt höchstens 4 Nachkommastellen
    public static func vier(_ x: Double) -> String { String(format: "%.4f", (x * 10_000).rounded() / 10_000) }

    /// Erste Zeitreihe: Lufttemperatur jetzt und Wetter der nächsten Stunde (sonst 6 Std.)
    public static func lesen(_ daten: Data) -> Jetzt? {
        guard let j = try? JSONSerialization.jsonObject(with: daten) as? [String: Any],
              let p = j["properties"] as? [String: Any],
              let ts = p["timeseries"] as? [[String: Any]], let d = ts.first?["data"] as? [String: Any] else { return nil }
        let t = ((d["instant"] as? [String: Any])?["details"] as? [String: Any])?["air_temperature"] as? NSNumber
        let n = (d["next_1_hours"] ?? d["next_6_hours"]) as? [String: Any]
        let s = (n?["summary"] as? [String: Any])?["symbol_code"] as? String ?? ""
        return Jetzt(temperatur: t.map { Int(sicher: $0.doubleValue.rounded()) }, symbol: s)
    }

    /// Symbolcode → deutscher Text (`obsWxTxt`)
    public static func text(_ code: String) -> String {
        let s = code.replacing(/_(day|night|polartwilight)$/, with: "")
        if s.contains("thunder") { return "Gewitter" }
        switch s {
        case "clearsky": return "klar"
        case "fair": return "heiter"
        case "partlycloudy": return "leicht bewölkt"
        case "cloudy": return "bewölkt"
        case "fog": return "Nebel"
        default: break
        }
        if s.contains("sleet") { return "Schneeregen" }
        if s.contains("snowshowers") { return "Schneeschauer" }
        if s.hasPrefix("heavysnow") { return "starker Schnee" }
        if s.contains("snow") { return "Schnee" }
        if s.hasPrefix("heavyrainshowers") { return "starke Schauer" }
        if s.contains("rainshowers") { return "Schauer" }
        if s.hasPrefix("heavyrain") { return "starker Regen" }
        if s.contains("rain") { return "Regen" }
        return ""
    }

    /// SF Symbol zum Symbolcode
    public static func sfSymbol(_ code: String) -> String {
        let nacht = code.hasSuffix("_night")
        let s = code.replacing(/_(day|night|polartwilight)$/, with: "")
        if s.contains("thunder") { return "cloud.bolt.rain" }
        if s.contains("snow") || s.contains("sleet") { return "cloud.snow" }
        if s.contains("rain") { return s.contains("heavy") ? "cloud.heavyrain" : "cloud.rain" }
        switch s {
        case "clearsky": return nacht ? "moon.stars" : "sun.max"
        case "fair", "partlycloudy": return nacht ? "cloud.moon" : "cloud.sun"
        case "fog": return "cloud.fog"
        default: return "cloud"
        }
    }
}
