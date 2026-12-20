import Foundation

/// Gemerkt (früher „Wunschliste“, Anzeige immer „Gemerkt“): Orte einer Reise, die noch nicht eingeplant sind.
/// Nachbau von `wishes`/`parkedWishes`/`gmAll`/`gmHead`/`dsPlan`/`dsApply`/`setPark`/`placePurge`
/// (10-karte.js, 17-wunschliste-reise.js). Daten laut docs/DATENMODELL.md › Reisen (`places`, `order`, `park`).

// MARK: - Änderungen (laufen über ReiseAenderung.gemerkt → ReiseSpeicher)

public struct GemerktTagPlan: Sendable, Equatable {
    public let tag: String
    public let ids: [String]
    public init(tag: String, ids: [String]) { self.tag = tag; self.ids = ids }
}

public struct GemerktNeu: Sendable, Equatable {
    public let id: String
    public let eintrag: JSONWert
    public init(id: String, eintrag: JSONWert) { self.id = id; self.eintrag = eintrag }
}

public enum GemerktAenderung: Sendable, Equatable {
    /// Zurückstellen bzw. wieder merken (`setPark`, `park: 1`)
    case zurueckstellen(ort: String, an: Bool)
    /// Ort ganz aus der Reise löschen (`placePurge`); Fotos bleiben im Speicher, nur die Verweise fallen weg
    case loeschen(ort: String)
    /// „Rückgängig“ nach dem Löschen (Ort oder Platzhalter; Web `undo` nach `deletePlace`): holt genau das zurück, was das Löschen
    /// entfernt hat – aus `aus`, dem Stand der Reise direkt vor dem Löschen. Alles andere bleibt, wie es inzwischen ist.
    case zurueckholen(ort: String, aus: JSONWert)
    /// „Auf Tage verteilen“ übernehmen (`dsApply`): nur Orte, die noch an keinem Tag stehen
    case verteilen([GemerktTagPlan])
    /// Mehrere Orte anlegen, z. B. aus Zielen übernehmen (`zTake`) oder geteilte Liste (`lkTake`); vorhandene IDs bleiben
    case anlegen([GemerktNeu])
    /// Ort der Reise mit seinem gemerkten Ort im Ziel verknüpfen (`fp.zl = zid/pid` in `zielMerk`)
    case verknuepfen(ort: String, ziel: String)
    /// Besuchte Orte einer nachgetragenen Reise anlegen (`rnpAddPlace`): wie `anlegen`, zusätzlich als besucht (`done`);
    /// eine Notiz im Eintrag (`note`, z. B. aus der Datei) landet wie im Web in `notes[id]`
    case nachtragen([GemerktNeu])
    /// Ziel bearbeiten (`zSaveEdit`): Name (höchstens 60 Zeichen) und Gebiete `orte[]`
    case zielBearbeiten(name: String, gebiete: [JSONWert])
    /// Geteilte Liste „Merken“ (`lkTake(false)`): neue Liste `{id, name}` (Name höchstens 40) und die Orte darin;
    /// Orte, die schon in der Reise sind (`samePl`), werden übersprungen
    case listeUebernehmen(liste: String, name: String, orte: [GemerktNeu])

    typealias O = [String: JSONWert]

