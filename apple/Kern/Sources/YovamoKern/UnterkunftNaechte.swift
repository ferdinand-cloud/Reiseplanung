import Foundation

/// Unterkunft je Ziel „Nacht für Nacht“ (Ferdinand 20.12.2026, Web `stayZHTML`/`stayZAssign` in 10-karte.js):
/// jede Nacht eines Ziels ist gebucht, unterwegs (Nachtflug automatisch oder von Hand, `stayU`) oder noch offen.
/// Angewählte Nächte bekommen in einem Schritt eine Unterkunft, werden „Unterwegs“ oder wieder offen.

/// Eine Nacht eines Ziels (von `tag` auf den nächsten Tag)
public struct ZielNacht: Sendable, Equatable, Identifiable {
    public let tag: String
    /// Nummer des Tages in der Reise (für die Tagesfarbe)
    public let nummer: Int
    public let unterkunft: Hotel?
    /// Flug über diese Nacht (Abflug an einem, Ankunft an einem späteren Tag)
    public let flug: Flug?
    /// von Hand auf „Unterwegs“ gesetzt (`stayU`)
    public let vonHand: Bool
    public var id: String { tag }
    /// keine Unterkunft nötig
    public var unterwegs: Bool { unterkunft == nil && (flug != nil || vonHand) }
    public var offen: Bool { unterkunft == nil && !unterwegs }
    /// „Mo 3. → Di 4.“
    public var zeitText: String { "\(ZielNacht.kurz(tag)) → \(ZielNacht.kurz(Datum.plus(tag, 1)))" }
    /// Name der Unterkunft, „Unterwegs · Flug MUC → JFK“, „Unterwegs“ oder „noch offen“
    public var zustandText: String {
        if let u = unterkunft { return u.name.isEmpty ? "Unterkunft" : u.name }
        if let f = flug { return "Unterwegs · Flug \(f.von?.code ?? "?") → \(f.nach?.code ?? "?")" }
        return vonHand ? "Unterwegs" : "noch offen"
    }
    /// „Mo 3.“ (`stayDShort`)
    public static func kurz(_ k: String) -> String {
        guard let d = Tag.datum(k) else { return k }
        let t = Tag.utc.dateComponents([.weekday, .day], from: d)
        return "\(Datum.wt[(t.weekday ?? 1) - 1]) \(t.day ?? 0)."
    }
}

/// Nächte eines Ziels am Stück mit gleichem Zustand (Planer-Zeilen, Web `plStaySegs` mit „unterwegs“)
public struct ZielNachtAbschnitt: Sendable, Equatable, Identifiable {
    public let abschnitt: NachtAbschnitt
    public let unterwegs: Bool
    public var id: String { abschnitt.von }
    public var offen: Bool { abschnitt.unterkunft == nil && !unterwegs }
}

/// Neue Belegung der angewählten Nächte
public enum NachtBelegung: Sendable, Equatable {
    /// gemerkte Unterkunft (Ort der Reise)
    case kandidat(ort: String)
    /// Unterkunft, die an diesem Ziel schon gebucht ist (`hotels[].id`)
    case unterkunft(id: String)
    case unterwegs
    case offen
}

public extension Reise {
    /// Flug über die Nacht `k` (`stayUFl`)
    func nachtFlug(_ k: String) -> Flug? {
        fluege.first { !$0.abTag.isEmpty && !$0.anTag.isEmpty && $0.anTag > $0.abTag && $0.abTag <= k && k < $0.anTag }
    }

    /// Nacht von Hand auf „Unterwegs“ (`stayUOn`)
    func nachtVonHandUnterwegs(_ k: String) -> Bool { roh["stayU"]?[k]?.istWahr ?? false }

    /// Nacht ohne Unterkunft, für die auch keine nötig ist (`nightWay`)
    func nachtUnterwegs(_ k: String) -> Bool {
        unterkunft(nacht: k) == nil && (nachtVonHandUnterwegs(k) || nachtFlug(k) != nil)
    }

