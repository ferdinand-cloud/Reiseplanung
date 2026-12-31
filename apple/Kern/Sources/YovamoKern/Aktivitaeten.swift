import Foundation

/// Letzte Aktivitäten auf der Reiseseite wie die Web-App (09h-aktivitaeten.js):
/// - `erfassen` = `aktScan`: eigene Änderungen (Ort/Foto hinzugefügt, abgehakt, Bewertung) beim Speichern in `akt` ablegen,
///   feste Schlüssel (pl_/ph_/vs_/rt_) → jedes Ereignis nur einmal, höchstens 60 Einträge.
/// - `liste` = `aktList`: Einträge + ältere Orte/Fotos aus der Kennung + Kommentare, neueste zuerst, Fotoserien gebündelt.
public enum Aktivitaeten {
    public static let hoechstens = 60

    public struct Kommentar: Sendable, Equatable {
        public let id: String, ort: String, text: String, von: String, zeit: Double, antwort: Bool
        public init(id: String, ort: String, text: String, von: String, zeit: Double, antwort: Bool) {
            self.id = id; self.ort = ort; self.text = text; self.von = von; self.zeit = zeit; self.antwort = antwort
        }
    }

    public struct Eintrag: Sendable, Equatable, Identifiable {
        public enum Art: String, Sendable { case ort = "pl", foto = "ph", besucht = "vs", bewertung = "rt", beitritt = "jn", kommentar = "cm" }
        public let id: String
        public let art: Art
        public let ort: String?
        public let foto: String?
        public let von: String
        public let zeit: Double
        public var stufe: Int?
        public var text: String?
        public var antwort = false
        public var anzahl = 1
    }

    public static func erfassen(basis: JSONWert, neu: JSONWert, ich: String, jetzt: Double) -> JSONWert {
        guard !ich.isEmpty, case .objekt(var t) = neu, let B = basis.objekt else { return neu }
        let P0 = t["places"]?.objekt ?? [:], PB = B["places"]?.objekt ?? [:]
        var add: [String: [String: JSONWert]] = [:]
        func put(_ k: String, _ e: [String: JSONWert]) { var e = e; e["by"] = .text(ich); e["at"] = .zahl(jetzt.rounded(.down)); add[k] = e }
        for (pid, p) in P0 where p["k"]?.text != "hotel" && PB[pid] == nil { put("pl_\(pid)", ["t": .text("pl"), "p": .text(pid)]) }
        var alteFotos = Set<String>()
        for (_, l) in B["photos"]?.objekt ?? [:] { alteFotos.formUnion(l.textListe) }
        for (pid, l) in t["photos"]?.objekt ?? [:] { for x in l.textListe where !alteFotos.contains(x) { put("ph_\(x)", ["t": .text("ph"), "p": .text(pid), "ph": .text(x)]) } }
        for (pid, d) in t["done"]?.objekt ?? [:] where d.istWahr && !(B["done"]?[pid]?.istWahr ?? false) {
            if let p = P0[pid], p["k"]?.text != "hotel" { put("vs_\(pid)", ["t": .text("vs"), "p": .text(pid)]) }
        }
        let RU = t["rateU"]?[ich]?.objekt ?? [:], RB = B["rateU"]?[ich]?.objekt ?? [:]
        for (pid, v) in RU where (v.zahl ?? 0) != 0 && v != RB[pid] && P0[pid] != nil {
            put("rt_\(ich)_\(pid)", ["t": .text("rt"), "p": .text(pid), "v": v])
        }
        var akt = t["akt"]?.objekt ?? [:]
        let neue = add.filter { k, e in
            guard let o = akt[k]?.objekt else { return true }
            return e["t"]?.text == "rt" && o["v"] != e["v"]
        }
        guard !neue.isEmpty else { return neu }
        for (k, e) in neue { akt[k] = .objekt(e) }
        if akt.count > hoechstens {
            let alt = akt.sorted { ($0.value["at"]?.zahl ?? 0) > ($1.value["at"]?.zahl ?? 0) }.dropFirst(hoechstens).map(\.key)
            for k in alt { akt[k] = nil }
        }
        t["akt"] = .objekt(akt)
        return .objekt(t)
    }