    func anwenden(_ o: inout O) {
        switch self {
        case .zurueckstellen(let id, let an):
            guard var p = ReiseBearbeiten.ort(o, id) else { return }
            p["park"] = an ? .zahl(1) : nil
            ReiseBearbeiten.eintragSetzen(&o, "places", id, .objekt(p))
        case .loeschen(let id):
            Self.loeschen(&o, id)
        case .zurueckholen(let id, let aus):
            Self.zurueckholen(&o, id, aus)
        case .verknuepfen(let id, let ref):
            guard var p = ReiseBearbeiten.ort(o, id) else { return }
            p["zl"] = .text(ref)
            ReiseBearbeiten.eintragSetzen(&o, "places", id, .objekt(p))
        case .verteilen(let plan):
            for x in plan {
                for id in x.ids where ReiseBearbeiten.ort(o, id) != nil && ReiseBearbeiten.tagVon(o, id) == nil {
                    if var p = ReiseBearbeiten.ort(o, id) {
                        p["park"] = nil
                        ReiseBearbeiten.eintragSetzen(&o, "places", id, .objekt(p))
                    }
                    var l = ReiseBearbeiten.ordnung(o)[x.tag] ?? []
                    l.insert(id, at: min(ReiseBearbeiten.einfuegeStelle(o, x.tag), l.count))
                    ReiseBearbeiten.setzeOrdnung(&o, x.tag, l)
                }
            }
        case .zielBearbeiten(let name, let gebiete):
            let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
            if !n.isEmpty { o["name"] = .text(String(n.prefix(60))) }
            if !gebiete.isEmpty { o["orte"] = .liste(gebiete) }
        case .listeUebernehmen(let lid, let name, let neu):
            let da = (o["places"]?.objekt ?? [:]).values
            let frisch = neu.filter { n in !da.contains { GemerktZiele.gleich($0, n.eintrag) } }
            var ls = o["lists"]?.liste ?? []
            if !ls.contains(where: { $0["id"]?.text == lid }) {
                ls.append(.objekt(["id": .text(lid), "name": .text(String((name.isEmpty ? "Liste" : name).prefix(40)))]))
                o["lists"] = .liste(ls)
            }
            GemerktAenderung.anlegen(frisch.map { n in
                var p = n.eintrag.objekt ?? [:]
                p["list"] = .text(lid)
                return GemerktNeu(id: n.id, eintrag: .objekt(p))
            }).anwenden(&o)
        case .nachtragen(let neu):
            GemerktAenderung.anlegen(neu).anwenden(&o)
            var done = o["done"]?.objekt ?? [:]
            for n in neu where ReiseBearbeiten.ort(o, n.id) != nil { done[n.id] = .wahr(true) }
            o["done"] = .objekt(done)
            for n in neu {
                guard let t = n.eintrag["note"]?.text?.trimmingCharacters(in: .whitespacesAndNewlines), !t.isEmpty,
                      var p = ReiseBearbeiten.ort(o, n.id) else { continue }
                p["note"] = .text("")
                ReiseBearbeiten.eintragSetzen(&o, "places", n.id, .objekt(p))
                ReiseBearbeiten.eintragSetzen(&o, "notes", n.id, .text(String(t.prefix(2000))))
            }
        case .anlegen(let neu):
            let liste = o["lists"]?.liste?.first?["id"] ?? .null
            for n in neu where ReiseBearbeiten.ort(o, n.id) == nil {
                var p = n.eintrag.objekt ?? [:]
                p["id"] = .text(n.id)
                if p["list"] == nil { p["list"] = liste }
                if p["note"] == nil { p["note"] = .text("") }
                if let t = p["n"]?.text { p["n"] = .text(String(t.prefix(80))) }
                if let a = p["addr"]?.text { p["addr"] = .text(String(a.prefix(120))) }
                ReiseBearbeiten.eintragSetzen(&o, "places", n.id, .objekt(p))
            }
        }
    }

    /// `placePurge`: Ort, Tagesplan-Einträge, Zusatzfelder, Bewertungen je Person, Wege mit diesem Ort, Bildunterschriften
    static func loeschen(_ o: inout O, _ id: String) {
        guard ReiseBearbeiten.ort(o, id) != nil else { return }
        let fotos = o["photos"]?[id]?.textListe ?? []
        ReiseBearbeiten.eintragSetzen(&o, "places", id, nil)
        if var ord = o["order"]?.objekt {
            for (k, l) in ord where l.textListe.contains(id) { ord[k] = .liste(l.textListe.filter { $0 != id }.map(JSONWert.text)) }
            o["order"] = .objekt(ord)
        }
        for f in ["done", "times", "photos", "privP", "rating", "overrated", "notes", "privN"] where o[f]?.objekt?[id] != nil {
            ReiseBearbeiten.eintragSetzen(&o, f, id, nil)
        }
        for f in ["rateU", "overU"] {
            guard var m = o[f]?.objekt else { continue }
            for (u, w) in m { if var x = w.objekt, x[id] != nil { x[id] = nil; m[u] = .objekt(x) } }
            o[f] = .objekt(m)
        }
        for f in ["legMode", "legAlt", "legOpt", "legLine", "via"] {
            guard var m = o[f]?.objekt else { continue }
            let weg = m.keys.filter { k in Self.wegTeile(k).contains(id) }
            guard !weg.isEmpty else { continue }
            for k in weg { m[k] = nil }
            o[f] = .objekt(m)
        }
        for ph in fotos {
            for f in ["capt", "privPh"] where o[f]?.objekt?[ph] != nil { ReiseBearbeiten.eintragSetzen(&o, f, ph, nil) }
        }
        if let c = o["cover"]?["ph"]?.text, fotos.contains(c) { o["cover"] = nil }
    }

