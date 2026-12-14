import Foundation

// Planer-Thread: Gruppen-Vorschläge (Web 17c-gruppen.js `grpSugs`/`gsSave`/`gsNo`)

/// Vorschlag für eine neue Gruppe: Ortsgruppe ("o") = mind. 3 Orte ohne Gruppe innerhalb von 300 m,
/// Themengruppe ("t") = mind. 4 Orte gleicher Kategorie ohne Gruppe, weit verstreut (> 5 km)
public struct GruppenVorschlag: Sendable, Equatable, Identifiable {
    /// "o:Name" bzw. "t:Kategorie" – „Nein“ merkt sich der Vorschlag in `gsugNo[key]`
    public let key: String
    public let art: String
    public let name: String
    public let orte: [String]
    public var id: String { key }
}

extension Reise {
    public var gruppenVorschlaege: [GruppenVorschlag] {
        let bekannt = Set(gruppen.map(\.id))
        let pool = orte.values
            .filter { o in o.unterortVon == nil && o.art != "hotel" && o.kategorie != "hotel" && !o.istPlatzhalter && o.breite != nil && o.laenge != nil
                && gruppenIds(o).allSatisfy { !bekannt.contains($0) } }
            .sorted { $0.id < $1.id }
        let nein = Set((roh["gsugNo"]?.objekt ?? [:]).keys)
        let namen = Set(gruppen.map { $0.name.lowercased() })
        func lage(_ o: Ort) -> (Double, Double) { (o.breite ?? 0, o.laenge ?? 0) }
        func mitte(_ l: [Ort]) -> (Double, Double) {
            (l.map { $0.breite ?? 0 }.reduce(0, +) / Double(l.count), l.map { $0.laenge ?? 0 }.reduce(0, +) / Double(l.count))
        }
        var out: [GruppenVorschlag] = [], benutzt = Set<String>()
        for p in pool where !benutzt.contains(p.id) {
            var ms = pool.filter { !benutzt.contains($0.id) && Geo.entfernung(lage(p), lage($0)) <= 300 }
            guard ms.count >= 3 else { continue }
            let c = mitte(ms)
            ms = pool.filter { !benutzt.contains($0.id) && Geo.entfernung(c, lage($0)) <= 300 }
            guard ms.count >= 3 else { continue }
            // Web nimmt den Namen des Viertels (Kartenebene); ohne die Ebene wie dort der Rückfall
            let n = "Bei „\(String(p.name.prefix(24)))“", key = "o:" + n
            ms.forEach { benutzt.insert($0.id) }
            if !nein.contains(key) && !namen.contains(n.lowercased()) {
                out.append(GruppenVorschlag(key: key, art: "o", name: n, orte: ms.map(\.id)))
            }
        }
        let katNamen = Dictionary(uniqueKeysWithValues: OrteDatei.kategorien.map { ($0.0, $0.1) })
        var nachKat: [String: [Ort]] = [:]
        for p in pool { nachKat[p.kategorie, default: []].append(p) }
        for k in nachKat.keys.sorted() {
            guard let ms = nachKat[k], ms.count >= 4, let n = katNamen[k] else { continue }
            let c = mitte(ms)
            guard ms.contains(where: { Geo.entfernung(c, lage($0)) > 5000 }) else { continue }
            let key = "t:" + k
            if !nein.contains(key) && !namen.contains(n.lowercased()) {
                out.append(GruppenVorschlag(key: key, art: "t", name: n, orte: ms.map(\.id)))
            }
        }
        return out
    }
}

extension ReiseBearbeiten {
    /// `gsSave` (annehmen: gleichnamige Gruppe nutzen, sonst neu mit Art) bzw. `gsNo` (nicht mehr vorschlagen)
    static func gruppenVorschlag(_ o: inout O, _ key: String, _ ids: [String], _ name: String, _ art: String, _ neu: String, _ annehmen: Bool) {
        guard annehmen else {
            var no = o["gsugNo"]?.objekt ?? [:]
            no[key] = .zahl(1)
            o["gsugNo"] = .objekt(no)
            return
        }
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !n.isEmpty else { return }
        let vorhanden = gruppeMitNamen(o, n)
        let gid = vorhanden ?? neu
        if vorhanden == nil { eintragSetzen(&o, "groups", gid, .objekt(["n": .text(n), "k": .text(art == "t" ? "t" : "o")])) }
        for id in ids {
            guard var p = ort(o, id) else { continue }
            var g: [String] = p["g"]?.liste?.compactMap(\.text) ?? (p["g"]?.text.map { [$0] } ?? [])
            guard !g.contains(gid) else { continue }
            g.append(gid)
            p["g"] = g.count == 1 ? .text(g[0]) : .liste(g.map { .text($0) })
            eintragSetzen(&o, "places", id, .objekt(p))
        }
    }

    static func gruppeNeu(_ o: inout O, _ id: String, _ name: String, _ art: String) {
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        guard !n.isEmpty, gruppeMitNamen(o, n) == nil else { return }
        eintragSetzen(&o, "groups", id, .objekt(["n": .text(n), "k": .text(art == "t" ? "t" : "o")]))
    }

    static func gruppeBearbeiten(_ o: inout O, _ gid: String, _ name: String, _ art: String) {
        guard var g = o["groups"]?[gid]?.objekt else { return }
        let n = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(40))
        if !n.isEmpty { g["n"] = .text(n) }
        if art == "o" || art == "t" { g["k"] = .text(art) } else { g["k"] = nil }
        eintragSetzen(&o, "groups", gid, .objekt(g))
    }

    static func gruppeLoeschen(_ o: inout O, _ gid: String) {
        guard o["groups"]?[gid] != nil else { return }
        eintragSetzen(&o, "groups", gid, nil)
        for (id, w) in o["places"]?.objekt ?? [:] {
            guard var p = w.objekt else { continue }
            let g: [String] = p["g"]?.liste?.compactMap(\.text) ?? (p["g"]?.text.map { [$0] } ?? [])
            guard g.contains(gid) else { continue }
            let rest = g.filter { $0 != gid }
            p["g"] = rest.isEmpty ? nil : (rest.count == 1 ? .text(rest[0]) : .liste(rest.map { .text($0) }))
            eintragSetzen(&o, "places", id, .objekt(p))
        }
    }
}