    /// Alle Nächte eines Ziels mit ihrem Zustand (`stayZInfo`)
    func zielNaechte(_ z: PlanZiel) -> [ZielNacht] {
        guard !istOption else { return [] }
        let von = z.von ?? start, bis = z.bis ?? ende
        guard Tag.datum(von) != nil, Tag.datum(bis) != nil, Tag.datum(start) != nil else { return [] }
        var out: [ZielNacht] = []
        var k = max(von, start)
        while k < bis && k < ende && out.count < 400 {
            out.append(ZielNacht(tag: k, nummer: Datum.naechte(start, k) + 1, unterkunft: unterkunft(nacht: k),
                                 flug: nachtFlug(k), vonHand: nachtVonHandUnterwegs(k)))
            k = Datum.plus(k, 1)
        }
        return out
    }

    /// Nächte eines Ziels in Abschnitten: je Unterkunft, unterwegs oder offen
    func zielNachtAbschnitte(_ z: PlanZiel) -> [ZielNachtAbschnitt] {
        var out: [(von: String, bis: String, u: Hotel?, weg: Bool)] = []
        for n in zielNaechte(z) {
            if let l = out.last, l.u?.id == n.unterkunft?.id, l.weg == n.unterwegs { out[out.count - 1].bis = Datum.plus(n.tag, 1) }
            else { out.append((n.tag, Datum.plus(n.tag, 1), n.unterkunft, n.unterwegs)) }
        }
        return out.map {
            ZielNachtAbschnitt(abschnitt: NachtAbschnitt(von: $0.von, bis: $0.bis, unterkunft: $0.u,
                                                         ersteNacht: Datum.naechte(start, $0.von) + 1, letzteNacht: Datum.naechte(start, $0.bis)),
                               unterwegs: $0.weg)
        }
    }

    /// Noch offene Nächte der ganzen Reise in Abschnitten (ohne „Unterwegs“; Web `stayGaps`)
    var offeneNachtAbschnitte: [NachtAbschnitt] {
        planZiele.flatMap { zielNachtAbschnitte($0) }.filter(\.offen).map(\.abschnitt)
    }

    /// Unterkünfte mit Nächten an diesem Ziel, in Zeitfolge (eine Unterkunft kann mehrere Einträge haben)
    func unterkuenfte(an z: PlanZiel) -> [Hotel] {
        let von = z.von ?? start, bis = z.bis ?? ende
        return hotels.filter { $0.von < bis && von < $0.bis }
    }

    /// Dieselbe Unterkunft über mehrere Einträge hinweg (`stayIdent`): Quell-Ort, sonst der Eintrag selbst
    static func unterkunftKennung(_ h: Hotel) -> String {
        if let s = h.roh["src"]?.text, !s.isEmpty { return "p:" + s }
        return "h:" + h.id
    }

    /// Gemerkte Unterkünfte für dieses Ziel (`zo`, sonst das nächstgelegene Ziel), nächste zuerst; mit Entfernung zum Ziel
    func unterkunftKandidaten(fuer z: PlanZiel) -> [(ort: Ort, meter: Double?)] {
        let ziele = planZiele
        func lage(_ o: Ort) -> Lage? {
            guard let a = o.breite, let b = o.laenge else { return nil }
            return Lage(breite: a, laenge: b)
        }
        func zielVon(_ o: Ort) -> PlanZiel? {
            if let zo = o.roh["zo"]?.text, let t = ziele.first(where: { $0.gespeicherteId == zo }) { return t }
            guard ziele.count > 1, let p = lage(o) else { return nil }
            return ziele.filter { $0.lage != nil }.min { $0.lage!.entfernung(p) < $1.lage!.entfernung(p) }
        }
        return unterkunftKandidaten
            .filter { o in zielVon(o).map { $0.index == z.index } ?? true }
            .map { o in (ort: o, meter: lage(o).flatMap { p in z.lage.map { $0.entfernung(p) } }) }
            .sorted { a, b in
                let x = a.meter ?? 1e12, y = b.meter ?? 1e12
                return x != y ? x < y : a.ort.name.localizedCompare(b.ort.name) == .orderedAscending
            }
    }
}