    /// Gegenstück zu `loeschen` (und `platzhalterLoeschen`): Ort, Stelle im Tag, Zusatzfelder, Bewertungen je Person,
    /// Wege mit diesem Ort, Bildunterschriften und Titelbild aus dem Stand `alt` vor dem Löschen zurückholen
    static func zurueckholen(_ o: inout O, _ id: String, _ alt: JSONWert) {
        guard ReiseBearbeiten.ort(o, id) == nil, let p = alt["places"]?[id] else { return }
        ReiseBearbeiten.eintragSetzen(&o, "places", id, p)
        // an dieselbe Stelle im Tag: hinter den nächsten Vorgänger, den es noch gibt, sonst an den Anfang
        for (k, l) in alt["order"]?.objekt ?? [:] {
            let vorher = l.textListe
            guard let i = vorher.firstIndex(of: id) else { continue }
            var jetzt = o["order"]?[k]?.textListe ?? []
            guard !jetzt.contains(id) else { continue }
            var stelle = 0
            for v in vorher[..<i].reversed() {
                if let j = jetzt.firstIndex(of: v) { stelle = j + 1; break }
            }
            jetzt.insert(id, at: min(stelle, jetzt.count))
            ReiseBearbeiten.eintragSetzen(&o, "order", k, .liste(jetzt.map(JSONWert.text)))
        }
        for f in ["done", "times", "photos", "privP", "rating", "overrated", "notes", "privN"] {
            if let w = alt[f]?[id] { ReiseBearbeiten.eintragSetzen(&o, f, id, w) }
        }
        for f in ["rateU", "overU"] {
            guard let am = alt[f]?.objekt else { continue }
            var m = o[f]?.objekt ?? [:]
            var geaendert = false
            for (u, w) in am {
                guard let x = w[id] else { continue }
                var e = m[u]?.objekt ?? [:]
                e[id] = x
                m[u] = .objekt(e)
                geaendert = true
            }
            if geaendert { o[f] = .objekt(m) }
        }
        for f in ["legMode", "legAlt", "legOpt", "legLine", "via"] {
            guard let am = alt[f]?.objekt else { continue }
            for (k, w) in am where Self.wegTeile(k).contains(id) { ReiseBearbeiten.eintragSetzen(&o, f, k, w) }
        }
        let fotos = alt["photos"]?[id]?.textListe ?? []
        for ph in fotos {
            for f in ["capt", "privPh"] {
                if let w = alt[f]?[ph] { ReiseBearbeiten.eintragSetzen(&o, f, ph, w) }
            }
        }
        if o["cover"] == nil, let c = alt["cover"], let ph = c["ph"]?.text, fotos.contains(ph) { o["cover"] = c }
    }

    /// Schlüssel eines Wegs zerlegen wie `split(/\|?>/)`: „Tag|>B“, „A>B“, „Tag|A>B“
    static func wegTeile(_ k: String) -> [String] {
        k.replacingOccurrences(of: "|>", with: ">").split(separator: ">", omittingEmptySubsequences: false).map(String.init)
    }
}

// MARK: - Lesen

/// Stand eines gemerkten Orts (Status-Menü `gmStMenu`)
public enum GemerktStand: String, Sendable, CaseIterable, Identifiable {
    case offen, eingeplant, zurueckgestellt
    public var id: String { rawValue }
    public var titel: String {
        switch self {
        case .offen: return "Offen"
        case .eingeplant: return "Schon eingeplant"
        case .zurueckgestellt: return "Zurückgestellt"
        }
    }
    /// Kurz für den Umschalter (Ferdinand 20.12.2026)
    public var kurz: String { self == .eingeplant ? "Eingeplant" : titel }
}

/// Ordnen nach (`GMV`); Bezirk braucht die Bezirksgrenzen der Karte (Web `nbOf`), sonst fällt er auf Kategorie zurück (`gmView0`).
/// „Tag“ (Ferdinand 20.12.2026, nur iPhone): eingeplante Orte je Tag, offene beim nächstgelegenen Tag.
public enum GemerktOrdnung: String, Sendable, CaseIterable, Identifiable {
    case bezirk, gruppe, kategorie, tag, entfernung, ziel, name
    public var id: String { rawValue }
    public var titel: String {
        switch self {
        case .bezirk: return "Bezirk"
        case .gruppe: return "Gruppe"
        case .kategorie: return "Kategorie"
        case .tag: return "Tag"
        case .entfernung: return "Entfernung"
        case .ziel: return "Ziel"
        case .name: return "Name"
        }
    }
}

public struct GemerktAbschnitt: Sendable, Equatable, Identifiable {
    public let id: String
    public let titel: String
    public let orte: [Ort]
}

public enum Gemerkt {
    /// Reihenfolge der Kategorien wie `CATS`
    public static let kategorien = ["essen", "cafe", "bar", "kultur", "aussicht", "sight", "park", "shop", "erlebnis", "event"]

    /// Kleinbuchstaben ohne Akzente (`norm`)
    public static func norm(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "de_DE")).lowercased()
    }

    /// Suche in Name, Adresse, Notiz (`qMatch`)
    public static func passt(_ o: Ort, suche: String) -> Bool {
        let q = norm(suche.trimmingCharacters(in: .whitespaces))
        guard !q.isEmpty else { return true }
        let feld = [o.name, o.adresse ?? "", o.roh["note"]?.text ?? ""].map(norm).joined(separator: " ")
        return q.split(separator: " ").allSatisfy { feld.contains($0) }
    }
}

public extension Reise {
    /// Alle Tage, an denen ein Ort steht → Tag
    private var tagJeOrt: [String: String] {
        var m: [String: String] = [:]
        for t in tage { for id in roh["order"]?[t.schluessel]?.textListe ?? [] where m[id] == nil { m[id] = t.schluessel } }
        return m
    }

