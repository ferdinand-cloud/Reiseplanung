import Foundation

/// Fotos einer nachgetragenen Reise zuordnen wie die Web-App (src/teile/09l-fotos-zuordnen.js, Paket B4a):
/// Aufnahmezeit/-ort lesen → je Stadt der Reise (`orte`) vorsortieren → Prüfansicht mit Haken je Foto →
/// Übernehmen legt an: mit Aufnahmeort einen Fotospot am Aufnahmeort (gleicher Tag, < 75 m = ein Spot),
/// ohne Aufnahmeort einen Fotospot je Stadt (Stadtmitte, `rnc` = Stadt-Id) bzw. für die ganze Reise (`rnc` = "*").
/// „Passt nicht zur Reise“ (Aufnahmezeit außerhalb der ungefähren Zeit `pz`) ist abgewählt.
public enum FotoZuordnen {
    public static let hoechstens = 200

    /// Zeitfenster (`rnPhWin`): genauer Zeitraum ± 2 Tage, sonst Jahre (+ Monate)
    public enum Fenster: Equatable, Sendable {
        case zeitraum(von: Date, bis: Date)
        case jahre([Int], monate: [Int]?, winter: Bool)
    }

    /// Gruppe eines Fotos: Stadt-Id, `alle` (Reise ohne Stadt) oder `passtNicht`
    public static let alle = "*"
    public static let passtNicht = "x"

    public struct Foto: Equatable, Sendable {
        public let index: Int
        public let wann: Date?
        public let breite: Double?
        public let laenge: Double?
        public var gruppe: String = FotoZuordnen.alle
        public var an = true
        public init(index: Int, wann: Date?, breite: Double?, laenge: Double?) {
            self.index = index; self.wann = wann; self.breite = breite; self.laenge = laenge
        }
        var ort: (Double, Double)? { if let breite, let laenge { return (breite, laenge) }; return nil }
    }

    /// Anzeige-Gruppe der Prüfansicht (`rnPhGroups`)
    public struct Abschnitt: Equatable, Sendable {
        public let schluessel: String
        public let titel: String
        public let unter: String
        public let fotos: [Int]   // Positionen in der sortierten Liste
    }

    /// Ziel beim Übernehmen: Fotospot am Aufnahmeort oder je Stadt
    public struct Ziel: Equatable, Sendable {
        public var fotos: [Int]   // Positionen in der Liste
        public let breite: Double?
        public let laenge: Double?
        public let tag: String
        public let stadt: String?   // nil = Fotospot am Aufnahmeort
        public let wann: Date?
    }

    static func kalender(_ zone: TimeZone) -> Calendar {
        var k = Calendar(identifier: .gregorian)
        k.timeZone = zone
        return k
    }

    static func datum(_ s: String?, _ zone: TimeZone) -> Date? {
        guard let t = Nachtragen.teile(s) else { return nil }
        return kalender(zone).date(from: DateComponents(year: t.j, month: t.m, day: t.t))
    }

    public static func fenster(_ z: Nachtragen.Zeit?, basisJahr: Int?, zone: TimeZone = .current) -> Fenster? {
        guard let z, z.gesetzt else { return basisJahr.map { .jahre([$0], monate: nil, winter: false) } }
        if let a = datum(z.von, zone), let b = datum(z.bis, zone) {
            return .zeitraum(von: a.addingTimeInterval(-2 * 86_400), bis: b.addingTimeInterval(3 * 86_400))
        }
        guard let y = z.jahr ?? basisJahr else { return nil }
        let bis = max(y, z.jahrBis ?? y)
        return .jahre(Array(y...bis), monate: z.monatsListe, winter: z.jahreszeit == "wi")
    }

    /// `rnPhFits`: true/false, nil = Aufnahmezeit unbekannt
    public static func passt(_ f: Fenster?, _ d: Date?, zone: TimeZone = .current) -> Bool? {
        guard let f else { return true }
        guard let d else { return nil }
        switch f {
        case let .zeitraum(a, b): return d >= a && d < b
        case let .jahre(ys, ms, winter):
            let c = kalender(zone).dateComponents([.year, .month], from: d)
            var y = c.year ?? 0
            let m = c.month ?? 0
            if winter && m <= 2 { y -= 1 }   // Winter 2015 = Dez. 2015 bis Feb. 2016
            guard ys.contains(y) else { return false }
            return ms.map { $0.contains(m) } ?? true
        }
    }

