import Foundation

/// Gruppen von Orten (Web 17-wunschliste-reise.js `grpName`/`gidsOf`/`inGrp`, 17c-gruppen.js `gtOpen`/`gtSave`, Ferdinand 08.12.2026):
/// `groups[gid] = {n, k}` (k: "o" Ortsgruppe, "t" Themengruppe, fehlt = automatisch nach Lage), am Ort `g` = ID oder Liste von IDs.
/// Ortsgruppen auf einem Tag bekommen eine Überschrift im Tagesplan (`dg[Tag][gid] = 1`).
public struct OrtsGruppe: Sendable, Equatable, Hashable, Identifiable {
    public let id: String
    public let name: String
    /// "o" Ortsgruppe, "t" Themengruppe, nil = automatisch
    public let art: String?
}

/// Stand eines Gruppenorts für einen Tag (`gtState`)
public enum GruppeStand: Sendable, Equatable {
    /// schon an diesem Tag
    case hier
    /// auf dieser Reise schon besucht (Tag des Besuchs) – Einplanen legt einen weiteren Besuch an
    case besucht(tag: String?)
    /// an einem anderen Tag eingeplant – Einplanen verschiebt ihn
    case anderer(tag: String)
    /// noch nicht eingeplant
    case frei
}

extension Reise {
    /// Höchstabstand vom Mittelpunkt für eine automatische Ortsgruppe (`GRPNAH`)
    static let gruppeNah = 2000.0