    /// Gemerkte Orte je Stand (`gmAll`): Offen = `wishes`, Eingeplant = an einem Tag, Zurückgestellt = `parkedWishes`.
    /// Ohne Unterkünfte, Platzhalter und weitere Besuche.
    func gemerkt(_ stand: GemerktStand) -> [Ort] {
        let tj = tagJeOrt
        return orte.values.filter { o in
            guard o.unterortVon == nil, !o.istPlatzhalter, o.kategorie != "hotel", o.art != "hotel" else { return false }
            let park = o.roh["park"]?.istWahr ?? false
            switch stand {
            case .offen: return !park && tj[o.id] == nil
            case .eingeplant: return tj[o.id] != nil
            case .zurueckgestellt: return park && tj[o.id] == nil
            }
        }.sorted { Gemerkt.norm($0.name) < Gemerkt.norm($1.name) }
    }

    /// Tag eines eingeplanten Orts
    func gemerktTag(_ ortId: String) -> String? { tagJeOrt[ortId] }

    /// Bezug „nah am Tag“ (`gmAnch`): Stopps des Tages, sonst Unterkunft der Nacht, sonst Ziel des Tages, sonst erstes Ziel
    func gemerktBezug(tag k: String?) -> [Lage] {
        if let k {
            let a = stopps(k).compactMap { Lage.aus($0.roh) }
            if !a.isEmpty { return a }
            if let h = unterkunft(nacht: k)?.lage ?? unterkunftEnde(k)?.lage { return [h] }
            if let zid = tagZiel[k], let z = planZiele.first(where: { $0.gespeicherteId == zid })?.lage { return [z] }
        }
        if let z = planZiele.compactMap(\.lage).first { return [z] }
        return []
    }

    /// Eigener Bezug eines Tages ohne Rückfall auf das erste Ziel: Stopps, sonst Unterkunft, sonst Ziel des Tages
    private func gemerktTagBezug(_ k: String) -> [Lage] {
        let a = stopps(k).compactMap { Lage.aus($0.roh) }
        if !a.isEmpty { return a }
        if let h = unterkunft(nacht: k)?.lage ?? unterkunftEnde(k)?.lage { return [h] }
        if let zid = tagZiel[k], let z = planZiele.first(where: { $0.gespeicherteId == zid })?.lage { return [z] }
        return []
    }

    /// Ordnen nach Tag (Ferdinand 20.12.2026): eingeplante Orte unter „Tag n“ in der Reihenfolge des Tages,
    /// nicht eingeplante unter „Nah an Tag n“ (Tag mit dem kürzesten Abstand zu Stopps/Unterkunft/Ziel des Tages, nächster zuerst).
    /// Ohne Lage oder ohne Tag mit Bezug: „Ohne Tag“ zuletzt. Abschnitt-IDs „t:“/„n:“ + Tagesschlüssel.
    func gemerktNachTag(_ orte: [Ort]) -> [GemerktAbschnitt] {
        let bezuege = tage.map { ($0, gemerktTagBezug($0.schluessel)) }.filter { !$0.1.isEmpty }
        let tj = tagJeOrt
        var plan: [String: [Ort]] = [:], nahe: [String: [(Ort, Double)]] = [:], ohne: [Ort] = []
        for o in orte {
            if let k = tj[o.id] { plan[k, default: []].append(o); continue }
            var best: String?, bd = Double.infinity
            for (t, b) in bezuege { if let d = Reise.gemerktEntfernung(o, b), d < bd { bd = d; best = t.schluessel } }
            if let best { nahe[best, default: []].append((o, bd)) } else { ohne.append(o) }
        }
        var out: [GemerktAbschnitt] = []
        for t in tage {
            let k = t.schluessel
            if let l = plan[k] {
                let folge = roh["order"]?[k]?.textListe ?? []
                let pos: (Ort) -> Int = { folge.firstIndex(of: $0.id) ?? Int.max }
                out.append(GemerktAbschnitt(id: "t:" + k, titel: "Tag \(t.nummer)", orte: l.sorted { pos($0) < pos($1) }))
            }
            if let l = nahe[k] {
                out.append(GemerktAbschnitt(id: "n:" + k, titel: "Nah an Tag \(t.nummer)",
                                            orte: l.sorted { $0.1 != $1.1 ? $0.1 < $1.1 : Gemerkt.norm($0.0.name) < Gemerkt.norm($1.0.name) }.map { $0.0 }))
            }
        }
        if !ohne.isEmpty { out.append(GemerktAbschnitt(id: "t:", titel: "Ohne Tag", orte: ohne.sorted { Gemerkt.norm($0.name) < Gemerkt.norm($1.name) })) }
        return out
    }

    /// Kürzeste Entfernung zum Bezug (`gmD`)
    static func gemerktEntfernung(_ o: Ort, _ bezug: [Lage]) -> Double? {
        guard let p = Lage.aus(o.roh), !bezug.isEmpty else { return nil }
        return bezug.map { $0.entfernung(p) }.min()
    }

