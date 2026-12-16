import Foundation

public extension ChatTeilen {
    /// „Tag im Chat schicken“ (Web `chDayFrom` → Nachricht `day`): bis 25 Stopps mit Lage (ohne Unterkunft und private Orte),
    /// Gruppenname `g` nur ab zwei Spots hintereinander, `km` = Weg in Metern (gerundet, wie `fmtDist` im Web), `dt` = „Mittwoch, 16. Dezember“.
    static func tagNachricht(_ r: Reise, tag k: String) -> (nachricht: [String: Any], vorschau: String)? {
        guard let t = r.tage.first(where: { $0.schluessel == k }) else { return nil }
        let priv = r.roh["privP"]?.objekt ?? [:]
        let ids = (r.roh["order"]?[k]?.textListe ?? []).filter { id in
            guard let p = r.orte[id], p.art != "hotel", !p.istPlatzhalter, p.hatLage else { return false }
            return !(priv[id]?.istWahr ?? false)
        }.prefix(25)
        guard !ids.isEmpty else { return nil }
        var gruppe: [String: String] = [:]
        for g in r.tagesGruppen(k) {
            guard let n = r.gruppenName(g) else { continue }
            for id in r.tagesGruppeMitglieder(k, g) where gruppe[id] == nil { gruppe[id] = n }
        }
        var st: [[String: Any]] = ids.compactMap { id in
            guard let p = r.orte[id], let la = p.breite, let lo = p.laenge else { return nil }
            var o: [String: Any] = ["n": p.name, "c": p.kategorie, "la": la, "lo": lo, "addr": p.adresse ?? ""]
            if let g = gruppe[id] { o["g"] = g }
            return o
        }
        for i in st.indices {
            guard let g = st[i]["g"] as? String else { continue }
            let davor = i > 0 ? st[i - 1]["g"] as? String : nil
            let danach = i + 1 < st.count ? st[i + 1]["g"] as? String : nil
            if davor != g && danach != g { st[i]["g"] = nil }
        }
        var meter = 0.0
        for (a, b) in zip(st, st.dropFirst()) {
            if let la = a["la"] as? Double, let lo = a["lo"] as? Double, let lb = b["la"] as? Double, let ob = b["lo"] as? Double {
                meter += Lage(breite: la, laenge: lo).entfernung(Lage(breite: lb, laenge: ob))
            }
        }
        let dt = tagTitel(t)
        let day: [String: Any] = ["dn": t.nummer, "dt": dt, "trip": r.name, "km": Int(meter.rounded()), "st": st]
        return (["day": day], "Tag \(t.nummer) · \(dt)")
    }

    /// „Mittwoch, 16. Dezember“ wie `title` in `days()` der Web-App (Kalendertag in UTC)
    static func tagTitel(_ t: Tag) -> String {
        guard let d = t.datum else { return t.schluessel }
        let wt = ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"]
        let mo = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]
        let c = Tag.utc.dateComponents([.weekday, .day, .month], from: d)
        return "\(wt[((c.weekday ?? 1) - 1) % 7]), \(c.day ?? 0). \(mo[((c.month ?? 1) - 1) % 12])"
    }
}