    struct Stadt {
        let id: String
        let name: String
        let lage: (Double, Double)?
        let typ: String
        let zeit: Nachtragen.Zeit?
        var radius: Double { typ == "Land" ? 900_000 : typ.range(of: "Region|Inseln|Insel", options: .regularExpression) != nil ? 250_000 : 60_000 }
    }

    static func staedte(_ roh: JSONWert) -> [Stadt] {
        (roh["orte"]?.liste ?? []).compactMap { o -> Stadt? in
            guard let id = o["id"]?.text else { return nil }
            let la = o["la"]?.zahl, lo = o["lo"]?.zahl
            return Stadt(id: id, name: o["n"]?.text ?? "", lage: la.flatMap { a in lo.map { (a, $0) } },
                         typ: o["ty"]?.text ?? "", zeit: Nachtragen.Zeit(o["pz"]))
        }
    }

    /// Vorsortieren (`rnPhSort`): Stadt über den Aufnahmeort (nächste im Umkreis), sonst über die Zeit der Stadt;
    /// danach nach Aufnahmezeit sortiert (ohne Zeit zuletzt).
    public static func sortieren(_ roh: JSONWert, _ fotos: [Foto], zone: TimeZone = .current) -> [Foto] {
        let orte = staedte(roh)
        let reiseZeit = Nachtragen.Zeit(roh["pz"])
        let basisJahr = reiseZeit?.jahr
        let tw = fenster(reiseZeit, basisJahr: nil, zone: zone)
        let ow = orte.map { fenster($0.zeit, basisJahr: basisJahr, zone: zone) }
        var aus = fotos.map { f -> Foto in
            var it = f
            var inT = passt(tw, f.wann, zone: zone)
            var best = -1, bd = Double.infinity
            if let g = f.ort {
                for (k, o) in orte.enumerated() {
                    guard let l = o.lage else { continue }
                    let x = Geo.entfernung(l, g)
                    if x < o.radius && x < bd { bd = x; best = k }
                }
            }
            if best < 0, f.wann != nil {
                let treffer = orte.indices.filter { orte[$0].zeit?.gesetzt == true && passt(ow[$0], f.wann, zone: zone) == true }
                if treffer.count == 1 { best = treffer[0] }
            }
            if best < 0 && f.ort == nil && orte.count == 1 && inT != false { best = 0 }
            if best > -1 && inT == false && f.ort == nil { inT = passt(ow[best], f.wann, zone: zone) }
            it.gruppe = inT == false && best < 0 ? passtNicht : best > -1 ? orte[best].id : alle
            if best > -1 && f.ort != nil && inT == false { it.gruppe = orte[best].id }   // am Ort, nur die Zeit weicht ab
            it.an = it.gruppe != passtNicht
            return it
        }
        aus.sort { a, b in
            let x = a.wann?.timeIntervalSince1970 ?? 9e15, y = b.wann?.timeIntervalSince1970 ?? 9e15
            return x != y ? x < y : a.index < b.index
        }
        return aus
    }

    /// Abschnitte der Prüfansicht: je Stadt (Reihenfolge der Reise), dann „Weitere Fotos der Reise“, dann „Passt nicht“
    public static func abschnitte(_ roh: JSONWert, _ fotos: [Foto]) -> [Abschnitt] {
        let orte = staedte(roh)
        let basis = Nachtragen.Zeit(roh["pz"])?.jahr
        var out: [Abschnitt] = []
        for o in orte {
            let l = fotos.indices.filter { fotos[$0].gruppe == o.id }
            guard !l.isEmpty else { continue }
            var z = o.zeit
            if z?.jahr == nil && z?.von == nil { z?.jahr = basis }
            out.append(Abschnitt(schluessel: o.id, titel: o.name, unter: z?.gesetzt == true ? z!.text : "", fotos: l))
        }
        let a = fotos.indices.filter { fotos[$0].gruppe == alle }
        if !a.isEmpty {
            out.append(Abschnitt(schluessel: alle, titel: orte.isEmpty ? "Fotos der Reise" : "Weitere Fotos der Reise",
                                 unter: orte.isEmpty ? (Nachtragen.Zeit(roh["pz"])?.text ?? "") : "keiner Stadt zugeordnet", fotos: a))
        }
        let x = fotos.indices.filter { fotos[$0].gruppe == passtNicht }
        if !x.isEmpty {
            out.append(Abschnitt(schluessel: passtNicht, titel: "Passt nicht zur Reise",
                                 unter: "Aufnahmezeit außerhalb der Reise – antippen übernimmt sie trotzdem", fotos: x))
        }
        return out
    }