    /// Nächstes Ziel innerhalb 100 km (`zielOfP`)
    func gemerktZiel(_ o: Ort) -> PlanZiel? {
        guard let p = Lage.aus(o.roh) else { return nil }
        var best: PlanZiel?, bd = 100_000.0
        for z in planZiele { if let l = z.lage { let d = l.entfernung(p); if d < bd { bd = d; best = z } } }
        return best
    }

    /// Liste in Abschnitten; innerhalb eines Abschnitts nah am Tag zuerst (wie `gmList`)
    /// `bezirk`: Bezirk eines Orts (Web `nbOf`), nur für Ordnen nach Bezirk
    func gemerktAbschnitte(_ orte: [Ort], ordnung: GemerktOrdnung, tag: String?, bezirk: ((Ort) -> String?)? = nil) -> [GemerktAbschnitt] {
        let bezug = gemerktBezug(tag: tag)
        let nah: (Ort, Ort) -> Bool = { a, b in
            let x = Reise.gemerktEntfernung(a, bezug) ?? .infinity, y = Reise.gemerktEntfernung(b, bezug) ?? .infinity
            return x != y ? x < y : Gemerkt.norm(a.name) < Gemerkt.norm(b.name)
        }
        switch ordnung {
        case .bezirk:
            // Web `gmList` sonst-Zweig: je Bezirk, Abschnitte nach nächstem Ort, „Ohne Bezirk“ zuletzt
            var g: [String: [Ort]] = [:]
            for o in orte { g[bezirk?(o) ?? "", default: []].append(o) }
            let abst: ([Ort]) -> Double = { l in l.compactMap { Reise.gemerktEntfernung($0, bezug) }.min() ?? .infinity }
            return g.keys.sorted { a, b in
                if a.isEmpty != b.isEmpty { return b.isEmpty }
                let x = abst(g[a]!), y = abst(g[b]!)
                return x != y ? x < y : a < b
            }.map { k in GemerktAbschnitt(id: "b:" + k, titel: k.isEmpty ? "Ohne Bezirk" : k, orte: g[k]!.sorted(by: nah)) }
        case .tag:
            return gemerktNachTag(orte)
        case .name:
            return orte.isEmpty ? [] : [GemerktAbschnitt(id: "alle", titel: "", orte: orte.sorted { Gemerkt.norm($0.name) < Gemerkt.norm($1.name) })]
        case .entfernung:
            return orte.isEmpty ? [] : [GemerktAbschnitt(id: "alle", titel: "", orte: orte.sorted(by: nah))]
        case .kategorie:
            var g: [String: [Ort]] = [:]
            for o in orte { g[Gemerkt.kategorien.contains(o.kategorie) ? o.kategorie : "", default: []].append(o) }
            return (Gemerkt.kategorien + [""]).compactMap { k -> GemerktAbschnitt? in
                guard let l = g[k], !l.isEmpty else { return nil }
                return GemerktAbschnitt(id: "k:" + k, titel: k, orte: l.sorted(by: nah))
            }
        case .gruppe:
            // Web `gmsort` „Gruppe“: ein Ort in mehreren Gruppen steht in jeder; ohne Gruppe zuletzt
            let gs = gruppen
            var out: [GemerktAbschnitt] = gs.compactMap { gr in
                let l = orte.filter { gruppenIds($0).contains(gr.id) }
                return l.isEmpty ? nil : GemerktAbschnitt(id: "g:" + gr.id, titel: gr.name, orte: l.sorted(by: nah))
            }
            let bekannt = Set(gs.map(\.id))
            let ohne = orte.filter { gruppenIds($0).allSatisfy { !bekannt.contains($0) } }
            if !ohne.isEmpty { out.append(GemerktAbschnitt(id: "g:", titel: "Ohne Gruppe", orte: ohne.sorted(by: nah))) }
            return out
        case .ziel:
            var g: [String: [Ort]] = [:], namen: [String: String] = [:], folge: [String] = []
            for z in planZiele { folge.append(z.id); namen[z.id] = z.name }
            for o in orte { g[gemerktZiel(o)?.id ?? "", default: []].append(o) }
            return (folge + [""]).compactMap { k -> GemerktAbschnitt? in
                guard let l = g[k], !l.isEmpty else { return nil }
                return GemerktAbschnitt(id: "z:" + k, titel: k.isEmpty ? "Weiter weg" : namen[k] ?? "Ziel", orte: l.sorted(by: nah))
            }
        }
    }
}

// MARK: - Auf Tage verteilen (`dsPlan`)

public struct GemerktVerteilung: Sendable, Equatable {
    public let tag: Tag
    public let orte: [Ort]
    /// schon geplante Stopps an dem Tag
    public let vorher: Int
}

public extension Reise {
    /// Tage ab heute (bzw. alle, wenn die Reise noch nicht begonnen hat), mit Reisetag-Hinweis (Flug, An-/Abreise)
    private func verteilTage(heute: String) -> [(Tag, Bool)] {
        let ts = tage.filter { $0.schluessel >= heute }
        let erster = tage.first?.schluessel, letzter = tage.last?.schluessel
        return ts.map { t -> (Tag, Bool) in
            let k = t.schluessel
            let hinweis = !fluege(am: k).isEmpty
                || (k == erster && !(roh["arr"]?.text ?? "").isEmpty)
                || (k == letzter && !(roh["dep"]?.text ?? "").isEmpty)
            return (t, hinweis)
        }
    }

