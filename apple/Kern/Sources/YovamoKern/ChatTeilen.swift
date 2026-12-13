import Foundation

/// Abstimmungen und geteilte Inhalte im Chat wie die Web-App (`chPollSend`, `chVote`, `pollToggle`, `chPlaceFrom`, `chLastPl`).
public enum ChatTeilen {
    public static let frageMax = 200
    public static let antwortenMax = 10

    /// Abstimmung `{from, t:"", at, poll:{q, o:[{t}], mu}}`; letzte Zeile „Abstimmung: …“
    public static func umfrageNachricht(von: String, frage: String, antworten: [String], mehrere: Bool, at: Int64) -> [String: Any]? {
        let q = String(frage.trimmingCharacters(in: .whitespacesAndNewlines).prefix(frageMax))
        let o = antworten.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.prefix(antwortenMax)
        guard !q.isEmpty, o.count >= 2 else { return nil }
        return ["from": von, "t": "", "at": at, "poll": ["q": q, "o": o.map { ["t": String($0.prefix(frageMax))] }, "mu": mehrere] as [String: Any]]
    }

    public static func umfrageLetzte(_ frage: String) -> String { "Abstimmung: " + String(frage.prefix(120)) }

    /// geteilter Ort `place` (chPlaceFrom); Fotos/Vorschau liefert der Aufrufer
    public static func ort(name: String, kategorie: String, breite: Double, laenge: Double, adresse: String = "", reise: String = "",
                           ortId: String = "", reiseId: String = "", bewertung: Int? = nil, vorschau: String? = nil, fotos: [String] = []) -> [String: Any] {
        var p: [String: Any] = ["n": name, "c": kategorie, "la": breite, "lo": laenge, "addr": adresse, "trip": reise]
        if let bewertung { p["rating"] = bewertung }
        if !ortId.isEmpty { p["pid"] = ortId }
        if !reiseId.isEmpty { p["gid"] = reiseId }
        if !fotos.isEmpty { p["phs"] = Array(fotos.suffix(30)) }
        if let vorschau, !vorschau.isEmpty { p["ph"] = vorschau }
        return p
    }
}

extension Umfrage {
    /// eigene Stimme umschalten (pollToggle): Mehrfachauswahl an/aus, sonst genau eine oder keine
    public func umschalten(ich: String, _ schluessel: String) -> [String] {
        var a = stimmen[ich] ?? []
        if mehrere {
            if let j = a.firstIndex(of: schluessel) { a.remove(at: j) } else { a.append(schluessel) }
            a.sort()
        } else {
            a = a.contains(schluessel) ? [] : [schluessel]
        }
        return a
    }

    /// Wert für `pv.{uid}`: Platzhalter-Abstimmung Ort-IDs (Text), sonst Antwort-Nummern (Zahl)
    public func speicherWert(_ a: [String]) -> [Any] {
        platzhalter ? a : a.compactMap { Int($0) }
    }
}

/// Online-Status `pres/{uid}` = {t, v} (Web 08d-online.js): „online“ = sichtbar und Lebenszeichen jünger als 90 s
public enum OnlineStatus {
    public static let herzschlag: TimeInterval = 60
    public static let frisch: Int64 = 90_000

    public static func online(t: Int64, sichtbar: Bool, jetzt: Date = Date()) -> Bool {
        sichtbar && ChatLogik.jetztMs(jetzt) - t < frisch
    }

    public static func text(t: Int64, sichtbar: Bool, jetzt: Date = Date(), kalender: Calendar = .deutsch) -> String {
        guard t > 0 else { return "" }
        if online(t: t, sichtbar: sichtbar, jetzt: jetzt) { return "online" }
        let d = Date(timeIntervalSince1970: Double(t) / 1000)
        let hm = d.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone))
        if kalender.isDate(d, inSameDayAs: jetzt) { return "zuletzt online heute um \(hm)" }
        if let g = kalender.date(byAdding: .day, value: -1, to: jetzt), kalender.isDate(d, inSameDayAs: g) { return "zuletzt online gestern um \(hm)" }
        var f = Date.FormatStyle(locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone).day().month(.abbreviated)
        if !kalender.isDate(d, equalTo: jetzt, toGranularity: .year) { f = f.year() }
        return "zuletzt online am \(d.formatted(f)) um \(hm)"
    }
}

extension ChatTeilen {
    static let wochentag = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    static let monat = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]

    static func kurz(_ s: String) -> String {
        guard let d = Tag.datum(s) else { return "" }
        let t = Tag.utc.dateComponents([.day, .month], from: d)
        return "\(t.day ?? 0).\(t.month ?? 0)."
    }

    /// Zeitraum wie rangeLabel: „3.–7. Dez.“ bzw. „28.11.–2.12.“
    public static func zeitraum(_ a: String, _ b: String) -> String {
        guard let A = Tag.datum(a), let B = Tag.datum(b) else { return "" }
        let x = Tag.utc.dateComponents([.day, .month], from: A), y = Tag.utc.dateComponents([.day, .month], from: B)
        if x.month == y.month, let m = y.month { return "\(x.day ?? 0).–\(y.day ?? 0). \(monat[m - 1].prefix(3))." }
        return kurz(a) + "–" + kurz(b)
    }

    /// Reise „nur ansehen“ (cxTripObj, role view) aus dem ÖFFENTLICHEN Reise-Dokument (json = pubOf, ohne Privates)
    public static func reiseAnsehen(_ r: Reise, id: String, vorschau: String? = nil) -> [String: Any] {
        var o: [String: Any] = ["id": id, "n": r.name.isEmpty ? "Reise" : r.name, "role": "view"]
        let rg = zeitraum(r.start, r.ende)
        if !rg.isEmpty { o["rg"] = rg }
        o["ot"] = Array(r.ziele.map(\.name).filter { !$0.isEmpty }.prefix(8))
        var dy: [[String: Any]] = []
        for t in r.tage.prefix(40) {
            let wd = t.datum.map { wochentag[Tag.utc.component(.weekday, from: $0) - 1] } ?? ""
            let L = r.stopps(t.schluessel).filter { !$0.name.isEmpty }.prefix(15)
                .map { ["n": String($0.name.prefix(80)), "c": $0.kategorie] as [String: Any] }
            dy.append(["l": "Tag \(t.nummer) · \(wd) \(kurz(t.schluessel))", "p": Array(L)])
        }
        o["nd"] = dy.count
        o["np"] = r.orte.values.filter { $0.art != "hotel" && !$0.istPlatzhalter && $0.unterortVon == nil }.count
        o["dy"] = dy.filter { !(($0["p"] as? [Any]) ?? []).isEmpty }
        if let vorschau, !vorschau.isEmpty { o["th"] = vorschau }
        return o
    }

    public static func reiseLetzte(_ name: String) -> String { "Reise · " + name }
}
