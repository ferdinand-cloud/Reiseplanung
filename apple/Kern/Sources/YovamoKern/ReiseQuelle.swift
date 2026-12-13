import Foundation

/// Welche Fassung einer Reise eine Person sieht (wie `fbRows`/`pvCombine`/`shareMerge` in
/// src/teile/04-konto-freunde.js), nur lesend:
/// - Mitreisende lesen `priv/data` (vollständig), wenn es mindestens so neu ist wie das Reise-Dokument.
///   Ist das Reise-Dokument neuer, zeigt die App vorerst den öffentlichen Stand
///   (die Web-App fügt dann private Teile wieder ein – `privReadd`, kommt mit dem Schreiben).
/// - Beobachter lesen das Reise-Dokument plus ihre Freigabe `share/{uid}`.
public enum ReiseQuelle {
    public static func fuerMitreisende(oeffentlich: JSONWert, oeffentlichGeaendert: Double,
                                       privat: JSONWert?, privatGeaendert: Double) -> JSONWert {
        guard let privat, privat.objekt != nil else { return oeffentlich }
        return privatGeaendert >= oeffentlichGeaendert ? privat : oeffentlich
    }

    /// Wie `shareMerge`: freigegebene private Teile ergänzen, ohne Vorhandenes zu überschreiben.
    public static func fuerBeobachter(oeffentlich: JSONWert, freigabe: JSONWert?) -> JSONWert {
        guard case .objekt(var r) = oeffentlich, let sh = freigabe?.objekt else { return oeffentlich }
        for k in ["places", "notes", "capt", "done", "times", "rating"] {
            guard let quelle = sh[k]?.objekt else { continue }
            var ziel = r[k]?.objekt ?? [:]
            for (x, v) in quelle where ziel[x] == nil || ziel[x] == .null { ziel[x] = v }
            r[k] = .objekt(ziel)
        }
        for k in ["rateU", "overU"] {
            guard let quelle = sh[k]?.objekt else { continue }
            var ziel = r[k]?.objekt ?? [:]
            for (u, werte) in quelle {
                var ru = ziel[u]?.objekt ?? [:]
                for (x, v) in werte.objekt ?? [:] where ru[x] == nil || ru[x] == .null { ru[x] = v }
                ziel[u] = .objekt(ru)
            }
            r[k] = .objekt(ziel)
        }
        let orte = r["places"]?.objekt ?? [:]
        if let shFotos = sh["photos"]?.objekt {
            var fotos = r["photos"]?.objekt ?? [:]
            for (pid, liste) in shFotos where orte[pid] != nil {
                var a = fotos[pid]?.textListe ?? []
                for x in liste.textListe where !a.contains(x) { a.append(x) }
                fotos[pid] = .liste(a.map(JSONWert.text))
            }
            r["photos"] = .objekt(fotos)
        }
        if let shOrder = sh["order"]?.objekt {
            var order = r["order"]?.objekt ?? [:]
            for (dk, liste) in shOrder {
                var o = liste.textListe.filter { orte[$0] != nil }
                for id in order[dk]?.textListe ?? [] where !o.contains(id) { o.append(id) }
                order[dk] = .liste(o.map(JSONWert.text))
            }
            r["order"] = .objekt(order)
        }
        let geteilt = Array((sh["places"]?.objekt ?? [:]).keys) + Array((sh["notes"]?.objekt ?? [:]).keys)
        r["sharedMe"] = .liste(geteilt.map(JSONWert.text))
        return .objekt(r)
    }
}