    /// Orte nach Nähe auf die (verbleibenden) Tage verteilen. Bereits geplante Stopps bleiben, Reisetage bekommen halb so viel.
    func gemerktVerteilen(_ pool: [Ort], heute: String) -> [GemerktVerteilung] {
        let ps = pool.filter { Lage.aus($0.roh) != nil }
        let ds = verteilTage(heute: heute)
        guard !ds.isEmpty, !ps.isEmpty else { return [] }
        let lage: (Ort) -> Lage = { Lage.aus($0.roh)! }
        let ex: [[Lage]] = ds.map { d in stopps(d.0.schluessel).filter { $0.art != "hotel" }.compactMap { Lage.aus($0.roh) } }
        let n = ps.count
        let tot = n + ex.reduce(0) { $0 + $1.count }
        let per = Int((Double(tot) / Double(ds.count)).rounded(.up))
        var cap = ds.indices.map { i -> Int in
            var c = per - ex[i].count
            if ds[i].1 { c = Int((Double(c) / 2).rounded(.up)) }
            return max(0, c)
        }
        while cap.reduce(0, +) < n { cap = cap.map { $0 + 1 } }
        func mitte(_ a: [Lage]) -> Lage? {
            guard !a.isEmpty else { return nil }
            return Lage(breite: a.map(\.breite).reduce(0, +) / Double(a.count), laenge: a.map(\.laenge).reduce(0, +) / Double(a.count))
        }
        var ctr: [Lage?] = ex.map(mitte)
        let alle = mitte(ps.map(lage))!
        // Startpunkte: vorhandene Stopps eines Tages, sonst möglichst weit auseinanderliegende Orte
        for i in ds.indices where ctr[i] == nil {
            var best = ps[0], bd = -1.0
            let da = ctr.compactMap { $0 }
            for p in ps {
                let m = da.isEmpty ? lage(p).entfernung(alle) : da.map { $0.entfernung(lage(p)) }.min()!
                if m > bd { bd = m; best = p }
            }
            ctr[i] = lage(best)
        }
        var asg = [Int](repeating: -1, count: n)
        for _ in 0..<12 {
            var paare: [(Double, Int, Int)] = []
            for (a, p) in ps.enumerated() { for (b, c) in ctr.enumerated() { paare.append((lage(p).entfernung(c!), a, b)) } }
            paare.sort { $0.0 != $1.0 ? $0.0 < $1.0 : ($0.1, $0.2) < ($1.1, $1.2) }
            var left = cap
            asg = [Int](repeating: -1, count: n)
            for x in paare where asg[x.1] < 0 && left[x.2] > 0 { asg[x.1] = x.2; left[x.2] -= 1 }
            ctr = ds.indices.map { i -> Lage? in mitte(ex[i] + ps.indices.filter { asg[$0] == i }.map { lage(ps[$0]) }) ?? ctr[i] }
        }
        // je Tag in kurze Reihenfolge (nächster Nachbar ab letztem Stopp bzw. Unterkunft)
        return ds.indices.compactMap { i -> GemerktVerteilung? in
            let k = ds[i].0.schluessel
            var rest = ps.indices.filter { asg[$0] == i }.map { ps[$0] }
            guard !rest.isEmpty else { return nil }
            var at: Lage? = ex[i].last ?? (unterkunft(nacht: k) ?? unterkunftEnde(k))?.lage
            var out: [Ort] = []
            while !rest.isEmpty {
                var j = 0
                if let a = at {
                    var bd = Double.infinity
                    for (m, p) in rest.enumerated() { let d = a.entfernung(lage(p)); if d < bd { bd = d; j = m } }
                }
                at = lage(rest[j])
                out.append(rest.remove(at: j))
            }
            return GemerktVerteilung(tag: ds[i].0, orte: out, vorher: ex[i].count)
        }
    }
}

public extension Array where Element == GemerktVerteilung {
    /// Als Änderung zum Speichern
    var alsAenderung: GemerktAenderung { .verteilen(map { GemerktTagPlan(tag: $0.tag.schluessel, ids: $0.orte.map(\.id)) }) }
}

// MARK: - Liste per Link teilen (`lkPack`, Form „j“ ohne Kompression; die Web-App liest beide Formen)

public enum GemerktTeilen {
    public static let adresse = "https://ferdinand-cloud.github.io/Reiseplanung/"

