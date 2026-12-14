import Foundation

/// Reiseseite einer eigenen nachgetragenen Reise wie die Web-App (src/teile/09m-reiseseite-nach.js, Entwurf A „Checkliste“,
/// Ferdinand 10.12.2026): Insel „Ergänzen · x von n vollständig“ (B8), Orte je Stadt mit Bewertung (B5),
/// Orte nachtragen (B4b). Zuständig: Thread „Wunschliste und Rückblick in der iPhone-App bauen“.
public enum NachgetragenSeite {
    /// Nur der Kern zählt (`RNP_CRIT`, Ferdinand 10.12. 23:57); Zeit und Bewertungen bleiben freiwillig
    public static let kern: [Art] = [.staedte, .orte, .fotos]

    public enum Art: String, Sendable, CaseIterable { case zeit, staedte, orte, fotos, bewertungen }

    public struct Punkt: Equatable, Sendable, Identifiable {
        public let art: Art
        public let ok: Bool
        /// Anzahl (Städte, Orte, Fotos, bewertete Orte)
        public let anzahl: Int
        /// nur bei Bewertungen: Zahl der Orte
        public let von: Int
        public var id: String { art.rawValue }
    }

    public struct Gruppe: Equatable, Sendable, Identifiable {
        /// Stadt-ID, "" = weitere Orte
        public let id: String
        public let name: String
        public let zeit: String?
        public let fotos: Int
        public let orte: [Ort]
    }

    /// Gilt die Seite? Eigene nachgetragene Reise, die ich ändern darf (`rnpOk`)
    public static func gilt(_ r: Reise, kannAendern: Bool) -> Bool { kannAendern && r.roh["nach"]?.istWahr == true }

    /// Orte ohne Unterkünfte, Unterorte und Sammel-Fotospots je Stadt (`rnpPlaces`), nach Name
    public static func orte(_ r: Reise) -> [Ort] {
        let alle = r.orte
        return alle.values.filter { p in
            if p.art == "hotel" { return false }
            if let of = p.unterortVon, alle[of] != nil { return false }
            if p.art == "photo" && p.roh["rnc"]?.text != nil { return false }
            return true
        }.sorted { Gemerkt.norm($0.name) == Gemerkt.norm($1.name) ? $0.id < $1.id : Gemerkt.norm($0.name) < Gemerkt.norm($1.name) }
    }

    /// Stadt eines Orts (`rnpCityOf`): fest zugeordnet (`rnc`, "*" = keine), sonst die nächste im Umkreis; "" = keine
    public static func stadt(_ r: Reise, _ p: Ort) -> String {
        if let c = p.roh["rnc"]?.text { return c == "*" ? "" : c }
        guard let l = Lage.aus(p.roh) else { return "" }
        var best = "", bd = Double.infinity
        for s in FotoZuordnen.staedte(r.roh) {
            guard let sl = s.lage else { continue }
            let d = Geo.entfernung(sl, (l.breite, l.laenge))
            if d < s.radius && d < bd { bd = d; best = s.id }
        }
        return best
    }

    /// Zeit gilt als bekannt (`rnpTimeOk`): genauer Zeitraum oder Monate für die ganze Reise oder für jede Stadt
    public static func zeitBekannt(_ roh: JSONWert) -> Bool {
        func ok(_ z: JSONWert?) -> Bool {
            guard let z else { return false }
            return (z["a"]?.text.map { !$0.isEmpty } ?? false) || !(z["m"]?.liste ?? []).isEmpty
        }
        if ok(roh["pz"]) { return true }
        let os = roh["orte"]?.liste ?? []
        return !os.isEmpty && os.allSatisfy { ok($0["pz"]) }
    }

    public static func fotoAnzahl(_ r: Reise) -> Int {
        (r.roh["photos"]?.objekt ?? [:]).values.reduce(0) { $0 + ($1.liste?.count ?? 0) }
    }

    /// Stand aller Punkte (`rnpAll`)
    public static func alle(_ r: Reise, ich: String, besitzer: String) -> [Art: Punkt] {
        let ps = orte(r), nr = ps.filter { r.bewertung($0.id, von: ich, besitzer: besitzer) != 0 }.count
        let nph = fotoAnzahl(r), no = r.roh["orte"]?.liste?.count ?? 0
        return [
            .zeit: Punkt(art: .zeit, ok: zeitBekannt(r.roh), anzahl: 0, von: 0),
            .staedte: Punkt(art: .staedte, ok: no > 0, anzahl: no, von: 0),
            .orte: Punkt(art: .orte, ok: !ps.isEmpty, anzahl: ps.count, von: 0),
            .fotos: Punkt(art: .fotos, ok: nph > 0, anzahl: nph, von: 0),
            .bewertungen: Punkt(art: .bewertungen, ok: !ps.isEmpty && nr == ps.count, anzahl: nr, von: ps.count)
        ]
    }

    /// Kernpunkte in fester Reihenfolge (`rnpState`)
    public static func stand(_ r: Reise, ich: String, besitzer: String) -> [Punkt] {
        let a = alle(r, ich: ich, besitzer: besitzer)
        return kern.compactMap { a[$0] }
    }

