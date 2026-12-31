import Foundation

/// Planer und Tagesplan (nur lesen): Ziele mit Nächten, Etappen, Unterkünfte je Nacht, Flüge,
/// Platzhalter mit Alternativen, Gemerkt je Ziel. Nachbau der Web-App-Logik:
/// `plHTML`/`ortOwn`/`plLegMode`/`plDur` (16-tagesplan-planer-fotos.js, 17-wunschliste-reise.js),
/// `hotelFor`/`hotelStart`/`hRim`/`hRimS`/`dayLegs` (10-karte.js, 11-oepnv.js), Platzhalter (17b-platzhalter.js).
/// Daten laut docs/DATENMODELL.md › Reisen.

// MARK: - Entfernung

public enum Geo {
    /// Luftlinie in Metern (wie `dist` der Web-App). Nur zum Schätzen, nie als Linie zeichnen.
    public static func entfernung(_ a: (Double, Double), _ b: (Double, Double)) -> Double {
        let r = 6_371_000.0, g = Double.pi / 180
        let dLa = (b.0 - a.0) * g, dLo = (b.1 - a.1) * g
        let x = sin(dLa / 2) * sin(dLa / 2) + cos(a.0 * g) * cos(b.0 * g) * sin(dLo / 2) * sin(dLo / 2)
        return 2 * r * asin(min(1, sqrt(x)))
    }

    /// „850 m“, „1,2 km“, „35 km“ (wie `fmtDist`, Kilometer)
    public static func text(_ m: Double, meilen: Bool = Einheiten.meilen) -> String {
        if meilen { return Einheiten.meilenText(m) }   // Einstellung „Entfernungen“ (Fotos/Profil-Thread)
        if m < 950 { return "\(Int((m / 10).rounded()) * 10) m" }
        let km = m / 1000
        let s = km < 10 ? String(format: "%.1f", km) : String(format: "%.0f", km)
        return s.replacingOccurrences(of: ".", with: ",") + " km"
    }
}

/// Etwas mit Lage (Ort, Ziel, Unterkunft, Flughafen)
public struct Lage: Sendable, Equatable, Hashable {
    public let breite: Double
    public let laenge: Double
    public init(breite: Double, laenge: Double) { self.breite = breite; self.laenge = laenge }
    public func entfernung(_ b: Lage) -> Double { Geo.entfernung((breite, laenge), (b.breite, b.laenge)) }

    /// Nur echte Zahlen gelten (wie `hasLoc`: typeof number)
    public static func aus(_ roh: JSONWert) -> Lage? {
        guard case .zahl(let la)? = roh["la"], case .zahl(let lo)? = roh["lo"],
              gueltig(la, bis: 90) != nil, gueltig(lo, bis: 180) != nil else { return nil }
        return Lage(breite: la, laenge: lo)
    }
}

// MARK: - Datum

public enum Datum {
    /// Schlüssel + n Tage (`addD`)
    public static func plus(_ s: String, _ n: Int) -> String {
        guard let d = Tag.datum(s), let e = Tag.utc.date(byAdding: .day, value: n, to: d) else { return s }
        return Tag.schluessel(e)
    }
    /// Nächte zwischen zwei Tagen (`nCount`), 0 bei ungültigen Daten
    public static func naechte(_ a: String, _ b: String) -> Int {
        guard let x = Tag.datum(a), let y = Tag.datum(b) else { return 0 }
        return Int((y.timeIntervalSince(x) / 86_400).rounded())
    }
    public static func naechteText(_ n: Int) -> String { n == 1 ? "1 Nacht" : "\(n) Nächte" }
    static let wt = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    static let monate = ["Jan.", "Feb.", "März", "Apr.", "Mai", "Juni", "Juli", "Aug.", "Sep.", "Okt.", "Nov.", "Dez."]
    /// „Mo 30.12.“ (`dLbl`)
    public static func kurz(_ s: String) -> String {
        guard let d = Tag.datum(s) else { return s }
        let t = Tag.utc.dateComponents([.weekday, .day, .month], from: d)
        return "\(wt[(t.weekday ?? 1) - 1]) \(t.day ?? 0).\(t.month ?? 0)."
    }
    /// „30. Dez.“
    public static func tagMonat(_ s: String) -> String {
        guard let d = Tag.datum(s) else { return s }
        let t = Tag.utc.dateComponents([.day, .month], from: d)
        return "\(t.day ?? 0). \(monate[(t.month ?? 1) - 1])"
    }
}