    /// Link `…#liste=j<base64url(JSON)>`: höchstens 80 Orte mit Lage, nichts wird auf einem Server gespeichert
    public static func link(name: String, von: String, orte: [Ort]) -> URL? {
        let p: [JSONWert] = orte.filter { Lage.aus($0.roh) != nil }.prefix(80).map { o in
            .liste([.text(String(o.name.prefix(80))), .text(o.kategorie.isEmpty ? "sight" : o.kategorie),
                    .zahl(GemerktZiele.runden(o.breite ?? 0, 5)), .zahl(GemerktZiele.runden(o.laenge ?? 0, 5)),
                    .text(String((o.adresse ?? "").prefix(100))), .text(String((o.roh["note"]?.text ?? "").prefix(200)))])
        }
        guard !p.isEmpty else { return nil }
        let d: JSONWert = .objekt(["v": .zahl(1), "n": .text(String((name.isEmpty ? "Liste" : name).prefix(60))),
                                   "by": .text(von), "p": .liste(p)])
        guard let t = try? d.jsonText() else { return nil }
        let b = Data(t.utf8).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-").replacingOccurrences(of: "/", with: "_").replacingOccurrences(of: "=", with: "")
        return URL(string: adresse + "#liste=j" + b)
    }

    /// Empfangene Liste (`lkUnpack`)
    public struct Geteilt: Sendable, Equatable {
        public let name: String
        /// Benutzername der Person, die geteilt hat (ohne @), kann leer sein
        public let von: String
        /// Orte mit `n`, `c`, `la`, `lo`, `addr`, `note`
        public let orte: [JSONWert]
    }

    /// Code aus einem Text holen: ganzer Link `…#liste=<code>` oder nur `#liste=<code>`
    public static func code(in text: String) -> String? {
        guard let r = text.range(of: "#liste=") else { return nil }
        let c = text[r.upperBound...].prefix { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" }
        return c.count > 1 ? String(c) : nil
    }

    /// `lkUnpack`: „j“ = base64url(JSON), „z“ = base64url(deflate-raw(JSON)); höchstens 80 Orte, nur gültige Lagen.
    /// nil = unvollständig oder beschädigt
    public static func lesen(_ code: String) -> Geteilt? {
        guard let art = code.first, art == "j" || art == "z" else { return nil }
        var b = String(code.dropFirst()).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b.count % 4 != 0 { b += "=" }
        guard var d = Data(base64Encoded: b) else { return nil }
        if art == "z" {
            guard let e = entpacken(d) else { return nil }
            d = e
        }
        guard let j = try? JSONWert(jsonText: String(decoding: d, as: UTF8.self)), j["v"]?.zahl == 1, let p = j["p"]?.liste else { return nil }
        let orte: [JSONWert] = p.prefix(80).compactMap { r in
            guard let z = r.liste, let la = z.count > 2 ? z[2].zahl : nil, let lo = z.count > 3 ? z[3].zahl : nil,
                  la.isFinite, lo.isFinite, abs(la) <= 90, abs(lo) <= 180 else { return nil }
            let feld = { (i: Int) -> String in z.count > i ? (z[i].text ?? "") : "" }
            let c = feld(1)
            return .objekt(["n": .text(String((feld(0).isEmpty ? "Ort" : feld(0)).prefix(80))),
                            "c": .text(Gemerkt.kategorien.contains(c) || c == "hotel" ? c : "sight"),
                            "la": .zahl(la), "lo": .zahl(lo),
                            "addr": .text(String(feld(4).prefix(100))), "note": .text(String(feld(5).prefix(200)))])
        }
        let n = j["n"]?.text ?? ""
        return Geteilt(name: String((n.isEmpty ? "Liste" : n).prefix(60)), von: String((j["by"]?.text ?? "").prefix(20)), orte: orte)
    }

    /// deflate-raw entpacken (Web `DecompressionStream("deflate-raw")`); Apples `.zlib` ist rohes DEFLATE
    static func entpacken(_ d: Data) -> Data? {
        #if canImport(Darwin)
        return try? (d as NSData).decompressed(using: .zlib) as Data
        #else
        return nil
        #endif
    }

    /// Rahmen um alle Orte als Gebiet eines neuen Ziels (`lkTake(true)`: Mitte + `bb` [W, S, O, N])
    public static func gebiet(id: String, name: String, orte: [JSONWert]) -> JSONWert? {
        let l = orte.compactMap(Lage.aus)
        guard !l.isEmpty else { return nil }
        let w = l.map(\.laenge).min()!, o = l.map(\.laenge).max()!, s = l.map(\.breite).min()!, n = l.map(\.breite).max()!
        return .objekt(["id": .text(id), "n": .text(name),
                        "la": .zahl(GemerktZiele.runden((s + n) / 2, 5)), "lo": .zahl(GemerktZiele.runden((w + o) / 2, 5)),
                        "bb": .liste([w, s, o, n].map { .zahl(GemerktZiele.runden($0, 4)) })])
    }

    /// Begleittext wie `lkShare`
    public static func text(name: String, anzahl: Int) -> String {
        "„\(name)“ – \(anzahl) \(anzahl == 1 ? "Ort" : "Orte") in Yovamo"
    }
}

// MARK: - Formular „Ort merken“ (`wishForm`)

public enum OrtEingabe {
    public enum Lageergebnis: Sendable, Equatable { case leer, lage(Lage), unbekannt }

