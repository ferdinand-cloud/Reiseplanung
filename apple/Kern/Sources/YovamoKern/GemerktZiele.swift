import Foundation

/// Gemerkte Ziele (Einträge `trips` mit `ziel: 1`): Orte „fürs nächste Mal“, unabhängig von einer Reise.
/// Nachbau von `zIn`/`zSize`/`zielFor`/`zKey`/`samePl`/`zielNew`/`zielAdd`/`zMatchTrip`/`zLinked`/`zOfferItems`/`zTake`
/// (07-ziele-suche.js). Ein Ziel hat Gebiete in `orte[]` (Rahmen `bb` = [W, S, O, N] oder Umkreis `r`, Standard 30 km).
public enum GemerktZiele {
    /// Standard-Umkreis eines Gebiets (`ZR`)
    public static let umkreis = 30_000.0

    /// Vergleichsschlüssel eines Namens (`zKey`): ohne Akzente, nur a–z/0–9, 6 Zeichen
    public static func schluessel(_ n: String) -> String {
        String(Gemerkt.norm(n).filter { $0.isASCII && ($0.isLetter || $0.isNumber) }.prefix(6))
    }

    /// Gleicher Ort (`samePl`): unter 120 m und gleicher Schlüssel
    public static func gleich(_ a: JSONWert, _ b: JSONWert) -> Bool {
        guard let x = Lage.aus(a), let y = Lage.aus(b) else { return false }
        return x.entfernung(y) < 120 && schluessel(a["n"]?.text ?? "") == schluessel(b["n"]?.text ?? "")
    }

    /// Punkt im Gebiet (`zIn`)
    public static func imGebiet(_ gebiet: JSONWert, _ p: Lage) -> Bool {
        if let bb = gebiet["bb"]?.liste?.compactMap(\.zahl), bb.count == 4 {
            let m = 0.02
            return p.laenge >= bb[0] - m && p.laenge <= bb[2] + m && p.breite >= bb[1] - m && p.breite <= bb[3] + m
        }
        guard let l = Lage.aus(gebiet) else { return false }
        return l.entfernung(p) <= (gebiet["r"]?.zahl ?? umkreis)
    }

    /// Größe eines Gebiets (`zSize`)
    static func groesse(_ gebiet: JSONWert) -> Double {
        if let bb = gebiet["bb"]?.liste?.compactMap(\.zahl), bb.count == 4 {
            return max(Lage(breite: bb[1], laenge: bb[0]).entfernung(Lage(breite: bb[3], laenge: bb[2])) / 2, 1000)
        }
        return gebiet["r"]?.zahl ?? umkreis
    }

    /// Passendes Ziel für einen Punkt: das kleinste Gebiet, in dem er liegt (`zielFor`)
    public static func zielFuer(_ ziele: [Reise], _ p: Lage) -> Reise? {
        var best: Reise?, bs = Double.infinity
        for z in ziele {
            for g in z.roh["orte"]?.liste ?? [] where imGebiet(g, p) {
                let s = groesse(g)
                if s < bs { bs = s; best = z }
            }
        }
        return best
    }

    /// Schon in einem Ziel gemerkt? (`zFind`)
    public static func finden(_ ziele: [Reise], _ q: JSONWert) -> (ziel: Reise, ort: String)? {
        for z in ziele.sorted(by: { $0.name < $1.name }) {
            for (id, p) in z.roh["places"]?.objekt ?? [:] where gleich(p, q) { return (z, id) }
        }
        return nil
    }

    /// Neues Ziel (`zielNew`): Eintrag ohne Zeitraum mit `ziel: 1` und einem Gebiet
    public static func neuesZiel(id: String, name: String, gebiet: JSONWert) -> JSONWert {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        var r = ReiseAnlegen.reise(id: id, name: n.isEmpty ? "Neues Ziel" : n, start: "", ende: "", ziele: [])
        if case .objekt(var o) = r {
            o["orte"] = .liste([gebiet])
            o["ziel"] = .zahl(1)
            o["opt"] = nil
            r = .objekt(o)
        }
        return r
    }

    /// Gebiet als Umkreis um einen Punkt
    public static func gebiet(id: String, name: String, _ l: Lage, radius: Double = umkreis) -> JSONWert {
        .objekt(["id": .text(id), "n": .text(name), "la": .zahl(runden(l.breite, 5)), "lo": .zahl(runden(l.laenge, 5)), "r": .zahl(radius)])
    }

    static func runden(_ x: Double, _ n: Int) -> Double { let f = pow(10.0, Double(n)); return (x * f).rounded() / f }