// MARK: - Verkehrsmittel

/// Zwischen zwei Zielen der Reise (Planer, `orte[i].v`)
public enum ZielVerkehr: String, Sendable, CaseIterable {
    case auto = "car", zug = "train", bus = "bus", flug = "plane", faehre = "ferry"
    public var name: String {
        switch self {
        case .auto: return "Auto"
        case .zug: return "Zug"
        case .bus: return "Bus"
        case .flug: return "Flug"
        case .faehre: return "Fähre"
        }
    }
}

/// Zwischen zwei Stopps eines Tages (`legMode`)
public enum Wegart: String, Sendable, CaseIterable {
    case fuss = "walk", oepnv = "oepnv", rad = "bike", auto = "car", faehre = "ferry"
    public var name: String {
        switch self {
        case .fuss: return "Zu Fuß"
        case .oepnv: return "ÖPNV"
        case .rad: return "Rad"
        case .auto: return "Auto"
        case .faehre: return "Fähre"
        }
    }
    /// Umschalter im Etappen-Menü (Fähre nur, wenn gespeichert)
    public static let umschalter: [Wegart] = [.auto, .fuss, .oepnv, .rad]

    /// Grobe Dauer in Minuten ohne Netz (Schätzung wie carEst/walkDist-Ersatz/tmin)
    public func minuten(_ m: Double) -> Int {
        let s: Double
        switch self {
        case .fuss: s = m * 1.25 / 1.33
        case .rad: s = m * 1.3 / 4.2
        case .auto: s = m * 1.35 / 7
        case .oepnv, .faehre: s = (m < 1800 ? m * 1.3 / 80 : 8 + m * 1.3 / 1000 * 2.2) * 60
        }
        return max(1, Int((s / 60).rounded()))
    }
}

// MARK: - Bausteine

