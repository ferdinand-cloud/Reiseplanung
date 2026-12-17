import Foundation

/// Ein Weg zwischen zwei aufeinanderfolgenden Stopps eines Tages, für die Karte (echte Wege per Apple, keine Luftlinien).
public struct KartenWeg: Sendable, Hashable, Identifiable {
    public let von: Ort
    public let nach: Ort
    public let art: Wegart
    /// Ist die Art gespeichert (`legMode`) oder nur ein Vorschlag nach Entfernung?
    public let gespeichert: Bool
    /// Wegpunkte (`via`), über die der Weg gelenkt wird; gehören zur ID, damit ein neuer Punkt den Weg neu lädt
    public var wegpunkte: [Lage] = []
    /// Auto: Mautstraßen/Autobahnen meiden (`legOpt.av`); gehört zur ID wie die Wegpunkte
    public var meiden: String = ""
    public var id: String {
        let v = wegpunkte.map { String(format: "%.5f,%.5f", $0.breite, $0.laenge) }.joined(separator: ";")
        return "\(von.id)>\(nach.id)|\(art.rawValue)" + (v.isEmpty ? "" : "|via:\(v)") + (meiden.isEmpty ? "" : "|av:\(meiden)")
    }

    public static func == (a: KartenWeg, b: KartenWeg) -> Bool { a.id == b.id }
    public func hash(into h: inout Hasher) { h.combine(id) }
}

extension Reise {
    /// Wege eines Tages in Reihenfolge (nur Stopps mit Lage; Platzhalter ohne Lage fallen weg).
    /// Beobachter bekommen keine Wege (Privatsphäre: „Beobachter: keine Routen“); sie sehen stattdessen den bisherigen Weg (BeobachterWeg.swift).
    public func kartenWege(tag: String, beobachter: Bool) -> [KartenWeg] {
        guard !beobachter else { return [] }
        let s = stopps(tag).filter { $0.hatLage }
        guard s.count > 1 else { return [] }
        return zip(s, s.dropFirst()).compactMap { a, b in
            guard let la = a.breite, let lo = a.laenge, let lb = b.breite, let lob = b.laenge else { return nil }
            if let art = wegart(tag: tag, nach: b.id) {
                return KartenWeg(von: a, nach: b, art: art, gespeichert: true, wegpunkte: wegpunkte(tag: tag, nach: b.id),
                                 meiden: art == .auto ? wegOptionen(tag: tag, nach: b.id).meiden : "")
            }
            let m = EntdeckenListe.abstand((la, lo), (lb, lob))
            return KartenWeg(von: a, nach: b, art: Reise.wegVorschlag(m), gespeichert: false, wegpunkte: wegpunkte(tag: tag, nach: b.id))
        }
    }
}

extension Reise {
    /// Wegpunkte des Wegs zu `nach` am Tag (`legVia`): neuer Schlüssel „Tag|>Ziel“, sonst alter „Tag|Start>Ziel“
    public func wegpunkte(tag: String, nach b: String) -> [Lage] {
        guard let m = roh["via"]?.objekt else { return [] }
        func lesen(_ w: JSONWert?) -> [Lage]? {
            guard let l = w?.liste else { return nil }
            return l.compactMap { p in
                guard let q = p.liste, q.count >= 2, let la = q[0].zahl, let lo = q[1].zahl else { return nil }
                return Lage(breite: la, laenge: lo)
            }
        }
        if let v = lesen(m["\(tag)|>\(b)"]) { return v }
        let alt = m.keys.sorted().first { $0.hasPrefix("\(tag)|") && !$0.contains("|>") && $0.hasSuffix(">\(b)") && !(m[$0]?.liste?.isEmpty ?? true) }
        return alt.flatMap { lesen(m[$0]) } ?? []
    }

    /// Neuen Wegpunkt an der günstigsten Stelle einfügen (`addVia`: kleinster Umweg zwischen zwei Nachbarn)
    public static func wegpunktEinfuegen(_ q: Lage, in v: [Lage], von a: Lage, nach b: Lage) -> [Lage] {
        let pts = [a] + v + [b]
        var beste = 0, kosten = Double.infinity
        for i in 0..<(pts.count - 1) {
            let c = pts[i].entfernung(q) + q.entfernung(pts[i + 1]) - pts[i].entfernung(pts[i + 1])
            if c < kosten { kosten = c; beste = i }
        }
        var neu = v
        neu.insert(q, at: beste)
        return neu
    }

    /// Etappe des Tages mit dem kleinsten Umweg über `q` (Web bestLegFor), für „Als Wegpunkt für die Gehroute“
    public func besteEtappe(fuer q: Lage, tag: String) -> KartenWeg? {
        var beste: (KartenWeg, Double)?
        for w in kartenWege(tag: tag, beobachter: false) {
            let pts = WegVorschlaege.pfad(w)
            guard pts.count > 1 else { continue }
            var c = Double.infinity
            for j in 0..<(pts.count - 1) { c = min(c, pts[j].entfernung(q) + q.entfernung(pts[j + 1]) - pts[j].entfernung(pts[j + 1])) }
            if c < (beste?.1 ?? .infinity) { beste = (w, c) }
        }
        return beste?.0
    }
}

