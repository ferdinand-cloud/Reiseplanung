import Foundation

/// Zusatzangaben zu einem Ort wie die Web-App: Webseite/Telefon aus den Overture-Kacheln (`odFor` in 14-wege-orte.js,
/// Zweig ortsdaten, Kacheln 0,01°, P = [Name, Breite, Länge, Kategorie, Webseite, Telefon]) und Öffnungszeiten nur aus
/// OpenStreetMap (`ohLoad`/`ohParse`/`ohCheck` in 07-ziele-suche.js). Keine Google-Places-Inhalte.
public enum OrtInfos {
    public static let kachelAdresse = "https://raw.githubusercontent.com/ferdinand-cloud/Reiseplanung/ortsdaten/c/"
    public static let overpassAdresse = "https://overpass-api.de/api/interpreter"
    public static let quelleOverture = "Overture Maps"
    public static let quelleOSM = "OpenStreetMap"

    // MARK: Overture

    public struct Kontakt: Equatable, Sendable {
        public let name: String
        public let webseite: String?
        public let telefon: String?
    }

    /// Kachel-Schlüssel rund um den Ort (`odKeys`)
    public static func kacheln(_ l: Lage) -> [String] {
        var ks: [String] = []
        for d in [(-0.0012, -0.0018), (-0.0012, 0.0018), (0.0012, -0.0018), (0.0012, 0.0018), (0.0, 0.0)] {
            let k = "\(Int(floor((l.laenge + d.1) * 100)))_\(Int(floor((l.breite + d.0) * 100)))"
            if !ks.contains(k) { ks.append(k) }
        }
        return ks
    }