extension ReiseBearbeiten {
    static func naechteBelegenFehler(_ o: O, _ b: NachtBelegung) -> String? {
        switch b {
        case .kandidat(let p):
            guard let x = ort(o, p), case .zahl? = x["la"], case .zahl? = x["lo"] else { return "Für diese Unterkunft fehlt die Lage auf der Karte." }
            return nil
        case .unterkunft(let id):
            return (o["hotels"]?.liste ?? []).contains { $0["id"]?.text == id } ? nil : "Diese Unterkunft gibt es nicht mehr."
        case .unterwegs, .offen:
            return nil
        }
    }

    /// Angewählte Nächte neu belegen (`stayZAssign`): betroffene Unterkünfte geben die Nächte ab; was übrig bleibt, wird in
    /// zusammenhängende Abschnitte geteilt (ein `hotels`-Eintrag je Abschnitt, gleiche Unterkunft = gleicher `src`).
    /// `ziel` = ID des Ziels (für `zo`), `stamm` = Grundlage für neue IDs („h…“/„p…“ + Zähler).
    static func naechteBelegen(_ o: inout O, _ naechte: [String], _ b: NachtBelegung, _ ziel: String?, _ stamm: String) {
        let start = o["start"]?.text ?? "", ende = o["end"]?.text ?? ""
        guard gueltig(start), gueltig(ende), ende > start, naechteBelegenFehler(o, b) == nil else { return }
        var alle: [String] = []
        var k = start
        while k < ende && alle.count < 400 { alle.append(k); k = Datum.plus(k, 1) }
        let wahl = Set(naechte)
        let s0 = alle.filter { wahl.contains($0) }
        guard !s0.isEmpty else { return }

        let kennung = { (h: O) -> String in
            if let s = h["src"]?.text, !s.isEmpty { return "p:" + s }
            return "h:" + (h["id"]?.text ?? "")
        }
        let hs = (o["hotels"]?.liste ?? []).compactMap(\.objekt)
        var zielKennung = "", vorlage: O?
        switch b {
        case .unterkunft(let id):
            guard let h = hs.first(where: { $0["id"]?.text == id }) else { return }
            zielKennung = kennung(h); vorlage = h
        case .kandidat(let p):
            guard let x = ort(o, p) else { return }
            zielKennung = "p:" + p
            vorlage = ["n": x["n"] ?? .text("Unterkunft"), "la": x["la"] ?? .zahl(0), "lo": x["lo"] ?? .zahl(0),
                       "addr": x["addr"] ?? .text(""), "src": .text(p)]
        case .unterwegs, .offen:
            break
        }

        var gruppen: [String: [O]] = [:], reihe: [String] = []
        for h in hs {
            let id = kennung(h)
            if gruppen[id] == nil { reihe.append(id) }
            gruppen[id, default: []].append(h)
        }
        if !zielKennung.isEmpty, gruppen[zielKennung] == nil { gruppen[zielKennung] = []; reihe.append(zielKennung) }

        var zaehler = 0
        let neu = { (praefix: String) -> String in zaehler += 1; return praefix + stamm + String(zaehler) }
        var bleibt: [O] = [], weg: [(h: O, rest: Int)] = []
        for id in reihe {
            let eintraege = gruppen[id] ?? []
            let trifft = { (n: String) -> Bool in eintraege.contains { ($0["from"]?.text ?? "") <= n && n < ($0["to"]?.text ?? "") } }
            if id != zielKennung && !s0.contains(where: trifft) { bleibt += eintraege; continue }
            var hat = Set(alle.filter(trifft))
            for n in s0 { if id == zielKennung { hat.insert(n) } else { hat.remove(n) } }
            var laeufe: [(von: String, bis: String)] = []
            var offen = false
            for n in alle {
                guard hat.contains(n) else { offen = false; continue }
                if offen { laeufe[laeufe.count - 1].bis = Datum.plus(n, 1) } else { laeufe.append((n, Datum.plus(n, 1))); offen = true }
            }
            var frei = eintraege
            let basis = eintraege.first ?? vorlage ?? [:]
            for lauf in laeufe {
                var beste = -1, meist = 0
                for (j, h) in frei.enumerated() {
                    let a = max(h["from"]?.text ?? "", lauf.von), e = min(h["to"]?.text ?? "", lauf.bis)
                    let ueber = max(0, Datum.naechte(a, e))
                    if ueber > meist { meist = ueber; beste = j }
                }
                var h: O
                if beste >= 0 {
                    h = frei.remove(at: beste)
                } else {
                    let name = (basis["n"]?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    h = ["id": .text(neu("h")), "n": .text(String((name.isEmpty ? "Unterkunft" : name).prefix(80))),
                         "la": basis["la"] ?? .zahl(0), "lo": basis["lo"] ?? .zahl(0)]
                    if let a = basis["addr"]?.text, !a.isEmpty { h["addr"] = .text(a) }
                    if let s = basis["src"]?.text, !s.isEmpty { h["src"] = .text(s) }
                    let quelle = eintraege.first?["id"]?.text ?? basis["src"]?.text ?? ""
                    if let pr = o["stayB"]?[quelle]?["pr"], let hid = h["id"]?.text { buchungSetzen(&o, hid, ["pr": pr]) }
                }
                if h["from"]?.text != lauf.von { h["ci"] = nil }
                if h["to"]?.text != lauf.bis { h["co"] = nil }
                h["from"] = .text(lauf.von); h["to"] = .text(lauf.bis)
                bleibt.append(h)
            }
            weg += frei.map { (h: $0, rest: laeufe.count) }
        }
        o["hotels"] = .liste(bleibt.map { .objekt($0) })

        for g in weg {
            let h = g.h, hid = h["id"]?.text ?? ""
            let pr = o["stayB"]?[hid]?["pr"]
            if o["stayB"]?[hid] != nil { buchungSetzen(&o, hid, [:]) }
            // Unterkunft ganz ohne Nächte bleibt als Kandidat erhalten (ohne Quell-Ort: neuer Ort der Reise)
            let quelleDa = h["src"]?.text.map { ort(o, $0) != nil } ?? false
            if g.rest == 0, !quelleDa, case .zahl? = h["la"], case .zahl? = h["lo"] {
                let pid = neu("p")
                var p: O = ["id": .text(pid), "n": h["n"] ?? .text("Unterkunft"), "c": .text("hotel"), "la": h["la"]!, "lo": h["lo"]!,
                            "addr": h["addr"] ?? .text(""), "list": o["lists"]?.liste?.first?["id"] ?? .text(""), "note": .text("")]
                if let ziel, !ziel.isEmpty { p["zo"] = .text(ziel) }
                eintragSetzen(&o, "places", pid, .objekt(p))
                if let pr { buchungSetzen(&o, pid, ["pr": pr]) }
            }
        }

        if b == .unterwegs {
            for n in s0 { eintragSetzen(&o, "stayU", n, .zahl(1)) }
        } else if o["stayU"]?.objekt != nil {
            for n in s0 { eintragSetzen(&o, "stayU", n, nil) }
        }
        if case .kandidat(let p) = b, let ziel, !ziel.isEmpty, var x = ort(o, p) {
            x["zo"] = .text(ziel)
            eintragSetzen(&o, "places", p, .objekt(x))
        }
    }
}
