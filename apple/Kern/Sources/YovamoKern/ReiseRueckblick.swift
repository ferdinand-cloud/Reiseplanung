import Foundation

/// Reise-Rückblick, Reise-Story und PDF der ganzen Reise (19-start-rueckblick.js `trcHTML`/`trsSlides`/`trsDayPhotos`,
/// 09-profil.js `tripStats`, 05-export-offline.js `pdfHTML`). Tage kommen aus `TagesRueckblick` (Planer-Thread).

/// Zahlen einer Reise (`tripStats`)
public struct ReiseZahlen: Sendable, Equatable {
    public var tage = 0
    public var orte = 0
    public var fotos = 0
    public var km = 0
    public var fluege = 0
    public var flugKm = 0
    public var lieblinge = 0
    public var ziele = 0

    /// Tage einer laufenden Reise bis einschließlich heute (Profil `allStats`, Jahresrückblick); nil bei ungültigem Datum
    public static func bisherigeTage(start: String, heute: String) -> Int? {
        guard let a = Tag.datum(start), let b = Tag.datum(heute) else { return nil }
        return max(0, Int((b.timeIntervalSince(a) / 86_400).rounded()) + 1)
    }

    public init(_ r: Reise, ich: String, besitzer: String) {
        if let a = Tag.datum(r.start), let b = Tag.datum(r.ende) { tage = max(0, Int((b.timeIntervalSince(a) / 86_400).rounded()) + 1) }
        let pl = r.roh["places"]?.objekt ?? [:]
        let wurzel: (String) -> String = { id in
            if let of = pl[id]?["of"]?.text, pl[of] != nil { return of }
            return id
        }
        var gesehen = Set<String>()
        for (id, p) in pl where r.erledigt(id) && p["k"]?.text != "photo" {
            let w = wurzel(id)
            if !gesehen.contains(w), Lage.aus(pl[w] ?? p) != nil { gesehen.insert(w); orte += 1 }
        }
        var ph = Set<String>()
        for (_, l) in r.roh["photos"]?.objekt ?? [:] { ph.formUnion(l.textListe) }
        fotos = ph.count
        for (id, p) in pl where p["of"] == nil {
            let v = r.bewertung(id, von: ich, besitzer: besitzer)
            if v == 1 || v == 2 { lieblinge += 1 }
        }
        var m = 0.0
        for (_, l) in r.roh["order"]?.objekt ?? [:] {
            let pts = l.textListe.filter { r.erledigt($0) }.compactMap { pl[$0].flatMap(Lage.aus) }
            for i in pts.indices.dropLast() { m += pts[i].entfernung(pts[i + 1]) }
        }
        km = Int((m / 1000).rounded())
        for f in r.fluege where f.von != nil && f.nach != nil {
            fluege += 1
            if let a = f.von?.lage, let b = f.nach?.lage { flugKm += Int((a.entfernung(b) / 1000).rounded()) }
        }
        var cs = Set<String>()
        for z in r.roh["orte"]?.liste ?? [] where !(z["n"]?.text ?? "").isEmpty || Lage.aus(z) != nil { cs.insert(Gemerkt.norm(z["n"]?.text ?? "")) }
        ziele = cs.count
    }
}

public struct ReiseRueckblick: Sendable {
    public let reise: Reise
    public let zahlen: ReiseZahlen
    /// Tage mit Stationen (geplant oder erledigt), Tagebuch oder Fotos
    public let tage: [TagesRueckblick]
    /// Lieblingsorte: Outstanding, dann Must Have, dann nach Tag (`trcFavs`)
    public let lieblinge: [(ort: Ort, stufe: Int, tag: String?)]
    public let titelFoto: String?
    /// wessen Bewertung zählt (Beobachter: Besitzer) und wem die alte gemeinsame Bewertung gehört
    public let ich: String
    public let besitzer: String

