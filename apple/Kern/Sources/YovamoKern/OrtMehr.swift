import Foundation

/// Menü „Mehr“ an der Ortskarte (Web `openCardMore`, 14-wege-orte.js): Danach ins Hotel, Nochmal besuchen.
extension ReiseBearbeiten {
    /// Weiterer Besuch eines Orts an Tag `k` (`revisit`): Kopie mit `of` = Ursprungsort an der Einfügestelle;
    /// ist der Ursprungsort noch gar nicht eingeplant, wird er selbst eingeplant.
    static func nochmalBesuchen(_ o: inout O, _ id: String, _ k: String, _ neueId: String) {
        let r = wurzel(o, id)
        guard var p = ort(o, r), gueltig(k) else { return }
        if besuchtAm(o, r, k) { return }
        var l = ordnung(o)[k] ?? []
        if tagVon(o, r) == nil {
            p["park"] = nil
            eintragSetzen(&o, "places", r, .objekt(p))
            l.insert(r, at: min(einfuegeStelle(o, k), l.count))
            setzeOrdnung(&o, k, l)
            return
        }
        var c: O = ["id": .text(neueId), "of": .text(r)]
        for f in ["n", "c", "addr", "la", "lo", "note", "list", "g", "web", "tel"] { if let v = p[f] { c[f] = v } }
        eintragSetzen(&o, "places", neueId, .objekt(c))
        l.insert(neueId, at: min(einfuegeStelle(o, k), l.count))
        setzeOrdnung(&o, k, l)
    }

    /// Ist der Ort (oder ein Besuch davon) an Tag `k` eingeplant? (`visitsOf(r).some(v.k === k)`)
    static func besuchtAm(_ o: O, _ r: String, _ k: String) -> Bool {
        (ordnung(o)[k] ?? []).contains { $0 == r || ort(o, $0)?["of"]?.text == r }
    }

    /// Zwischenstopp im Hotel des Tages nach `nach` (`hotelStop`): eigener Stopp `k:"hotel"` mit Verweis auf die Unterkunft
    static func hotelZwischenstopp(_ o: inout O, _ k: String, _ nach: String, _ neueId: String) {
        let reise = Reise(id: "", roh: .objekt(o))
        guard let h = reise.unterkunftEnde(k), let lage = h.lage else { return }
        let c: O = ["id": .text(neueId), "of": .text(h.id), "k": .text("hotel"), "n": .text(h.name), "c": .text("hotel"),
                    "la": .zahl(lage.breite), "lo": .zahl(lage.laenge), "addr": .text(h.adresse ?? "")]
        eintragSetzen(&o, "places", neueId, .objekt(c))
        var l = ordnung(o)[k] ?? []
        if let i = l.firstIndex(of: nach) { l.insert(neueId, at: i + 1) } else { l.append(neueId) }
        setzeOrdnung(&o, k, l)
    }
}

extension Reise {
    /// Unterkunft des Tages mit Lage (`D.hotel`, für „Danach ins Hotel“)
    public func hotelDesTages(_ k: String) -> Hotel? { unterkunftEnde(k) }

    /// Zurückgestellt (`park`)
    public func zurueckgestellt(_ id: String) -> Bool { orte[id]?.roh["park"]?.istWahr ?? false }

    /// Eingeplante Platzhalter in Tagesreihenfolge (`slotsOpen`) für „Als Alternative für …“
    public var offenePlatzhalter: [(id: String, name: String, tag: String)] {
        tage.flatMap { t in
            (roh["order"]?[t.schluessel]?.textListe ?? []).compactMap { id -> (id: String, name: String, tag: String)? in
                guard let p = orte[id], p.istPlatzhalter else { return nil }
                return (id, p.name, t.schluessel)
            }
        }
    }

    /// Ist der Ort (bzw. sein Ursprungsort) Alternative dieses Platzhalters?
    public func istAlternative(_ ortId: String, fuer slot: String) -> Bool {
        let r = orte[ortId]?.unterortVon ?? ortId
        return alternativen(slot).contains { $0.id == r }
    }
}
