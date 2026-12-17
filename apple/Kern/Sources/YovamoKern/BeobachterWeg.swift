import Foundation

/// Bisheriger Weg für Beobachter wie die Web-App (13-kartenpunkte.js `obsWayPts`/`obsWayLeg`/`obsWayDraw`,
/// Ferdinand 16.12.2026: „Weg entlang der Strecke“, keine Luftlinie, keine Zeiten/Verkehrsmittel).
/// Punkte: Start-Unterkunft des Tages, die erlebten Orte (erledigt, Foto oder Bewertung) in Tagesreihenfolge ohne
/// Unterkunft/Platzhalter, und die End-Unterkunft nur für vergangene Tage. Die Linie entsteht Etappe für Etappe als
/// echter Weg (zu Fuß unter 1,5 km, sonst Straße); findet sich kein Weg, bleibt die Etappe leer.
public struct BeobachterEtappe: Sendable, Hashable, Identifiable {
    /// Tag (`JJJJ-MM-TT`), für die Tagesfarbe
    public let tag: String
    public let von: Lage
    public let nach: Lage
    /// zu Fuß (kurz) oder Straße
    public let zuFuss: Bool
    public var id: String {
        String(format: "bw|%.5f,%.5f>%.5f,%.5f", von.breite, von.laenge, nach.breite, nach.laenge) + (zuFuss ? "|f" : "|a")
    }
    /// unter 40 m: gerade verbinden (Web d < 40), kein Abruf nötig
    public var direkt: Bool { von.entfernung(nach) < 40 }
}

extension Reise {
    /// erlebt wie `obsSeenP`: erledigt, Foto oder Bewertung (eigene oder je Person)
    public func erlebt(_ id: String) -> Bool {
        if erledigt(id) || !fotos(id).isEmpty { return true }
        if let r = roh["rating"]?[id], r != .null { return true }
        return (roh["rateU"]?.objekt ?? [:]).values.contains { u in
            if let r = u[id], r != .null { return true }
            return false
        }
    }

    /// Punkte des bisherigen Wegs an einem Tag (`obsWayPts`)
    public func beobachterWegPunkte(tag k: String, heute: String) -> [Lage] {
        guard k <= heute else { return [] }
        var p: [Lage] = []
        if let s = tagesStart(k)?.lage { p.append(s) }
        for o in stopps(k) where o.hatLage && !o.istPlatzhalter && o.art != "hotel" && erlebt(o.id) {
            if let la = o.breite, let lo = o.laenge { p.append(Lage(breite: la, laenge: lo)) }
        }
        if k < heute, let e = tagesEnde(k)?.lage { p.append(e) }
        return p
    }

    /// Etappen des bisherigen Wegs (ein Tag oder, ohne Tag, alle Tage bis heute)
    public func beobachterEtappen(tag: String?, heute: String) -> [BeobachterEtappe] {
        let tage = tag.map { [$0] } ?? self.tage.map(\.schluessel)
        var out: [BeobachterEtappe] = []
        for k in tage {
            let p = beobachterWegPunkte(tag: k, heute: heute)
            guard p.count > 1 else { continue }
            for (a, b) in zip(p, p.dropFirst()) where a != b {
                out.append(BeobachterEtappe(tag: k, von: a, nach: b, zuFuss: a.entfernung(b) < 1500))
            }
        }
        return out
    }
}