    /// `odNm`: klein, ohne Akzente, ohne „'s“, nur Buchstaben/Ziffern mit einfachen Leerzeichen
    static func odName(_ s: String) -> String {
        var t = Gemerkt.norm(s).replacingOccurrences(of: "’", with: "'")
        t = t.replacingOccurrences(of: #"'s\b"#, with: "", options: .regularExpression)
        t = t.replacingOccurrences(of: "[^a-z0-9]+", with: " ", options: .regularExpression)
        return t.trimmingCharacters(in: .whitespaces)
    }

    /// Passender Eintrag (`odFor`): gleicher oder enthaltener Name bis 150 m, gleicher Namensanfang bis 40 m
    public static func kontakt(name: String, lage: Lage, eintraege: [[JSONWert]]) -> Kontakt? {
        let n1 = odName(name)
        guard !n1.isEmpty else { return nil }
        let w1 = n1.split(separator: " ").first.map(String.init) ?? ""
        var best: [JSONWert]?, bs = 0, bd = 1e9
        for p in eintraege {
            guard p.count >= 3, let n = p[0].text, let la = p[1].zahl, let lo = p[2].zahl else { continue }
            let d = lage.entfernung(Lage(breite: la, laenge: lo))
            if d > 150 { continue }
            let n2 = odName(n)
            if n2.isEmpty { continue }
            let w2 = n2.split(separator: " ").first.map(String.init) ?? ""
            let s: Int
            if n1 == n2 { s = 3 }
            else if n1.count >= 4 && n2.count >= 4 && (n1.contains(n2) || n2.contains(n1)) { s = 2 }
            else if ((n1.count >= 6 && n1.prefix(6) == n2.prefix(6)) || (w1.count >= 4 && w1 == w2)) && d <= 40 { s = 1 }
            else { s = 0 }
            if s > bs || (s == bs && s > 0 && d < bd) { bs = s; bd = d; best = p }
        }
        guard let b = best else { return nil }
        let feld: (Int) -> String? = { i in b.count > i ? b[i].text.flatMap { $0.isEmpty ? nil : $0 } : nil }
        return Kontakt(name: b[0].text ?? "", webseite: feld(4), telefon: feld(5))
    }

    /// Webseite ohne https:// und www. (`odHost`)
    public static func host(_ u: String) -> String {
        var s = u.replacingOccurrences(of: #"^https?://"#, with: "", options: .regularExpression)
        if s.hasPrefix("www.") { s.removeFirst(4) }
        if s.hasSuffix("/") { s.removeLast() }
        return s
    }

    /// Telefonnummer für tel: (nur Ziffern und +)
    public static func telLink(_ t: String) -> String { "tel:" + t.filter { $0.isNumber || $0 == "+" } }

    // MARK: OpenStreetMap

    /// Overpass-Abfrage für einen Ort (`ohLoad`: benannte Objekte mit opening_hours im Umkreis von 80 m)
    public static func overpassAbfrage(_ l: Lage) -> String {
        let la = String(format: "%.5f", l.breite), lo = String(format: "%.5f", l.laenge)
        return "[out:json][timeout:20];(nwr(around:80,\(la),\(lo))[name][opening_hours];);out tags center 300;"
    }

    /// Eine Abfrage für mehrere Orte (`ohLoad` sammelt höchstens 25)
    public static func overpassAbfrage(_ lagen: [Lage]) -> String {
        let teile = lagen.prefix(25).map { l in
            "nwr(around:80,\(String(format: "%.5f", l.breite)),\(String(format: "%.5f", l.laenge)))[name][opening_hours];"
        }.joined()
        return "[out:json][timeout:20];(\(teile));out tags center 300;"
    }

    /// Kurzer Hinweis für die Tageszeile (`ohRowMark`) und ganzer Satz beim Einplanen (`ohWarn`); nil = offen oder unbekannt
    public static func warnung(name: String, tag: String, uhrzeit: String?, oeffnung: String) -> (kurz: String, satz: String)? {
        switch pruefen(oeffnung, tag: tag, uhrzeit: uhrzeit) {
        case .geschlossen:
            let wt = wochentag(tag) ?? ""
            return ("Laut OpenStreetMap am \(wt) geschlossen", "\(name) hat am \(wt) laut OpenStreetMap geschlossen.")
        case .zuUm(let z):
            let u = uhrzeit ?? ""
            return ("Um \(u) geschlossen · geöffnet \(z)", "\(name) hat um \(u) laut OpenStreetMap zu (geöffnet \(z)).")
        default:
            return nil
        }
    }

    /// Passende Öffnungszeiten aus der Overpass-Antwort (gleicher Namensanfang, unter 100 m), nil = keine
    public static func oeffnungszeiten(name: String, lage: Lage, antwort: JSONWert) -> String? {
        let nm = Gemerkt.norm(name)
        let a = String(nm.prefix(8))
        guard !a.isEmpty else { return nil }
        var best: String?, bd = 1e9
        for e in antwort["elements"]?.liste ?? [] {
            guard let o = e["tags"]?["opening_hours"]?.text, !o.isEmpty else { continue }
            let en = Gemerkt.norm(e["tags"]?["name"]?.text ?? "")
            let b = String(en.prefix(8))
            if b.isEmpty || (!en.hasPrefix(a) && !nm.hasPrefix(b)) { continue }
            guard let la = e["lat"]?.zahl ?? e["center"]?["lat"]?.zahl, let lo = e["lon"]?.zahl ?? e["center"]?["lon"]?.zahl else { continue }
            let d = lage.entfernung(Lage(breite: la, laenge: lo))
            if d < 100 && d < bd { bd = d; best = String(o.prefix(200)) }
        }
        return best
    }

    static let wochentage = ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    public static let wochentageDeutsch = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"]

    /// Einfache opening_hours-Regeln (`ohParse`): je Wochentag (Mo = 0) Zeitfenster in Minuten; nil = nicht lesbar.
    /// Nicht genannte Tage gelten in OSM als geschlossen.
    public static func woche(_ text: String) -> [[ClosedRange<Int>]]? {
        let s = text.trimmingCharacters(in: .whitespaces)
        if s.isEmpty { return nil }
        let rund = Array(repeating: [0...1440], count: 7)
        if s == "24/7" { return rund }
        var w = Array(repeating: [ClosedRange<Int>](), count: 7)
        var gesehen = Array(repeating: false, count: 7)
        let regeln = s.replacingOccurrences(of: #"\s*,\s*(?=(Mo|Tu|We|Th|Fr|Sa|Su|PH)\b)"#, with: ";", options: .regularExpression)
            .components(separatedBy: ";").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        let tagMuster = #"^((?:(?:Mo|Tu|We|Th|Fr|Sa|Su|PH|SH)(?:-(?:Mo|Tu|We|Th|Fr|Sa|Su))?)(?:\s*,\s*(?:(?:Mo|Tu|We|Th|Fr|Sa|Su|PH|SH)(?:-(?:Mo|Tu|We|Th|Fr|Sa|Su))?))*)?\s*(.*)$"#
        for r in regeln {
            guard let m = try? NSRegularExpression(pattern: tagMuster).firstMatch(in: r, range: NSRange(r.startIndex..., in: r)) else { return nil }
            let sel = Range(m.range(at: 1), in: r).map { String(r[$0]) } ?? ""
            let rest = (Range(m.range(at: 2), in: r).map { String(r[$0]) } ?? "").trimmingCharacters(in: .whitespaces)
            var tage: [Int] = []
            if !sel.isEmpty {
                for x in sel.components(separatedBy: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                    let ab = x.components(separatedBy: "-")
                    guard let a = wochentage.firstIndex(of: ab[0]) else { continue }
                    let b = ab.count > 1 ? (wochentage.firstIndex(of: ab[1]) ?? a) : a
                    var i = a
                    for _ in 0..<7 { tage.append(i); if i == b { break }; i = (i + 1) % 7 }
                }
                if tage.isEmpty { continue }
            } else {
                tage = Array(0..<7)
            }
            var iv: [ClosedRange<Int>] = []
            if rest.lowercased() == "off" || rest.lowercased() == "closed" {
                iv = []
            } else if rest == "24/7" {
                iv = [0...1440]
            } else {
                for t in rest.components(separatedBy: ",").map({ $0.trimmingCharacters(in: .whitespaces) }) {
                    let z = t.split(whereSeparator: { $0 == "-" || $0 == "+" }).map { $0.trimmingCharacters(in: .whitespaces) }
                    guard let a = minuten(z.first ?? "") else { return nil }
                    if z.count >= 2, let e = minuten(z[1]) {
                        iv.append(a...(e <= a ? e + 1440 : e))
                    } else if t.hasSuffix("+") {
                        iv.append(a...1440)
                    } else {
                        return nil
                    }
                }
            }
            for d in tage { w[d] = iv; gesehen[d] = true }
        }
        return gesehen.contains(true) ? w : nil
    }

    static func minuten(_ s: String) -> Int? {
        let p = s.split(separator: ":")
        guard p.count == 2, let h = Int(p[0]), let m = Int(p[1]), (0...24).contains(h), (0...59).contains(m) else { return nil }
        return h * 60 + m
    }

    static func uhr(_ m: Int) -> String {
        if m >= 1440 && m % 1440 == 0 { return "24:00" }
        let x = m % 1440
        return String(format: "%02d:%02d", x / 60, x % 60)
    }

    /// Ergebnis für einen Tag `JJJJ-MM-TT` (`ohCheck`)
    public enum Stand: Equatable, Sendable {
        case geschlossen
        /// zur gewählten Uhrzeit zu; `zeiten` = Öffnungszeiten des Tages
        case zuUm(zeiten: String)
        case offen(zeiten: String)
    }

    public static func pruefen(_ text: String, tag: String, uhrzeit: String? = nil) -> Stand? {
        guard let w = woche(text), let d = Tag.datum(tag) else { return nil }
        let wt = (Tag.utc.component(.weekday, from: d) + 5) % 7   // Sonntag = 1 → Mo = 0
        let iv = w[wt]
        if iv.isEmpty { return .geschlossen }
        let zeiten = iv.map { "\(uhr($0.lowerBound))–\(uhr($0.upperBound))" }.joined(separator: ", ")
        if let u = uhrzeit, let t = minuten(u), !iv.contains(where: { t >= $0.lowerBound && t < $0.upperBound }) {
            return .zuUm(zeiten: zeiten)
        }
        return .offen(zeiten: zeiten)
    }

    /// Wochentag kurz („Mo“ … „So“) eines Tages `JJJJ-MM-TT`
    public static func wochentag(_ tag: String) -> String? {
        guard let d = Tag.datum(tag) else { return nil }
        return wochentageDeutsch[(Tag.utc.component(.weekday, from: d) + 5) % 7]
    }

    /// Text der Woche für die Anzeige: Regeln je Zeile, Tage deutsch (Mo, Di …)
    public static func wochenText(_ text: String) -> [String] {
        let map = Dictionary(uniqueKeysWithValues: zip(wochentage, wochentageDeutsch))
        return text.components(separatedBy: ";").map { r in
            var z = r.trimmingCharacters(in: .whitespaces)
            for (en, de) in map { z = z.replacingOccurrences(of: #"\b\#(en)\b"#, with: de, options: .regularExpression) }
            return z.replacingOccurrences(of: "off", with: "geschlossen").replacingOccurrences(of: "PH", with: "Feiertage")
        }.filter { !$0.isEmpty }
    }
}
