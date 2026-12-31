import Foundation

/// Alte Reise nachtragen wie die Web-App (src/teile/09i-nachtragen.js, Paket B 09.12.2026):
/// Reise mit `nach:1` + `fin:true`, ohne Zeitraum (außer genauer Zeitraum ≤ 60 Tage), ungefähre Zeit `pz`
/// (Reise und je Ziel `orte[i].pz`), Freigabe `frei` ("f" Freunde, "a" alle, fehlt = privat) mit `freiS`/`pubP`/`pubA`.
/// Vertrag: docs/DATENMODELL.md › Reise (`nach`, `pz`, `frei`, `freiS`).
public enum Nachtragen {
    public static let monate = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August",
                                "September", "Oktober", "November", "Dezember"]
    public static let jahreszeiten: [(schluessel: String, name: String, monate: [Int])] = [
        ("fr", "Frühling", [3, 4, 5]), ("so", "Sommer", [6, 7, 8]), ("he", "Herbst", [9, 10, 11]), ("wi", "Winter", [12, 1, 2])
    ]

    /// Ungefähre Zeit `pz {y, y2?, s?, m?, a?, b?, auto?}`
    public struct Zeit: Equatable, Sendable {
        public var jahr: Int?
        public var jahrBis: Int?
        public var jahreszeit: String?
        public var monate: [Int] = []
        public var von: String?
        public var bis: String?
        public var auto = false

        public init(jahr: Int? = nil, jahrBis: Int? = nil, jahreszeit: String? = nil, monate: [Int] = [],
                    von: String? = nil, bis: String? = nil) {
            self.jahr = jahr; self.jahrBis = jahrBis; self.jahreszeit = jahreszeit; self.monate = monate
            self.von = von; self.bis = bis
        }

        public init?(_ w: JSONWert?) {
            guard let o = w?.objekt else { return nil }
            jahr = o["y"]?.zahl.map { Int(sicher: $0) }
            jahrBis = o["y2"]?.zahl.map { Int(sicher: $0) }
            jahreszeit = o["s"]?.text
            monate = o["m"]?.liste?.compactMap { $0.zahl.map { Int(sicher: $0) } } ?? []
            von = o["a"]?.text.flatMap { $0.isEmpty ? nil : $0 }
            bis = o["b"]?.text.flatMap { $0.isEmpty ? nil : $0 }
            auto = o["auto"]?.istWahr ?? false
        }

        /// `rnHas`
        public var gesetzt: Bool { jahr != nil || jahreszeit != nil || !monate.isEmpty || (von != nil && bis != nil) }
        /// Genauer als nur das Jahr
        public var genau: Bool { jahreszeit != nil || !monate.isEmpty || von != nil }

        public var json: JSONWert {
            var o: [String: JSONWert] = [:]
            if let jahr { o["y"] = .zahl(Double(jahr)) }
            if let jahrBis, jahrBis != jahr { o["y2"] = .zahl(Double(jahrBis)) }
            if let jahreszeit { o["s"] = .text(jahreszeit) }
            if !monate.isEmpty { o["m"] = .liste(monate.map { .zahl(Double($0)) }) }
            if let von, let bis { o["a"] = .text(von); o["b"] = .text(bis) }
            return .objekt(o)
        }

        /// Anzeige wie `rnLbl`: „2015“, „Sommer 2015“, „Juli 2015“, „Juli – Aug. 2015“, „12.–19. Juli 2015“
        public var text: String {
            if let A = Nachtragen.teile(von), let B = Nachtragen.teile(bis) {
                if A.j != B.j { return "\(A.t).\(A.m).\(A.j) – \(B.t).\(B.m).\(B.j)" }
                if A.m == B.m { return (A.t == B.t ? "" : "\(A.t).–") + "\(B.t). \(monate_(B.m)) \(B.j)" }
                return "\(A.t). \(Nachtragen.kurz(A.m)) – \(B.t). \(Nachtragen.kurz(B.m)) \(B.j)"
            }
            var y = jahr.map(String.init) ?? ""
            if let jahr, let jahrBis, jahrBis != jahr { y += "–\(jahrBis)" }
            let mit: (String) -> String = { y.isEmpty ? $0 : "\($0) \(y)" }
            if let s = jahreszeit, let n = Nachtragen.jahreszeiten.first(where: { $0.schluessel == s }) { return mit(n.name) }
            let m = monate.filter { (1...12).contains($0) }.sorted()
            if m.count == 1 { return mit(monate_(m[0])) }
            if !m.isEmpty {
                let lauf = m.enumerated().allSatisfy { $0.offset == 0 || $0.element == m[$0.offset - 1] + 1 }
                return mit(lauf ? "\(Nachtragen.kurz(m[0])) – \(Nachtragen.kurz(m[m.count - 1]))"
                                : m.map(Nachtragen.kurz).joined(separator: ", "))
            }
            return y
        }

        private func monate_(_ m: Int) -> String { Nachtragen.monate[m - 1] }

        /// Monate dieser Zeit (`rnMonths`), nil = unbekannt
        var monatsListe: [Int]? {
            if let A = Nachtragen.teile(von), let B = Nachtragen.teile(bis) {
                var out: [Int] = [], y = A.j, m = A.m
                for _ in 0..<14 {
                    out.append(m)
                    if y == B.j && m == B.m { break }
                    m += 1; if m > 12 { m = 1; y += 1 }
                }
                return out
            }
            if !monate.isEmpty { return monate }
            if let s = jahreszeit { return Nachtragen.jahreszeiten.first { $0.schluessel == s }?.monate }
            return nil
        }
    }

    /// Ein besuchtes Ziel (Stadt, Region oder Land)
    public struct Ziel: Equatable, Sendable {
        public var name: String
        public var breite: Double?
        public var laenge: Double?
        public var zeit: Zeit?
        public init(name: String, breite: Double? = nil, laenge: Double? = nil, zeit: Zeit? = nil) {
            self.name = name; self.breite = breite; self.laenge = laenge; self.zeit = zeit
        }
    }

    static func teile(_ s: String?) -> (j: Int, m: Int, t: Int)? {
        guard let s, ReiseBearbeiten.gueltig(s) else { return nil }
        let p = s.split(separator: "-").compactMap { Int($0) }
        return p.count == 3 ? (p[0], p[1], p[2]) : nil
    }

    static func kurz(_ m: Int) -> String {
        let n = monate[m - 1]
        return n.count > 4 ? String(n.prefix(3)) + "." : n
    }

    /// Ganze Reise aus den Zielen (`rnDerive`): Jahre von–bis, Monate vereint, gleiche Jahreszeit bleibt, alle genau → Zeitraum
    public static func ableiten(_ ziele: [Ziel], basisJahr: Int?) -> Zeit? {
        let zs: [Zeit?] = ziele.map { z in
            guard var t = z.zeit, t.gesetzt else { return nil }
            if t.jahr == nil { t.jahr = t.von.flatMap { teile($0)?.j } ?? basisJahr }
            return t
        }
        guard zs.contains(where: { $0 != nil }) else { return nil }
        var ys = zs.compactMap { $0?.jahr }
        if let basisJahr, zs.contains(where: { $0 == nil }) { ys.append(basisJahr) }
        var r = Zeit(); r.auto = true
        if let lo = ys.min(), let hi = ys.max() { r.jahr = lo; if hi != lo { r.jahrBis = hi } }
        let alle = zs.compactMap { $0 }
        if alle.count == zs.count && alle.allSatisfy({ $0.von != nil && $0.bis != nil }) {
            r.von = alle.compactMap(\.von).min(); r.bis = alle.compactMap(\.bis).max()
            r.jahr = teile(r.von)?.j; r.jahrBis = nil
            return r
        }
        if r.jahrBis != nil { return r }
        if alle.count == zs.count, let s = alle.first?.jahreszeit, alle.allSatisfy({ $0.jahreszeit == s }) {
            r.jahreszeit = s; return r
        }
        if alle.count == zs.count, alle.allSatisfy({ $0.monatsListe != nil }) {
            r.monate = Array(Set(alle.flatMap { $0.monatsListe ?? [] })).sorted()
        }
        return r
    }

    /// Zeit der ganzen Reise (`rnTripPz`): von Hand genauer gewählt, sonst aus den Zielen, sonst nur das Jahr
    public static func reiseZeit(handZeit: Zeit?, ziele: [Ziel]) -> Zeit? {
        if let h = handZeit, h.genau { return h }
        if let d = ableiten(ziele, basisJahr: handZeit?.jahr) { return d }
        return handZeit?.jahr.map { Zeit(jahr: $0) }
    }

    /// Fehlertext wie `rnSave`/`rnTimeOk`; nil = in Ordnung
    public static func fehler(name: String) -> String? {
        name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Bitte gib der Reise einen Namen." : nil
    }

    /// Jahreszeit oder Monate ohne Jahr lassen sich nicht übernehmen (`rnTimeOk`)
    public static func zeitFehler(_ z: Zeit, reiseJahr: Int?) -> String? {
        guard (z.jahreszeit != nil || !z.monate.isEmpty) && z.von == nil && z.jahr == nil && reiseJahr == nil else { return nil }
        let was = z.jahreszeit != nil ? "die Jahreszeit" : (z.monate.count > 1 ? "die Monate" : "der Monat")
        return "Bitte wähle noch ein Jahr – ohne Jahr lässt sich \(was) nicht übernehmen."
    }

    /// Nachgetragene Reise (`rnMake` + `rnMkOrte`) als vollständiges JSON
    public static func reise(id: String, name: String, ziele: [Ziel], handZeit: Zeit?, zielIds: [String]? = nil) -> JSONWert {
        let basis = handZeit?.jahr
        var orte: [JSONWert] = []
        for (i, z) in ziele.enumerated() where !z.name.trimmingCharacters(in: .whitespaces).isEmpty {
            var x: [String: JSONWert] = [
                "id": .text(zielIds?[safe: i] ?? ReiseBearbeiten.neueId("o")),
                "n": .text(String(z.name.trimmingCharacters(in: .whitespaces).prefix(60))),
                "from": .text(""), "to": .text("")
            ]
            if let la = z.breite, let lo = z.laenge { x["la"] = .zahl(la); x["lo"] = .zahl(lo) }
            if var t = z.zeit, t.gesetzt {
                if t.jahr == nil && t.von == nil { t.jahr = basis }
                x["pz"] = t.json
                if let a = t.von, let b = t.bis { x["from"] = .text(a); x["to"] = .text(b) }
            }
            orte.append(.objekt(x))
        }
        var o: [String: JSONWert] = [
            "id": .text(id), "name": .text(String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))),
            "start": .text(""), "end": .text(""), "arr": .text(""), "dep": .text(""),
            "hotels": .liste([]), "orte": .liste(orte), "journal": .objekt([:]), "places": .objekt([:]),
            "lists": .liste([.objekt(["id": .text("l_main"), "name": .text("Wunschliste")])]),
            "order": .objekt([:]), "done": .objekt([:]), "times": .objekt([:]),
            "fin": .wahr(true), "nach": .zahl(1)
        ]
        if let pz = reiseZeit(handZeit: handZeit, ziele: ziele), pz.gesetzt {
            o["pz"] = pz.json
            if let a = pz.von, let b = pz.bis, ReiseBearbeiten.gueltig(a), ReiseBearbeiten.gueltig(b),
               Datum.naechte(a, b) <= 59 {
                o["start"] = .text(a); o["end"] = .text(b)
            }
        }
        return .objekt(o)
    }

    /// Text für Listen (`rnTripLbl`): „ca. Juli 2015“ oder „Nachgetragen“; nil = keine nachgetragene Reise
    public static func listenText(_ reise: JSONWert) -> String? {
        guard reise["nach"]?.istWahr == true else { return nil }
        let t = Zeit(reise["pz"])?.text ?? ""
        return t.isEmpty ? "Nachgetragen" : "ca. " + t
    }

    // MARK: Freigabe (B6)

    /// Freigabe setzen (`rnFreiApply`): "p" privat, "f" Freunde, "a" alle. Einzeln private Orte (`privP`) bleiben privat;
    /// geplante Reisen veröffentlichen nur Besuchtes.
    static func freigeben(_ o: inout [String: JSONWert], wert v: String, uid: String) {
        guard ["p", "f", "a"].contains(v) else { return }
        let pr = o["privP"]?.objekt ?? [:], nach = o["nach"]?.istWahr == true, done = o["done"]?.objekt ?? [:]
        var pubP = o["pubP"]?.objekt ?? [:], pubA = o["pubA"]?.objekt ?? [:], freiS = o["freiS"]?.objekt ?? [:]
        for (k, p) in o["places"]?.objekt ?? [:] {
            guard let p = p.objekt, p["of"] == nil || p["of"] == .null, p["k"]?.text != "hotel" else { continue }
            freiS[k] = .zahl(1)
            if v == "p" { pubP[k] = nil; pubA[k] = nil; continue }
            if pr[k]?.istWahr == true || (!nach && done[k]?.istWahr != true) { continue }
            if pubP[k] == nil { pubP[k] = .text(uid) }
            if v == "a" { pubA[k] = .zahl(1) } else { pubA[k] = nil }
        }
        o["pubP"] = .objekt(pubP); o["pubA"] = .objekt(pubA); o["freiS"] = .objekt(freiS)
        o["frei"] = v == "p" ? nil : .text(v)
    }

    /// Vor jedem Speichern (`rnFreiKeep`): bei nachgetragenen Reisen gelten neue Orte als besucht; neue Orte einer
    /// freigegebenen Reise folgen der Freigabe. Beobachter rufen das nicht auf.
    public static func freigabeBehalten(_ roh: JSONWert, uid: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        let places = o["places"]?.objekt ?? [:]
        let nach = o["nach"]?.istWahr == true
        var freiS = o["freiS"]?.objekt ?? [:]
        if nach {
            var done = o["done"]?.objekt ?? [:]
            var neu = false
            for (k, p) in places {
                guard let p = p.objekt, p["of"] == nil || p["of"] == .null, p["k"]?.text != "hotel",
                      freiS[k] == nil, done[k]?.istWahr != true else { continue }
                done[k] = .wahr(true); neu = true
            }
            if neu { o["done"] = .objekt(done) }
        }
        guard let frei = o["frei"]?.text, !frei.isEmpty else {
            if nach {
                let fehlt = places.keys.filter { freiS[$0] == nil }
                if !fehlt.isEmpty { for k in fehlt { freiS[k] = .zahl(1) }; o["freiS"] = .objekt(freiS) }
            }
            return .objekt(o)
        }
        let pr = o["privP"]?.objekt ?? [:]
        var pubP = o["pubP"]?.objekt ?? [:], pubA = o["pubA"]?.objekt ?? [:]
        var geaendert = false
        for (k, p) in places where freiS[k] == nil {
            freiS[k] = .zahl(1); geaendert = true
            guard let p = p.objekt, p["of"] == nil || p["of"] == .null, p["k"]?.text != "hotel", pr[k]?.istWahr != true else { continue }
            if pubP[k] == nil { pubP[k] = .text(uid) }
            if frei == "a" { pubA[k] = .zahl(1) }
        }
        if geaendert { o["freiS"] = .objekt(freiS); o["pubP"] = .objekt(pubP); o["pubA"] = .objekt(pubA) }
        return .objekt(o)
    }
}