    /// Feld „Lage auf der Karte“ (`parseLoc`): langer Google-Maps-Link oder „40.7580, -73.9855“; leer erlaubt
    public static func lage(_ s: String) -> Lageergebnis {
        let t = s.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return .leer }
        if let l = OrteDatei.lageAusLink(t) { return .lage(l) }
        let teile = t.split(whereSeparator: { $0 == "," || $0 == ";" }).map { $0.trimmingCharacters(in: .whitespaces) }
        if teile.count == 2, let la = Double(teile[0]), let lo = Double(teile[1]), abs(la) <= 90, abs(lo) <= 180 {
            return .lage(Lage(breite: la, laenge: lo))
        }
        return .unbekannt
    }

    /// Eintrag wie `wForm` (`own: 1`, Name ≤ 80, Notiz ≤ 200, Adresse ≤ 120); nil = Name fehlt
    public static func eintrag(name: String, kategorie: String, liste: String?, adresse: String, notiz: String, lage: Lage?) -> JSONWert? {
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return nil }
        var p: [String: JSONWert] = ["own": .zahl(1), "n": .text(String(n.prefix(80))), "c": .text(kategorie.isEmpty ? "sight" : kategorie),
                                     "list": liste.map(JSONWert.text) ?? .null,
                                     "note": .text(String(notiz.trimmingCharacters(in: .whitespacesAndNewlines).prefix(200))),
                                     "addr": .text(String(adresse.trimmingCharacters(in: .whitespacesAndNewlines).prefix(120)))]
        if let lage { p["la"] = .zahl(lage.breite); p["lo"] = .zahl(lage.laenge) }
        return .objekt(p)
    }
}

// MARK: - Feld „Link oder Name einfügen“ (`zLinkParse`)

public enum LinkEingabe {
    public struct Ergebnis: Sendable, Equatable {
        /// erster Link im Text (wird als Quelle `src` gespeichert)
        public var quelle = ""
        public var name = ""
        public var lage: Lage?
        /// Hinweis wie Web (Kurzlink, Instagram/TikTok …)
        public var hinweis = ""
    }

    public static func lesen(_ text: String) -> Ergebnis {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        var out = Ergebnis()
        guard let r = t.range(of: #"https?://[^\s<>"]+"#, options: [.regularExpression, .caseInsensitive]) else {
            out.name = String(t.prefix(120)); return out
        }
        let url = String(t[r])
        out.quelle = url
        let rest = t.replacingCharacters(in: r, with: " ").split(whereSeparator: \.isWhitespace).joined(separator: " ")
        let u = URLComponents(string: url)
        let host = (u?.host ?? "").lowercased().replacingOccurrences(of: #"^www\."#, with: "", options: .regularExpression)
        let q = { (k: String) -> String? in u?.queryItems?.first { $0.name == k }?.value.flatMap { $0.isEmpty ? nil : $0 } }
        if case .lage(let l) = OrtEingabe.lage(url) { out.lage = l }
        let istKoord = { (s: String) in s.range(of: #"^-?\d+(\.\d+)?\s*,\s*-?\d+(\.\d+)?$"#, options: .regularExpression) != nil }
        if host.range(of: #"(^|\.)google\.[a-z.]+$"#, options: .regularExpression) != nil || host.hasPrefix("maps.google.") {
            let pfad = u?.percentEncodedPath ?? ""
            if let m = pfad.range(of: #"/maps/place/[^/@]+"#, options: .regularExpression) {
                let roh = String(pfad[m].dropFirst("/maps/place/".count)).replacingOccurrences(of: "+", with: " ")
                out.name = roh.removingPercentEncoding ?? roh
            }
            if out.name.isEmpty, let x = q("q") ?? q("query") ?? q("destination"), !istKoord(x) { out.name = x }
        } else if host == "maps.apple.com" {
            if let c = q("ll") ?? q("coordinate") ?? q("sll"), case .lage(let l) = OrtEingabe.lage(c) { out.lage = l }
            out.name = q("q") ?? q("name") ?? q("address") ?? ""
        } else if ["maps.app.goo.gl", "goo.gl", "maps.apple"].contains(host) {
            out.hinweis = "Kurzlinks kann die App nicht öffnen. Öffne den Link in Maps, kopiere dort den langen Link oder gib den Namen ein."
        } else if host.range(of: #"(^|\.)(instagram\.com|tiktok\.com|facebook\.com|youtube\.com|youtu\.be)$"#, options: .regularExpression) != nil {
            let dienst = host.contains("instagram") ? "Instagram" : host.contains("tiktok") ? "TikTok" : "diesem Dienst"
            out.hinweis = "Aus \(dienst) kann die App den Ort nicht lesen. Gib den Namen des Orts ein, der Link wird als Quelle gespeichert."
        }
        if out.name.isEmpty, !rest.isEmpty { out.name = String(rest.prefix(120)) }
        out.name = String(out.name.trimmingCharacters(in: .whitespaces).prefix(120))
        return out
    }
}