    /// Ziele der gewählten Fotos (`rnPhApply`): mit Aufnahmeort nach Tag + < 75 m gebündelt, sonst Fotospot der Stadt
    public static func ziele(_ fotos: [Foto], zone: TimeZone = .current) -> [Ziel] {
        let tagF = DateFormatter()
        tagF.locale = Locale(identifier: "en_US_POSIX"); tagF.dateFormat = "yyyy-MM-dd"; tagF.timeZone = zone
        var g: [Ziel] = []
        for (i, f) in fotos.enumerated() where f.an {
            if let o = f.ort {
                let tag = f.wann.map(tagF.string) ?? ""
                if let j = g.firstIndex(where: { $0.stadt == nil && $0.tag == tag && Geo.entfernung(($0.breite!, $0.laenge!), o) < 75 }) {
                    g[j].fotos.append(i)
                } else {
                    g.append(Ziel(fotos: [i], breite: o.0, laenge: o.1, tag: tag, stadt: nil, wann: f.wann))
                }
            } else {
                let k = f.gruppe == passtNicht ? alle : f.gruppe
                if let j = g.firstIndex(where: { $0.stadt == k }) { g[j].fotos.append(i) }
                else { g.append(Ziel(fotos: [i], breite: nil, laenge: nil, tag: "", stadt: k, wann: nil)) }
            }
        }
        return g
    }

    /// Vorhandener Fotospot einer Stadt (`rnPhSpot` verwendet ihn wieder)
    public static func stadtSpot(_ roh: JSONWert, stadt: String) -> String? {
        (roh["places"]?.objekt ?? [:]).first { _, p in p["k"]?.text == "photo" && p["rnc"]?.text == stadt }?.key
    }

    /// Fotospot je Stadt anlegen, falls es ihn noch nicht gibt (`rnPhSpot`), als besucht (`done`)
    public static func stadtSpotAnlegen(_ roh: JSONWert, id: String, stadt: String) -> JSONWert {
        guard case .objekt(var o) = roh, (o["places"]?[id]) == nil else { return roh }
        let s = staedte(roh).first { $0.id == stadt }
        var p: [String: JSONWert] = ["id": .text(id), "k": .text("photo"), "rnc": .text(stadt),
                                     "n": .text(s.map { "Fotos aus \($0.name)" } ?? "Fotos der Reise"),
                                     "c": .text("sight"), "note": .text(""), "addr": .text("")]
        p["list"] = (o["lists"]?.liste?.first?["id"]).flatMap { $0.text.map(JSONWert.text) } ?? .null
        if let l = s?.lage {
            p["la"] = .zahl((l.0 * 1e6).rounded() / 1e6)
            p["lo"] = .zahl((l.1 * 1e6).rounded() / 1e6)
        }
        var places = o["places"]?.objekt ?? [:]
        places[id] = .objekt(p)
        o["places"] = .objekt(places)
        return erledigt(.objekt(o), id)
    }

    /// Fotospot am Aufnahmeort (`rnPhGpsSpot`), als besucht (`done`)
    public static func ortSpotAnlegen(_ roh: JSONWert, id: String, breite: Double, laenge: Double, name: String, notiz: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        var p: [String: JSONWert] = ["id": .text(id), "k": .text("photo"), "n": .text(name), "c": .text("sight"),
                                     "note": .text(notiz), "addr": .text(""),
                                     "la": .zahl((breite * 1e6).rounded() / 1e6), "lo": .zahl((laenge * 1e6).rounded() / 1e6)]
        p["list"] = (o["lists"]?.liste?.first?["id"]).flatMap { $0.text.map(JSONWert.text) } ?? .null
        var places = o["places"]?.objekt ?? [:]
        places[id] = .objekt(p)
        o["places"] = .objekt(places)
        return erledigt(.objekt(o), id)
    }

    static func erledigt(_ roh: JSONWert, _ id: String) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        var d = o["done"]?.objekt ?? [:]
        d[id] = .wahr(true)
        o["done"] = .objekt(d)
        return .objekt(o)
    }

    /// Leeren Fotospot wieder entfernen (alle Fotos unlesbar)
    public static func spotEntfernen(_ roh: JSONWert, id: String) -> JSONWert {
        guard case .objekt(var o) = roh, (o["photos"]?[id]?.liste ?? []).isEmpty else { return roh }
        var places = o["places"]?.objekt ?? [:]
        places[id] = nil
        o["places"] = .objekt(places)
        if var d = o["done"]?.objekt { d[id] = nil; o["done"] = .objekt(d) }
        return .objekt(o)
    }
}