    /// Alle Gruppen der Reise, nach Name
    public var gruppen: [OrtsGruppe] {
        (roh["groups"]?.objekt ?? [:]).compactMap { k, v -> OrtsGruppe? in
            guard let n = v["n"]?.text, !n.isEmpty else { return nil }
            return OrtsGruppe(id: k, name: n, art: v["k"]?.text)
        }
        .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    public func gruppenName(_ gid: String) -> String? { roh["groups"]?[gid]?["n"]?.text }

    /// Gruppen-IDs eines Orts (`gidsOf`: Text oder Liste)
    public func gruppenIds(_ o: Ort) -> [String] {
        let g = o.roh["g"]
        if let t = g?.text { return [t] }
        return g?.textListe ?? []
    }

    /// Orte der Gruppe (`grpPlaces`): ohne weitere Besuche, Unterkünfte und Platzhalter
    public func gruppenOrte(_ gid: String) -> [Ort] {
        orte.values
            .filter { o in o.unterortVon == nil && o.art != "hotel" && o.kategorie != "hotel" && !o.istPlatzhalter && gruppenIds(o).contains(gid) }
            .sorted { $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    /// Besuche eines Orts (er selbst und weitere Besuche) mit Tag (`visitsOf`)
    func gruppenBesuche(_ id: String) -> [(id: String, tag: String)] {
        var out: [(id: String, tag: String)] = []
        for (k, v) in roh["order"]?.objekt ?? [:] {
            for x in v.textListe where x == id || orte[x]?.unterortVon == id { out.append((x, k)) }
        }
        return out.sorted { $0.tag < $1.tag }
    }

    /// Ortsgruppe? (`grpIsOrt`: ausdrücklich gesetzt, sonst alle Orte höchstens 2 km vom Mittelpunkt)
    public func gruppeIstOrt(_ gid: String) -> Bool {
        if let a = roh["groups"]?[gid]?["k"]?.text {
            if a == "o" { return true }
            if a == "t" { return false }
        }
        let ps = gruppenOrte(gid).compactMap { Lage.aus($0.roh) }
        guard ps.count >= 2 else { return true }
        let m = Lage(breite: ps.map(\.breite).reduce(0, +) / Double(ps.count), laenge: ps.map(\.laenge).reduce(0, +) / Double(ps.count))
        return ps.allSatisfy { $0.entfernung(m) <= Self.gruppeNah }
    }

    /// Stand eines Gruppenorts für den Tag `k` (`gtState`)
    public func gruppeStand(_ o: Ort, tag k: String) -> GruppeStand {
        let bs = gruppenBesuche(o.id)
        if bs.contains(where: { $0.tag == k }) { return .hier }
        if let b = bs.first(where: { erledigt($0.id) }) { return .besucht(tag: b.tag) }
        if let b = bs.first { return .anderer(tag: b.tag) }
        return .frei
    }

    /// Liegt der Ort nah am Tag? (`gtNear`, vereinfacht: 15 km um die Unterkunft, sonst um die Mitte der Stopps)
    public func gruppeNahAmTag(_ o: Ort, tag k: String) -> Bool {
        guard let l = Lage.aus(o.roh) else { return false }
        if let h = tagesStart(k)?.lage ?? tagesEnde(k)?.lage { return h.entfernung(l) < 15_000 }
        let s = stopps(k).compactMap { Lage.aus($0.roh) }
        guard !s.isEmpty else { return true }
        let m = Lage(breite: s.map(\.breite).reduce(0, +) / Double(s.count), laenge: s.map(\.laenge).reduce(0, +) / Double(s.count))
        return m.entfernung(l) < 15_000
    }

    /// Vorauswahl (`gtDefault`): noch freie Orte; bei Themengruppen nur die nah am Tag
    public func gruppeVorauswahl(_ gid: String, tag k: String) -> Set<String> {
        let ort = gruppeIstOrt(gid)
        return Set(gruppenOrte(gid).filter { o in gruppeStand(o, tag: k) == .frei && (ort || gruppeNahAmTag(o, tag: k)) }.map(\.id))
    }

    /// Gruppen mit Überschrift an diesem Tag (`dg[k]`)
    public func tagesGruppen(_ k: String) -> [String] {
        (roh["dg"]?[k]?.objekt ?? [:]).filter { $0.value.istWahr }.map(\.key).filter { gruppenName($0) != nil }.sorted()
    }
}

extension ReiseBearbeiten {
    /// Ganze Gruppe auf einen Tag legen (`gtSave`): freie Orte einplanen, an anderem Tag eingeplante verschieben,
    /// schon besuchte als weiteren Besuch (`neueIds` der Reihe nach). Ortsgruppe: zusammen mit den Gruppenorten des Tages
    /// als Block in kurzer Laufreihenfolge an der Stelle des ersten (sonst an der Einfügestelle), Überschrift `dg`.
    /// Themengruppe: nur die neuen Orte in Laufreihenfolge an der Einfügestelle.
    static func gruppeAufTag(_ o: inout O, _ gid: String, _ k: String, _ ids: [String], _ neueIds: [String]) {
        let r = Reise(id: "", roh: .objekt(o))
        let istOrt = r.gruppeIstOrt(gid)
        var neu: [String] = []
        var ni = 0
        for id in ids {
            guard let p = r.orte[id], let q = ort(o, id) else { continue }
            switch r.gruppeStand(p, tag: k) {
            case .hier:
                continue
            case .besucht:
                guard ni < neueIds.count else { continue }
                let nid = neueIds[ni]
                ni += 1
                var c: O = ["id": .text(nid), "of": .text(id)]
                for f in ["n", "c", "addr", "la", "lo", "note", "list", "g", "web", "tel"] { if let v = q[f] { c[f] = v } }
                eintragSetzen(&o, "places", nid, .objekt(c))
                neu.append(nid)
            case .anderer:
                guard let v = r.gruppenBesuche(id).first(where: { $0.tag != k && !erledigt(o, $0.id) }) else { continue }
                setzeOrdnung(&o, v.tag, (ordnung(o)[v.tag] ?? []).filter { $0 != v.id })
                neu.append(v.id)
            case .frei:
                var p2 = q
                p2["park"] = nil
                eintragSetzen(&o, "places", id, .objekt(p2))
                neu.append(id)
            }
        }
        guard !neu.isEmpty else { return }
        let liste = ordnung(o)[k] ?? []
        let alt: [String] = istOrt ? liste.filter { x in
            guard !istHotelStopp(o, x), let w = r.orte[wurzel(o, x)] else { return false }
            return r.gruppenIds(w).contains(gid)
        } : []
        let rest = liste.filter { !alt.contains($0) }
        var pos = alt.first.flatMap { liste.firstIndex(of: $0) } ?? einfuegeStelle(o, k)
        pos = min(max(0, pos - liste.prefix(pos).filter { alt.contains($0) }.count), rest.count)
        let vorher: Lage? = pos > 0 ? (ort(o, rest[pos - 1]).flatMap { Lage.aus(.objekt($0)) }) : r.tagesStart(k)?.lage
        let block = laufReihenfolge(alt + neu, ab: vorher, o)
        setzeOrdnung(&o, k, Array(rest.prefix(pos)) + block + Array(rest.dropFirst(pos)))
        if istOrt && alt.count + neu.count > 1 {
            var dg = o["dg"]?.objekt ?? [:]
            var t = dg[k]?.objekt ?? [:]
            t[gid] = .zahl(1)
            dg[k] = .objekt(t)
            o["dg"] = .objekt(dg)
        }
    }

    /// Kürzeste Laufreihenfolge nach nächstem Nachbarn ab `ab` (`gtNN`); Orte ohne Lage behalten ihren Platz in der Folge
    static func laufReihenfolge(_ ids: [String], ab: Lage?, _ o: O) -> [String] {
        var rest = ids, out: [String] = [], bei = ab
        while !rest.isEmpty {
            var bi = 0
            if let b = bei {
                var bd = Double.infinity
                for (i, id) in rest.enumerated() {
                    if let l = ort(o, id).flatMap({ Lage.aus(.objekt($0)) }) {
                        let d = b.entfernung(l)
                        if d < bd { bd = d; bi = i }
                    }
                }
            }
            let nx = rest.remove(at: bi)
            out.append(nx)
            if let l = ort(o, nx).flatMap({ Lage.aus(.objekt($0)) }) { bei = l }
        }
        return out
    }
}

extension Reise {
    /// Mitglieder einer Gruppe am Tag (`dgMembers`): Stopps des Tages, deren Ort (bzw. Ursprungsort) in der Gruppe ist
    public func tagesGruppeMitglieder(_ k: String, _ gid: String) -> [String] {
        (roh["order"]?[k]?.liste ?? []).compactMap(\.text).filter { id in
            guard let p = orte[id], p.art != "hotel" else { return false }
            let w = orte[p.unterortVon ?? id] ?? p
            return gruppenIds(w).contains(gid)
        }
    }
}

extension ReiseBearbeiten {
    /// Spots am Tag gruppieren bzw. Gruppe am Tag speichern (`dgSave`): Gruppe gleichen Namens wiederverwenden,
    /// sonst `groups[neueGruppe] = {n, k:"o"}`; gewählte Spots in die Gruppe, abgewählte Spots des Tages heraus;
    /// gewählte rücken an die Stelle des ersten zusammen; `dg[Tag][gid] = 1`.
    static func tagesGruppeSpeichern(_ o: inout O, _ k: String, _ gid0: String?, _ name: String, _ neueGruppe: String, _ ids: [String]) {
        let nm = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        let liste = ordnung(o)[k] ?? []
        let sel = liste.filter { ids.contains($0) && ort(o, $0) != nil && !istHotelStopp(o, $0) }
        guard sel.count >= 2, !nm.isEmpty else { return }
        var gruppen = o["groups"]?.objekt ?? [:]
        var gid = ""
        if let g = gid0, var alt = gruppen[g]?.objekt {
            gid = g
            if alt["n"]?.text != nm { alt["n"] = .text(nm); gruppen[g] = .objekt(alt) }
        } else if let ex = gruppen.sorted(by: { $0.key < $1.key }).first(where: { ($0.value["n"]?.text ?? "").lowercased() == nm.lowercased() }) {
            gid = ex.key
        } else {
            gid = neueGruppe
            gruppen[gid] = .objekt(["n": .text(nm), "k": .text("o")])
        }
        o["groups"] = .objekt(gruppen)
        for id in liste where ort(o, id) != nil && !istHotelStopp(o, id) {
            gruppeSetzen(&o, wurzel(o, id), gid, sel.contains(id))
        }
        guard let erster = liste.firstIndex(where: { sel.contains($0) }) else { return }
        let rest = liste.filter { !sel.contains($0) }
        let vorher = liste.prefix(erster).filter { !sel.contains($0) }.count
        setzeOrdnung(&o, k, Array(rest.prefix(vorher)) + sel + Array(rest.dropFirst(vorher)))
        var dg = o["dg"]?.objekt ?? [:]
        var t = dg[k]?.objekt ?? [:]
        t[gid] = .zahl(1)
        dg[k] = .objekt(t)
        o["dg"] = .objekt(dg)
    }

    /// Gruppe am Tag auflösen (`dgDel`): nur die Überschrift `dg[Tag][gid]` fällt weg, Spots bleiben
    static func tagesGruppeAufloesen(_ o: inout O, _ k: String, _ gid: String) {
        guard var dg = o["dg"]?.objekt, var t = dg[k]?.objekt else { return }
        t[gid] = nil
        dg[k] = t.isEmpty ? nil : .objekt(t)
        o["dg"] = .objekt(dg)
    }

    /// Ort in Gruppe aufnehmen/entfernen (`dgSetIn` + `setGids`: ein Eintrag als Text, mehrere als Liste)
    static func gruppeSetzen(_ o: inout O, _ id: String, _ gid: String, _ an: Bool) {
        guard var p = ort(o, id) else { return }
        var a: [String] = p["g"]?.liste?.compactMap(\.text) ?? (p["g"]?.text).map { [$0] } ?? []
        let drin = a.contains(gid)
        if an == drin { return }
        if an { a.append(gid) } else { a.removeAll { $0 == gid } }
        p["g"] = a.isEmpty ? nil : a.count == 1 ? .text(a[0]) : .liste(a.map { .text($0) })
        eintragSetzen(&o, "places", id, .objekt(p))
    }
}