    /// Eintrag eines gemerkten Orts im Ziel (`zielAdd`)
    public static func eintrag(_ q: JSONWert, uid: String?, nutzerName: String?, jetzt: Double) -> JSONWert {
        let c = q["c"]?.text ?? ""
        var p: [String: JSONWert] = [
            "n": .text(String((q["n"]?.text ?? "Ort").prefix(80))),
            "c": .text(Gemerkt.kategorien.contains(c) || c == "hotel" ? c : "sight"),
            "la": .zahl(runden(q["la"]?.zahl ?? 0, 6)), "lo": .zahl(runden(q["lo"]?.zahl ?? 0, 6)),
            "addr": .text(String((q["addr"]?.text ?? "").prefix(120))),
            "note": .text(String((q["note"]?.text ?? "").prefix(400))),
            "at": .zahl(jetzt.rounded(.down))
        ]
        for f in ["rec", "gid"] { if let v = q[f], v != .null { p[f] = v } }
        if let s = q["src"]?.text, s.hasPrefix("http://") || s.hasPrefix("https://") { p["src"] = .text(String(s.prefix(500))) }
        if let i = q["imp"]?.text { p["imp"] = .text(String(i.prefix(80))) }
        if let uid, !uid.isEmpty { p["by"] = .text(uid); if let n = nutzerName, !n.isEmpty { p["byn"] = .text(n) } }
        return .objekt(p)
    }

    // MARK: Aus Zielen in eine Reise übernehmen

    public struct Angebot: Sendable, Equatable, Identifiable {
        public let ziel: String
        public let zielName: String
        public let ort: Ort
        public var id: String { ziel + "/" + ort.id }
    }

    /// Passende Ziele (`zMatchTrip`): ein Ziel der Reise oder eine Unterkunft liegt im Gebiet bzw. unter 40 km entfernt
    static func passend(_ reise: Reise, _ ziele: [Reise]) -> [Reise] {
        let pts = ((reise.roh["orte"]?.liste ?? []) + (reise.roh["hotels"]?.liste ?? [])).compactMap(Lage.aus)
        return ziele.filter { z in
            let gs = z.roh["orte"]?.liste ?? []
            return pts.contains { p in gs.contains { g in imGebiet(g, p) || (Lage.aus(g).map { $0.entfernung(p) < 40_000 } ?? false) } }
        }.sorted { $0.name < $1.name }
    }

    /// Schon in der Reise (`zLinked`)
    static func verknuepft(_ reise: Reise, ziel: String, _ p: Ort) -> Bool {
        let ref = ziel + "/" + p.id
        return reise.orte.values.contains { q in q.roh["zl"]?.text == ref || gleich(q.roh, p.roh) }
    }

    /// Besucht (`zIsVis`, vereinfacht): in einer der bekannten Reisen erledigt, öfter als beim Merken (`vb`)
    static func besucht(_ ziel: String, _ p: Ort, in reisen: [Reise]) -> Bool {
        let ref = ziel + "/" + p.id
        var n = 0
        for t in reisen where !(t.roh["ziel"]?.istWahr ?? false) {
            for (k, q) in t.roh["places"]?.objekt ?? [:] where q["of"] == nil && (q["zl"]?.text == ref || gleich(q, p.roh)) {
                let besuche = [k] + (t.roh["places"]?.objekt ?? [:]).filter { $0.value["of"]?.text == k }.map(\.key)
                if besuche.contains(where: { t.erledigt($0) }) { n += 1 }
                break
            }
        }
        return n > Int(sicher: p.roh["vb"]?.zahl ?? 0)
    }

    /// Gemerkte Orte aus passenden Zielen, die die Reise noch nicht hat (`zOfferItems`)
    public static func angebot(fuer reise: Reise, ziele: [Reise]) -> [Angebot] {
        guard !(reise.roh["ziel"]?.istWahr ?? false) else { return [] }
        var out: [Angebot] = []
        for z in passend(reise, ziele) {
            let orte = z.orte.values.filter { Lage.aus($0.roh) != nil && $0.unterortVon == nil }.sorted { $0.name < $1.name }
            for p in orte where !verknuepft(reise, ziel: z.id, p) && !besucht(z.id, p, in: [reise]) {
                out.append(Angebot(ziel: z.id, zielName: z.name, ort: p))
            }
        }
        return out
    }

    /// Als neue Orte der Reise (`zTake`): Felder übernehmen, `zl` verweist aufs Ziel
    public static func uebernehmen(_ a: [Angebot], neueId: () -> String) -> GemerktAenderung {
        .anlegen(a.map { x in
            var q: [String: JSONWert] = ["zl": .text(x.ziel + "/" + x.ort.id)]
            for f in ["n", "c", "la", "lo", "addr", "note", "rec", "gid"] { if let v = x.ort.roh[f], v != .null { q[f] = v } }
            if q["addr"] == nil { q["addr"] = .text("") }
            if q["note"] == nil { q["note"] = .text("") }
            return GemerktNeu(id: neueId(), eintrag: .objekt(q))
        })
    }
}

public extension Lage {
    /// Lage aus einem Eintrag mit `la`/`lo` (nur echte Zahlen, wie `hasLoc`)
    static func von(_ roh: JSONWert) -> Lage? { aus(roh) }
}