    public init(reise r: Reise, ich: String, besitzer: String) {
        reise = r
        self.ich = ich
        self.besitzer = besitzer
        zahlen = ReiseZahlen(r, ich: ich, besitzer: besitzer)
        tage = r.tage.compactMap { TagesRueckblick(reise: r, tag: $0.schluessel) }
        var l: [(ort: Ort, stufe: Int, tag: String?)] = []
        for o in r.orte.values where o.unterortVon == nil {
            let v = r.bewertung(o.id, von: ich, besitzer: besitzer)
            if v == 1 || v == 2 { l.append((o, v, r.tag(von: o.id))) }
        }
        let sortiert = l.sorted { a, b in
            Bewertung.rang(a.stufe) != Bewertung.rang(b.stufe) ? Bewertung.rang(a.stufe) < Bewertung.rang(b.stufe)
                : (a.tag ?? "~", a.ort.name) < (b.tag ?? "~", b.ort.name)
        }
        lieblinge = sortiert
        // Titelbild: gewähltes, sonst Foto des ersten Lieblingsorts, sonst Titelbild der Reise, ohne Foto das Motiv (`trcHero`/`tripCover`)
        let alle = Self.alleFotos(r)
        if let c = r.roh["cover"]?["ph"]?.text, alle.contains(c) { titelFoto = c }
        else if let f = sortiert.lazy.compactMap({ r.fotos($0.ort.id).first }).first { titelFoto = f }
        else { titelFoto = r.titelbildAnzeige }
    }

    static func alleFotos(_ r: Reise) -> [String] {
        var out: [String] = [], s = Set<String>()
        for k in (r.roh["photos"]?.objekt ?? [:]).keys.sorted() {
            for x in r.fotos(k) where !s.contains(x) { s.insert(x); out.append(x) }
        }
        return out
    }

    /// „5.–9. Mai 2026“, „30. Dezember 2026 – 2. Januar 2027“ (`trcRange`)
    public var zeitraum: String { Self.zeitraum(reise.start, reise.ende) }

    public static func zeitraum(_ s: String, _ e: String) -> String {
        guard let a = Tag.datum(s), let b = Tag.datum(e) else { return "" }
        let m = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
        let x = Tag.utc.dateComponents([.year, .month, .day], from: a), y = Tag.utc.dateComponents([.year, .month, .day], from: b)
        let (ad, am, aj) = (x.day ?? 1, (x.month ?? 1) - 1, x.year ?? 0), (bd, bm, bj) = (y.day ?? 1, (y.month ?? 1) - 1, y.year ?? 0)
        if aj != bj { return "\(ad). \(m[am]) \(aj) – \(bd). \(m[bm]) \(bj)" }
        if am != bm { return "\(ad). \(m[am]) – \(bd). \(m[bm]) \(bj)" }
        return (ad == bd ? "" : "\(ad).–") + "\(bd). \(m[bm]) \(bj)"
    }

    /// „Montag, 4. Mai“ (`D.title`)
    public static func tagTitel(_ k: String) -> String {
        guard let d = Tag.datum(k) else { return k }
        let w = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"]
        let m = ["Jan.", "Feb.", "März", "Apr.", "Mai", "Juni", "Juli", "Aug.", "Sep.", "Okt.", "Nov.", "Dez."]
        let t = Tag.utc.dateComponents([.weekday, .day, .month], from: d)
        return "\(w[(t.weekday ?? 1) - 1]), \(t.day ?? 1). \(m[(t.month ?? 1) - 1])"
    }

    // MARK: Privates (`isPrivP`, `isPrivPh`, `privN`)

    func wurzel(_ id: String) -> String { reise.orte[id]?.unterortVon.flatMap { reise.orte[$0] != nil ? $0 : nil } ?? id }
    public func privat(ort id: String) -> Bool {
        reise.roh["privP"]?[id]?.istWahr == true || reise.roh["privP"]?[wurzel(id)]?.istWahr == true
    }
    public func privat(foto: String, ort: String) -> Bool { reise.roh["privPh"]?[foto]?.istWahr == true || privat(ort: ort) }
    public func privateNotiz(_ id: String) -> Bool { reise.roh["privN"]?[wurzel(id)]?.istWahr == true }