    /// Orte je Stadt (Reihenfolge der Städte), danach „Weitere Orte“; Städte ohne Orte und Fotos fallen weg
    public static func gruppen(_ r: Reise) -> [Gruppe] {
        let ps = orte(r), staedte = r.roh["orte"]?.liste ?? []
        let reiseJahr = Nachtragen.Zeit(r.roh["pz"])?.jahr
        var je: [String: [Ort]] = [:], rest: [Ort] = []
        let ids = Set(staedte.compactMap { $0["id"]?.text })
        for p in ps {
            let c = stadt(r, p)
            if ids.contains(c) { je[c, default: []].append(p) } else { rest.append(p) }
        }
        var fotosJe: [String: Int] = [:]
        for (k, l) in r.roh["photos"]?.objekt ?? [:] {
            guard let p = r.orte[k] else { continue }
            fotosJe[stadt(r, p), default: 0] += l.liste?.count ?? 0
        }
        var out: [Gruppe] = []
        for s in staedte {
            guard let id = s["id"]?.text else { continue }
            let l = je[id] ?? [], n = fotosJe[id] ?? 0
            guard !l.isEmpty || n > 0 else { continue }
            var z = Nachtragen.Zeit(s["pz"])
            if z?.jahr == nil { z?.jahr = reiseJahr }
            out.append(Gruppe(id: id, name: s["n"]?.text ?? "", zeit: z.flatMap { $0.gesetzt ? $0.text : nil }, fotos: n, orte: l))
        }
        if !rest.isEmpty {
            out.append(Gruppe(id: "", name: out.isEmpty ? "" : "Weitere Orte", zeit: nil, fotos: 0, orte: rest))
        }
        return out
    }

    /// Reihenfolge beim Bewerten (`rnpRateOpen`): ein gewählter Ort, sonst alle unbewerteten, sonst alle
    public static func bewertenFolge(_ r: Reise, ich: String, besitzer: String, ort: String? = nil) -> [String] {
        if let ort { return [ort] }
        let ps = orte(r)
        let offen = ps.filter { r.bewertung($0.id, von: ich, besitzer: besitzer) == 0 }.map(\.id)
        return offen.isEmpty ? ps.map(\.id) : offen
    }

    /// Schon in der Reise? (`rnpDup`): gleicher Name und ohne Lage oder näher als 300 m
    public static func doppelt(_ r: Reise, name: String, lage: Lage?) -> Bool {
        let n = Gemerkt.norm(name)
        return orte(r).contains { p in
            guard Gemerkt.norm(p.name) == n else { return false }
            guard let a = Lage.aus(p.roh), let b = lage else { return true }
            return a.entfernung(b) < 300
        }
    }

    /// Eintrag für einen nachgetragenen Ort (`rnpAddPlace`); `quelle` = Herkunft einer Liste (`imp`)
    public static func eintrag(name: String, kategorie: String, adresse: String, lage: Lage?, quelle: String? = nil, notiz: String = "") -> JSONWert {
        var p: [String: JSONWert] = ["n": .text(String((name.isEmpty ? "Ort" : name).prefix(80))),
                                     "c": .text(kategorie.isEmpty ? "sight" : kategorie), "addr": .text(adresse)]
        if let l = lage { p["la"] = .zahl(l.breite); p["lo"] = .zahl(l.laenge) }
        if let q = quelle, !q.isEmpty { p["imp"] = .text(q) }
        if !notiz.isEmpty { p["note"] = .text(notiz) }
        return .objekt(p)
    }

    /// Zeilen aus „Links oder Namen“ (`rnpTxItems` vereinfacht): je Zeile ein Name; Links aus Google Maps
    /// (`/place/Name/@la,lo`, `?q=la,lo`) und Apple Karten (`?q=Name&ll=la,lo`) werden zerlegt.
    public struct Zeile: Equatable, Sendable {
        public let name: String
        public let lage: Lage?
        public let link: String?
    }

    public static func zeilen(_ text: String) -> [Zeile] {
        text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }.prefix(300).compactMap(zeile)
    }

    static func zeile(_ l: String) -> Zeile? {
        guard l.lowercased().hasPrefix("http"), let u = URLComponents(string: l) else {
            return Zeile(name: String(l.prefix(80)), lage: nil, link: nil)
        }
        let q = Dictionary((u.queryItems ?? []).map { ($0.name, $0.value ?? "") }, uniquingKeysWith: { a, _ in a })
        var name = "", lage: Lage?
        func paar(_ s: String) -> Lage? {
            let t = s.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespaces)) }
            guard t.count == 2, let a = t[0], let b = t[1], abs(a) <= 90, abs(b) <= 180 else { return nil }
            return Lage(breite: a, laenge: b)
        }
        let teile = u.path.split(separator: "/").map { String($0) }
        if let i = teile.firstIndex(of: "place"), i + 1 < teile.count {
            name = (teile[i + 1].removingPercentEncoding ?? teile[i + 1]).replacingOccurrences(of: "+", with: " ")
        }
        if let at = teile.first(where: { $0.hasPrefix("@") }) {
            let z = at.dropFirst().split(separator: ",")
            if z.count >= 2 { lage = paar("\(z[0]),\(z[1])") }
        }
        if let ll = q["ll"] ?? q["sll"] { lage = lage ?? paar(ll) }
        for k in ["q", "query", "name"] {
            guard let v = q[k], !v.isEmpty else { continue }
            if let p = paar(v) { lage = lage ?? p } else if name.isEmpty { name = v.replacingOccurrences(of: "+", with: " ") }
        }
        guard !name.isEmpty || lage != nil else { return nil }
        return Zeile(name: String((name.isEmpty ? "Ort" : name).prefix(80)), lage: lage, link: l)
    }
}