public struct PlanZiel: Sendable, Equatable, Identifiable {
    public let index: Int
    public let roh: JSONWert
    public var id: String { roh["id"]?.text ?? "i\(index)" }
    public var gespeicherteId: String? { roh["id"]?.text }
    public var name: String { roh["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? "Ziel" }
    public var von: String? { roh["from"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    public var bis: String? { roh["to"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    public var lage: Lage? { Lage.aus(roh) }
    /// Gewähltes Verkehrsmittel der Etappe HIERHER (vom vorigen Ziel)
    public var verkehr: ZielVerkehr? { roh["v"]?.text.flatMap(ZielVerkehr.init(rawValue:)) }
}

public struct Flughafen: Sendable, Equatable {
    public let roh: JSONWert
    public var code: String { roh["c"]?.text ?? "" }
    public var name: String { roh["n"]?.text ?? code }
    public var stadt: String { roh["ci"]?.text ?? "" }
    public var lage: Lage? { Lage.aus(roh) }
}

public struct Flug: Sendable, Equatable, Identifiable {
    public let roh: JSONWert
    public var id: String { roh["id"]?.text ?? "\(abTag)\(abZeit)\(von?.code ?? "")" }
    public var von: Flughafen? { roh["a"].flatMap { $0.objekt == nil ? nil : Flughafen(roh: $0) } }
    public var nach: Flughafen? { roh["b"].flatMap { $0.objekt == nil ? nil : Flughafen(roh: $0) } }
    public var abTag: String { roh["dd"]?.text ?? "" }
    public var abZeit: String { roh["dt"]?.text ?? "" }
    public var anTag: String { roh["ad"]?.text ?? "" }
    public var anZeit: String { roh["at"]?.text ?? "" }
    public var nummer: String { roh["no"]?.text ?? "" }
    /// „MUC → JFK · LH 400“
    public var titel: String {
        "\(von?.code ?? "?") → \(nach?.code ?? "?")" + (nummer.isEmpty ? "" : " · \(nummer)")
    }
    /// „Mo 30.12. 10:15 → 13:40“
    public var zeiten: String {
        Datum.kurz(abTag) + (abZeit.isEmpty ? "" : " \(abZeit)") + (anZeit.isEmpty ? "" : " → \(anZeit)")
    }
}

public struct Hotel: Sendable, Equatable, Identifiable {
    public let roh: JSONWert
    public var id: String { roh["id"]?.text ?? "\(name)|\(von)" }
    public var name: String { roh["n"]?.text ?? "" }
    public var von: String { roh["from"]?.text ?? "" }
    public var bis: String { roh["to"]?.text ?? "" }
    public var lage: Lage? { Lage.aus(roh) }
    public var checkIn: String? { Self.uhr(roh["ci"]) }
    public var checkOut: String? { Self.uhr(roh["co"]) }
    public var adresse: String? { roh["addr"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    static func uhr(_ w: JSONWert?) -> String? {
        guard let s = w?.text, s.count == 5, s.contains(":") else { return nil }
        return s
    }
}

/// Nächte eines Ziels, nach Unterkunft gruppiert (`plStaySegs`)
public struct NachtAbschnitt: Sendable, Equatable, Identifiable {
    public let von: String
    public let bis: String
    public let unterkunft: Hotel?
    public let ersteNacht: Int   // 1-basiert ab Reisebeginn
    public let letzteNacht: Int
    public var id: String { von }
    public var naechte: Int { Datum.naechte(von, bis) }
    public var nachtText: String { ersteNacht == letzteNacht ? "Nacht \(ersteNacht)" : "Nacht \(ersteNacht)–\(letzteNacht)" }
}

/// Etappe zwischen zwei Zielen im Planer
public struct ZielEtappe: Sendable, Equatable {
    public let verkehr: ZielVerkehr
    public let gewaehlt: Bool
    /// „3,5 h“ / „40 min“, leer ohne Lage
    public let dauer: String
}

/// Eine Zeile im Tagesplan, in Reihenfolge
public enum PlanZeile: Sendable, Equatable, Identifiable {
    case flug(Flug)
    case unterkunftStart(Hotel, wechsel: Bool)
    case unterkunftEnde(Hotel, startUndZiel: Bool, wechsel: Bool)
    case weg(von: Ort, nach: Ort, art: Wegart, gewaehlt: Bool, meter: Double, nachUnterkunft: Bool)
    case stopp(Ort, nummer: Int)
    case platzhalter(Ort, alternativen: Int)

    public var id: String {
        switch self {
        case .flug(let f): return "f:\(f.id)"
        case .unterkunftStart(let u, _): return "hs:\(u.id)"
        case .unterkunftEnde(let u, _, _): return "he:\(u.id)"
        case .weg(let a, let b, _, _, _, _): return "w:\(a.id)>\(b.id)"
        case .stopp(let o, _): return "s:\(o.id)"
        case .platzhalter(let o, _): return "p:\(o.id)"
        }
    }
}

// MARK: - Reise erweitern

public extension Reise {
    /// Ziel statt Reise (`ziel`) / Option ohne Termin (`opt`) / Beobachter-Sicht erkennt die App über die Rolle
    var istOption: Bool { roh["opt"]?.istWahr ?? false }

    var planZiele: [PlanZiel] { (roh["orte"]?.liste ?? []).enumerated().map { PlanZiel(index: $0.offset, roh: $0.element) } }

    /// Mehrere Ziele mit verteilten Nächten (`chain`)
    var istKette: Bool {
        planZiele.count > 1 && !istOption && Tag.datum(start) != nil && Tag.datum(ende) != nil && ende >= start
    }

    /// Nächte der ganzen Reise
    var naechteGesamt: Int { istOption ? 0 : max(0, Datum.naechte(start, ende)) }

    /// Nächte eines Ziels (`o.from || start` … `o.to || end`)
    func naechte(_ z: PlanZiel) -> Int {
        istOption ? 0 : max(0, Datum.naechte(z.von ?? start, z.bis ?? ende))
    }

    /// Verteilte Nächte (bei einer Kette), sonst alle
    var naechteVerteilt: Int {
        guard istKette else { return naechteGesamt }
        return planZiele.reduce(0) { s, z in
            guard let a = z.von, let b = z.bis else { return s }
            return s + max(0, Datum.naechte(a, b))
        }
    }

    /// Tag → Ziel-ID (`ortOwn`): Tag gehört dem Ziel, in dem man übernachtet; Abreisetag dem letzten
    var tagZiel: [String: String] {
        let os = planZiele.map { (id: $0.gespeicherteId, from: $0.von ?? start, to: $0.bis ?? ende) }
        var m: [String: String] = [:]
        for o in os {
            guard let id = o.id, Tag.datum(o.from) != nil else { continue }
            var k = o.from
            var n = 0
            while k < o.to && k <= ende && n < 400 { if m[k] == nil { m[k] = id }; k = Datum.plus(k, 1); n += 1 }
        }
        if let last = os.last(where: { $0.id != nil }), let id = last.id, m[ende] == nil, last.to == ende { m[ende] = id }
        return m
    }

    /// Tage, die zu einem Ziel gehören (bei nur einem Ziel alle)
    func tage(von z: PlanZiel) -> [Tag] {
        let ziele = planZiele
        if ziele.count == 1 { return tage }
        let m = tagZiel
        return tage.filter { m[$0.schluessel] == z.gespeicherteId && z.gespeicherteId != nil }
    }

    /// Tage ohne Ziel (bei mehreren Zielen)
    var tageOhneZiel: [Tag] {
        guard planZiele.count > 1 else { return [] }
        let m = tagZiel
        return tage.filter { m[$0.schluessel] == nil }
    }

    /// Verkehrsmittel und geschätzte Dauer zum Ziel `i` (`plLegMode`, `plDur`)
    func etappe(zu i: Int) -> ZielEtappe? {
        let z = planZiele
        guard i > 0, i < z.count else { return nil }
        let a = z[i - 1], b = z[i]
        let meter: Double? = { if let x = a.lage, let y = b.lage { return x.entfernung(y) }; return nil }()
        let v = b.verkehr ?? ((meter ?? 0) > 800_000 ? .flug : .auto)
        return ZielEtappe(verkehr: v, gewaehlt: b.verkehr != nil, dauer: meter.map { Self.dauer($0, v) } ?? "")
    }

    static func dauer(_ meter: Double, _ v: ZielVerkehr) -> String {
        let km = meter / 1000
        let h: Double
        switch v {
        case .flug: h = 1.5 + km / 700
        case .zug: h = km * 1.2 / 110
        case .bus: h = km * 1.2 / 70
        case .faehre: h = km * 1.2 / 30
        case .auto: h = km * 1.2 / (km < 60 ? 50 : 95)
        }
        if h < 1 { return "\(max(10, Int((h * 6).rounded()) * 10)) min" }
        let r = (h * 2).rounded() / 2
        let s = r == r.rounded() ? String(Int(r)) : String(format: "%.1f", r)
        return s.replacingOccurrences(of: ".", with: ",") + " h"
    }

    // MARK: Flüge

    var fluege: [Flug] {
        (roh["flights"]?.liste ?? []).map(Flug.init).sorted { ($0.abTag + $0.abZeit) < ($1.abTag + $1.abZeit) }
    }

    /// Verkehrsmittel der Hinreise vor dem ersten und der Abreise nach dem letzten Ziel (`hinv`/`abv`, Planer „Reisefaden“ 20.12.2026)
    var hinVerkehr: ZielVerkehr? { roh["hinv"]?.text.flatMap(ZielVerkehr.init(rawValue:)) }
    var abVerkehr: ZielVerkehr? { roh["abv"]?.text.flatMap(ZielVerkehr.init(rawValue:)) }

    /// Flüge eines Tages (`flOn`)
    func fluege(am tag: String) -> [Flug] { fluege.filter { $0.abTag == tag || $0.anTag == tag } }

    /// Flüge im Planer einordnen: vor dem ersten Ziel, statt Etappe am Wechseltag, in einem Ziel, nach dem letzten
    var flugEinordnung: (oben: [Flug], etappe: [Int: [Flug]], imZiel: [Int: [Flug]], unten: [Flug]) {
        let os = planZiele
        var oben: [Flug] = [], unten: [Flug] = [], etappe: [Int: [Flug]] = [:], imZiel: [Int: [Flug]] = [:]
        for f in fluege {
            guard !os.isEmpty else { oben.append(f); continue }
            if let i = (1..<max(1, os.count)).first(where: { os[$0].von != nil && f.abTag == os[$0].von }) {
                etappe[i, default: []].append(f); continue
            }
            let f0 = os[0].von ?? start, lt = os[os.count - 1].bis ?? ende
            if f.abTag <= f0 { oben.append(f) }
            else if f.abTag >= lt { unten.append(f) }
            else {
                var zi = 0
                for (j, o) in os.enumerated() where (o.von ?? "~") <= f.abTag { zi = j }
                imZiel[zi, default: []].append(f)
            }
        }
        return (oben, etappe, imZiel, unten)
    }

    // MARK: Unterkünfte

    var hotels: [Hotel] { (roh["hotels"]?.liste ?? []).map(Hotel.init).sorted { $0.von < $1.von } }

    /// Unterkunft der Nacht `k` (von Tag k auf k+1), auch ohne Lage (`nightAny`)
    func unterkunft(nacht k: String) -> Hotel? { hotels.first { $0.von <= k && k < $0.bis } }

    /// Unterkunft, in der der Tag endet (`hotelFor`, nur mit Lage)
    func unterkunftEnde(_ k: String) -> Hotel? {
        let hs = hotels.filter { $0.lage != nil }
        return hs.first { $0.von <= k && k < $0.bis } ?? hs.first { $0.bis == k } ?? hs.first { $0.von <= k && k <= $0.bis }
    }

    /// Unterkunft der Vornacht (`hotelStart`)
    func unterkunftVornacht(_ k: String) -> Hotel? {
        let vor = Datum.plus(k, -1)
        guard vor >= start else { return nil }
        return hotels.filter { $0.lage != nil }.first { $0.von <= vor && vor < $0.bis }
    }

    func unterkunftFrei(_ k: String) -> Bool { roh["hfree"]?[k]?.istWahr ?? false }
    func startImHotel(_ k: String) -> Bool { roh["hsIn"]?[k]?.istWahr ?? false }

    /// Start des Tages in der Unterkunft (`hStartOf`/`hRimS` ohne Flughafen)
    func tagesStart(_ k: String) -> Hotel? {
        guard !unterkunftFrei(k) else { return nil }
        if let v = unterkunftVornacht(k) { return v }
        // Anreisetag: nur mit „Im Hotel starten“
        return startImHotel(k) ? unterkunftEnde(k) : nil
    }

    /// Ende des Tages in der Unterkunft (`hRim`)
    func tagesEnde(_ k: String) -> Hotel? { unterkunftFrei(k) ? nil : unterkunftEnde(k) }

    /// Nächte eines Ziels nach Unterkunft (`plStaySegs`)
    func nachtAbschnitte(_ z: PlanZiel) -> [NachtAbschnitt] {
        guard !istOption else { return [] }
        let von = z.von ?? start, bis = z.bis ?? ende
        guard Tag.datum(von) != nil, Tag.datum(bis) != nil else { return [] }
        var out: [(von: String, bis: String, u: Hotel?)] = []
        var k = von, n = 0
        while k < bis && n < 400 {
            let u = unterkunft(nacht: k)
            if let l = out.last, l.u?.id == u?.id { out[out.count - 1].bis = Datum.plus(k, 1) }
            else { out.append((k, Datum.plus(k, 1), u)) }
            k = Datum.plus(k, 1); n += 1
        }
        return out.map { NachtAbschnitt(von: $0.von, bis: $0.bis, unterkunft: $0.u,
                                        ersteNacht: Datum.naechte(start, $0.von) + 1, letzteNacht: Datum.naechte(start, $0.bis)) }
    }

    /// Gebuchte Nächte der ganzen Reise
    var naechteGebucht: Int {
        guard !istOption else { return 0 }
        return tage.dropLast().filter { unterkunft(nacht: $0.schluessel) != nil }.count
    }

    /// Gemerkte Unterkünfte, noch nicht gebucht (`stayCands`)
    var unterkunftKandidaten: [Ort] {
        let quellen = Set((roh["hotels"]?.liste ?? []).compactMap { $0["src"]?.text })
        return orte.values.filter {
            $0.kategorie == "hotel" && $0.unterortVon == nil && $0.art != "hotel" && !($0.roh["park"]?.istWahr ?? false) && !quellen.contains($0.id)
        }.sorted { $0.name < $1.name }
    }

    // MARK: Gemerkt

    /// Tag, an dem ein Ort eingeplant ist (`dayOf`)
    func tag(von ortId: String) -> String? {
        tage.first { (roh["order"]?[$0.schluessel]?.textListe ?? []).contains(ortId) }?.schluessel
    }

    /// Offene gemerkte Orte (`wishes`): nicht eingeplant, keine Unterkunft, kein Platzhalter, kein weiterer Besuch
    var gemerkt: [Ort] {
        var geplant = Set<String>()
        for t in tage { geplant.formUnion(roh["order"]?[t.schluessel]?.textListe ?? []) }
        return orte.values.filter {
            $0.unterortVon == nil && !($0.roh["park"]?.istWahr ?? false) && !$0.istPlatzhalter
                && $0.kategorie != "hotel" && !geplant.contains($0.id)
        }.sorted { $0.id < $1.id } // Web: Reihenfolge des Anlegens (ids „p“ + Zeit in Base 36, `uid`)
    }

    /// Gemerkt je Ziel: zum nächsten Ziel innerhalb 100 km; bei nur einem Ziel alle (`plGm`)
    func gemerkt(bei z: PlanZiel) -> [Ort] {
        let os = planZiele
        if os.count == 1 { return gemerkt }
        guard let zl = z.lage else { return [] }
        return gemerkt.filter { o in
            guard let p = Lage.aus(o.roh) else { return false }
            var best: Int?, bd = 100_000.0
            for x in os { if let l = x.lage { let d = l.entfernung(p); if d < bd { bd = d; best = x.index } } }
            return best == z.index && zl.entfernung(p) <= 100_000
        }
    }

    // MARK: Platzhalter

    /// Alternativen eines Platzhalters (`slotAlts`)
    func alternativen(_ slotId: String) -> [Ort] {
        guard let s = orte[slotId], s.istPlatzhalter else { return [] }
        let alle = orte
        return (s.roh["alt"]?.textListe ?? []).compactMap { alle[$0] }.filter { !$0.istPlatzhalter && $0.unterortVon == nil }
    }

    /// Platzhalter, für den dieser Stopp gewählt wurde – solange nicht erledigt (`slotOf`)
    func platzhalter(fuer ortId: String) -> Ort? {
        guard let p = orte[ortId], let sid = p.roh["phx"]?.text, let s = orte[sid], s.istPlatzhalter,
              s.roh["pick"]?.text == ortId, !erledigt(ortId), tag(von: ortId) != nil else { return nil }
        return s
    }

    // MARK: Wege im Tag

    /// Gespeichertes Verkehrsmittel zum Stopp `b` am Tag (`legGet("legMode", b)`, Schlüssel „Tag|>Ort-ID“, alt „Tag|…>Ort-ID“)
    func wegart(tag: String, nach b: String) -> Wegart? {
        guard let m = roh["legMode"]?.objekt else { return nil }
        if let v = m["\(tag)|>\(b)"]?.text { return Wegart(rawValue: v) }
        let alt = m.keys.sorted().first { $0.hasPrefix("\(tag)|") && !$0.contains("|>") && $0.hasSuffix(">\(b)") }
        return alt.flatMap { m[$0]?.text }.flatMap(Wegart.init(rawValue:))
    }

    /// Vorschlag ohne Netz: kurz zu Fuß, weit mit dem Auto, sonst ÖPNV (`legMode` ohne Fahrplan)
    static func wegVorschlag(_ m: Double) -> Wegart { m < 1100 ? .fuss : m > 40_000 ? .auto : .oepnv }

    /// Tagesplan als Zeilen (`renderDay`, nur lesen). Beobachter sehen keine Platzhalter und keine Wege.
    func planZeilen(_ k: String, beobachter: Bool = false) -> [PlanZeile] {
        var z: [PlanZeile] = []
        let fl = fluege(am: k)
        let oben = fl.filter { ($0.anTag == k && $0.abTag < k) || ($0.abTag == k && fluege.first == $0 && $0.abTag <= start) }
        z += oben.map(PlanZeile.flug)
        let hs = tagesStart(k), he = tagesEnde(k)
        let ids = roh["order"]?[k]?.textListe ?? []
        let alle = orte
        let stoppsDa = ids.contains { alle[$0].map { !$0.istPlatzhalter && $0.art != "hotel" } ?? false }
        let gleich = hs != nil && hs?.id == he?.id
        let einmal = gleich && !stoppsDa
        if let hs, !einmal { z.append(.unterkunftStart(hs, wechsel: !gleich && he != nil)) }
        // Web `dayLegs`: Wege nur zu offenen Stopps, Start am vorigen OFFENEN Stopp (prevOpen), sonst am zuletzt
        // erledigten bzw. der Unterkunft (lastAny); zurück zum Hotel vom letzten offenen Stopp
        var vorher: Ort? = hs.map { Self.alsOrt($0) }
        var vorherOffen: Ort?
        var nummer = 0
        for id in ids {
            guard let o = alle[id] else { continue }
            if o.istPlatzhalter {
                if !beobachter { z.append(.platzhalter(o, alternativen: alternativen(id).count)) }
                continue
            }
            if o.art != "hotel" { nummer += 1 }
            if !beobachter, let a = vorherOffen ?? vorher, let la = Lage.aus(a.roh), let lb = Lage.aus(o.roh), !erledigt(o.id) {
                let m = la.entfernung(lb)
                let g = wegart(tag: k, nach: o.id)
                z.append(.weg(von: a, nach: o, art: g ?? Self.wegVorschlag(m), gewaehlt: g != nil, meter: m, nachUnterkunft: false))
            }
            z.append(.stopp(o, nummer: nummer))
            if Lage.aus(o.roh) != nil { vorher = o; if !erledigt(o.id) { vorherOffen = o } }
        }
        if let he {
            if !beobachter, let a = vorherOffen ?? vorher, stoppsDa, let la = Lage.aus(a.roh), let lb = he.lage {
                let m = la.entfernung(lb)
                let ziel = Self.alsOrt(he)
                let g = wegart(tag: k, nach: ziel.id)
                z.append(.weg(von: a, nach: ziel, art: g ?? Self.wegVorschlag(m), gewaehlt: g != nil, meter: m, nachUnterkunft: true))
            }
            z.append(.unterkunftEnde(he, startUndZiel: einmal, wechsel: !gleich && hs != nil))
        }
        z += fl.filter { !oben.contains($0) }.map(PlanZeile.flug)
        return z
    }

    /// Unterkunft als Ort (für Wege und die Karte), ID = Unterkunft-ID, sonst „h“ wie `viaKey` (b.id || "h")
    static func alsOrt(_ u: Hotel) -> Ort {
        var o: [String: JSONWert] = ["n": .text(u.name), "c": .text("hotel"), "k": .text("hotel")]
        if let l = u.lage { o["la"] = .zahl(l.breite); o["lo"] = .zahl(l.laenge) }
        if let a = u.adresse { o["addr"] = .text(a) }
        return Ort(id: u.roh["id"]?.text ?? "h", roh: .objekt(o))
    }

    /// Stopps eines Tages ohne Unterkunft und Platzhalter (für Zähler)
    func echteStopps(_ k: String) -> [Ort] { stopps(k).filter { !$0.istPlatzhalter && $0.art != "hotel" } }

    /// Was Beobachter sehen (`obsV.plan`): done (Standard) · today · all
    var beobachterPlan: String { roh["obsV"]?["plan"]?.text ?? "done" }
    func beobachterSieht(_ schluessel: String) -> Bool { roh["obsV"]?[schluessel]?.istWahr ?? true }
    var titelbild: String? { roh["cover"]?["ph"]?.text.flatMap { $0.isEmpty ? nil : $0 } }
    var abgeschlossen: Bool { roh["fin"]?.istWahr ?? false }
}