    // MARK: Fotos eines Tages (`trsDayPhotos`)

    /// Highlight des Tages zuerst, dann Lieblingsorte, dann gleichmäßig verteilt; je Foto einmal
    public func tagFotos(_ t: TagesRueckblick, _ n: Int) -> [(ort: String, foto: String)] {
        let alle = t.fotos
        guard !alle.isEmpty, n > 0 else { return [] }
        let note: (String) -> Int = { id in
            if let hl = t.highlight, reise.orte[id]?.name == hl { return 0 }
            let v = reise.bewertung(wurzel(id), von: ich, besitzer: besitzer)
            return v == 1 ? 1 : v == 2 ? 2 : 3
        }
        var erst: [(ort: String, foto: String)] = [], rest: [(ort: String, foto: String)] = []
        for x in alle { if note(x.ort) < 3 { erst.append(x) } else { rest.append(x) } }
        erst = erst.enumerated().sorted { a, b in note(a.element.ort) != note(b.element.ort) ? note(a.element.ort) < note(b.element.ort) : a.offset < b.offset }.map(\.element)
        var out = Array(erst.prefix(n))
        let k = n - out.count
        if k > 0, !rest.isEmpty {
            let schritt = Double(rest.count) / Double(k)
            for i in 0..<min(k, rest.count) { out.append(rest[min(rest.count - 1, Int(Double(i) * schritt))]) }
        }
        var s = Set<String>()
        return out.filter { s.insert($0.foto).inserted }
    }

    // MARK: Story (`trsSlides`)

    public enum Folie: Sendable, Equatable, Identifiable {
        case titel(foto: String?)
        case zahlen
        case route([Lage], tage: Int)
        case tag(TagesRueckblick, foto: String?)
        case foto(TagesRueckblick, ort: String, foto: String)
        case lieblinge
        case ende

        public var id: String {
            switch self {
            case .titel: return "titel"
            case .zahlen: return "zahlen"
            case .route: return "route"
            case .tag(let t, _): return "tag:" + t.tag.schluessel
            case .foto(_, _, let f): return "foto:" + f
            case .lieblinge: return "lieblinge"
            case .ende: return "ende"
            }
        }

        /// Dauer in Sekunden (`du`), 0 = bleibt stehen
        public var dauer: Double {
            switch self {
            case .titel, .tag: return 5
            case .zahlen, .route: return 6
            case .foto: return 4
            case .lieblinge: return 6.5
            case .ende: return 0
            }
        }
    }

    /// Route der erledigten Stopps je Tag (für Story und PDF)
    public var routeJeTag: [(tag: Tag, punkte: [Lage])] {
        reise.tage.compactMap { t in
            let p = reise.stopps(t.schluessel).filter { !$0.istPlatzhalter && reise.erledigt($0.id) }.compactMap { Lage.aus($0.roh) }
            return p.isEmpty ? nil : (t, p)
        }
    }

    public var folien: [Folie] {
        var out: [Folie] = [.titel(foto: titelFoto), .zahlen]
        let r = routeJeTag
        let pts = r.flatMap(\.punkte)
        if pts.count > 1 { out.append(.route(pts, tage: r.count)) }
        for t in tage {
            let ph = tagFotos(t, 5)
            if ph.isEmpty && t.geplant { continue }
            out.append(.tag(t, foto: ph.first?.foto))
            for q in ph.dropFirst() { out.append(.foto(t, ort: q.ort, foto: q.foto)) }
        }
        if !lieblinge.isEmpty { out.append(.lieblinge) }
        out.append(.ende)
        return out
    }
}