    /// Zeitpunkt aus der Kennung (Präfix + ms zur Basis 36 + 4 Zeichen), `akIdAt`
    public static func zeitAusId(_ id: String, _ pre: String, jetzt: Double) -> Double {
        guard id.hasPrefix(pre), id.count > pre.count + 4 else { return 0 }
        let mitte = id.dropFirst(pre.count).dropLast(4)
        guard let n = Int64(mitte, radix: 36) else { return 0 }
        let d = Double(n)
        return d > 1.6e12 && d < jetzt + 86_400_000 ? d : 0
    }

    public static func liste(_ reise: Reise, kommentare: [Kommentar], jetzt: Double) -> [Eintrag] {
        let r = reise.roh
        let P0 = r["places"]?.objekt ?? [:], fotos = r["photos"]?.objekt ?? [:]
        var out: [Eintrag] = [], gesehen = Set<String>()
        for (k, e) in r["akt"]?.objekt ?? [:] {
            guard let zeit = e["at"]?.zahl, zeit > 0, let a = Eintrag.Art(rawValue: e["t"]?.text ?? "") else { continue }
            let p = e["p"]?.text
            if let p, P0[p] == nil { continue }
            if a == .foto, let p, !(fotos[p]?.textListe ?? []).contains(e["ph"]?.text ?? "") { continue }
            gesehen.insert(k)
            var x = Eintrag(id: k, art: a, ort: p, foto: e["ph"]?.text, von: e["by"]?.text ?? "", zeit: zeit)
            x.stufe = e["v"]?.zahl.map { Int(sicher: $0) }
            out.append(x)
        }
        for (pid, p) in P0 where p["k"]?.text != "hotel" && !gesehen.contains("pl_\(pid)") {
            let at = p["at"]?.zahl ?? max(zeitAusId(pid, "p", jetzt: jetzt), zeitAusId(pid, "w", jetzt: jetzt))
            if at > 0 { out.append(Eintrag(id: "pl_\(pid)", art: .ort, ort: pid, foto: nil, von: p["by"]?.text ?? "", zeit: at)) }
        }
        for (pid, l) in fotos where P0[pid] != nil {
            for x in l.textListe where !gesehen.contains("ph_\(x)") {
                let at = zeitAusId(x, "ph", jetzt: jetzt)
                if at > 0 { out.append(Eintrag(id: "ph_\(x)", art: .foto, ort: pid, foto: x, von: "", zeit: at)) }
            }
        }
        for c in kommentare where !c.ort.hasPrefix("lc:") && c.zeit > 0 {
            var pid = c.ort, ph: String?
            if c.ort.hasPrefix("ph:") {
                ph = String(c.ort.dropFirst(3))
                pid = fotos.first { $0.value.textListe.contains(ph ?? "") }?.key ?? ""
            }
            guard !pid.isEmpty, P0[pid] != nil else { continue }
            var e = Eintrag(id: "cm_\(c.id)", art: .kommentar, ort: pid, foto: ph, von: c.von, zeit: c.zeit)
            e.text = c.text; e.antwort = c.antwort
            out.append(e)
        }
        out.sort { $0.zeit != $1.zeit ? $0.zeit > $1.zeit : $0.id < $1.id }
        var res: [Eintrag] = []
        for e in out {
            if var l = res.last, e.art == .foto, l.art == .foto, l.ort == e.ort, l.von == e.von, l.zeit - e.zeit < 3_600_000 {
                l.anzahl += 1; res[res.count - 1] = l; continue
            }
            res.append(e)
        }
        return res
    }
}
