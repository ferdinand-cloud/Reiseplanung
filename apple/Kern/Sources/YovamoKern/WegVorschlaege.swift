import Foundation

/// Vorschläge entlang eines Wegs (Web sugBtn/sugItems/sugLoadPub, Stern an Fußwegen):
/// gemerkte Orte der Reise bis 400 m vom Weg, öffentliche Orte (OpenStreetMap über Overpass) bis 250 m.
public enum WegVorschlaege {
    /// Radius öffentlicher Orte in Metern (Web SUGR); gemerkte Orte: das 1,6-Fache
    public static let radius: Double = 250

    public struct Eintrag: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        public let kategorie: String
        public let lage: Lage
        /// Abstand zum Weg in Metern
        public let abstand: Double
        public let unterzeile: String
        /// gemerkter Ort der Reise (dann einplanen), sonst öffentlicher Ort (anlegen)
        public let ortId: String?
        public let adresse: String
        /// schon in der Reise (Web sugInTrip)
        public let inReise: Bool
    }

    /// Wegverlauf ohne geladene Linie: Start, Wegpunkte, Ziel (Web sugPath-Rückfall)
    public static func pfad(_ w: KartenWeg) -> [Lage] {
        let a = w.von.breite.flatMap { la in w.von.laenge.map { Lage(breite: la, laenge: $0) } }
        let b = w.nach.breite.flatMap { la in w.nach.laenge.map { Lage(breite: la, laenge: $0) } }
        return [a].compactMap { $0 } + w.wegpunkte + [b].compactMap { $0 }
    }

    /// Kürzester Abstand eines Punkts zur Linie in Metern (Web sugDist, flach genähert)
    public static func abstand(_ q: Lage, _ pfad: [Lage]) -> Double {
        let k = 111_320.0, cs = cos(q.breite * .pi / 180)
        guard pfad.count > 1 else { return pfad.first.map { q.entfernung($0) } ?? .infinity }
        var beste = Double.infinity
        for i in 0..<(pfad.count - 1) {
            let ax = (pfad[i].laenge - q.laenge) * k * cs, ay = (pfad[i].breite - q.breite) * k
            let bx = (pfad[i + 1].laenge - q.laenge) * k * cs, by = (pfad[i + 1].breite - q.breite) * k
            let dx = bx - ax, dy = by - ay, l = dx * dx + dy * dy
            let t = l > 0 ? max(0, min(1, -(ax * dx + ay * dy) / l)) : 0
            let x = ax + t * dx, y = ay + t * dy
            beste = min(beste, (x * x + y * y).squareRoot())
        }
        return beste
    }

    /// Gemerkte Orte der Reise nah am Weg (Web sugItems „wish“: ohne Unterkünfte, bis 400 m)
    public static func gemerkt(_ r: Reise, weg w: KartenWeg, pfad p: [Lage]? = nil) -> [Eintrag] {
        let pf = p ?? pfad(w)
        guard pf.count > 1 else { return [] }
        return r.gemerkt.compactMap { o in
            guard let la = o.breite, let lo = o.laenge, o.kategorie != "hotel" else { return nil }
            let q = Lage(breite: la, laenge: lo), d = abstand(q, pf)
            guard d <= radius * 1.6 else { return nil }
            return Eintrag(id: o.id, name: o.name, kategorie: o.kategorie, lage: q, abstand: d,
                           unterzeile: o.roh["addr"]?.text ?? "", ortId: o.id, adresse: o.roh["addr"]?.text ?? "", inReise: false)
        }.sorted { $0.abstand < $1.abstand }
    }

    /// In Zielen gemerkte Orte nah am Weg (Web sugItems „zl“: bis 400 m, Unterzeile „gemerkt in „Ziel““);
    /// werden beim Einplanen neu angelegt, „in der Reise“ = gleicher Ort schon da (unter 80 m, gleicher Namenskern)
    public static func inZielen(_ ziele: [Reise], reise r: Reise, pfad pf: [Lage]) -> [Eintrag] {
        guard pf.count > 1 else { return [] }
        let orte = r.orte.values.compactMap { o -> (String, Lage)? in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return (String(Gemerkt.norm(o.name).prefix(6)), Lage(breite: la, laenge: lo))
        }
        var aus: [Eintrag] = []
        for z in ziele {
            for o in z.orte.values where o.unterortVon == nil && !o.istPlatzhalter {
                guard let la = o.breite, let lo = o.laenge else { continue }
                let q = Lage(breite: la, laenge: lo), d = abstand(q, pf)
                guard d <= radius * 1.6 else { continue }
                let n6 = String(Gemerkt.norm(o.name).prefix(6))
                let drin = orte.contains { $0.0 == n6 && $0.1.entfernung(q) < 80 }
                let adr = o.roh["addr"]?.text ?? ""
                aus.append(Eintrag(id: "zl|\(z.id)/\(o.id)", name: o.name, kategorie: o.kategorie.isEmpty ? "sight" : o.kategorie,
                                   lage: q, abstand: d, unterzeile: "gemerkt in „\(z.name)“", ortId: nil, adresse: adr, inReise: drin))
            }
        }
        return aus.sorted { $0.abstand < $1.abstand }
    }

    /// Empfehlungen von Freunden nah am Weg (Web sugItems „fr“: bis 400 m, Unterzeile „@name · Bewertung · ★ Highlight“)
    public static func vonFreunden(_ l: [Beitrag], name: (String) -> String, reise r: Reise, pfad pf: [Lage]) -> [Eintrag] {
        guard pf.count > 1 else { return [] }
        let orte = r.orte.values.compactMap { o -> (String, Lage)? in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return (String(Gemerkt.norm(o.name).prefix(6)), Lage(breite: la, laenge: lo))
        }
        var aus: [Eintrag] = []
        for b in l {
            guard let la = b.breite, let lo = b.laenge, !b.name.isEmpty else { continue }
            let q = Lage(breite: la, laenge: lo), d = abstand(q, pf)
            guard d <= radius * 1.6 else { continue }
            let n6 = String(Gemerkt.norm(b.name).prefix(6))
            let drin = orte.contains { $0.0 == n6 && $0.1.entfernung(q) < 80 }
            let n = name(b.von)
            let unter = [n.isEmpty ? "Freund" : "@\(n)", Bewertung.name(b.bewertung), b.highlight ? "★ Highlight" : nil]
                .compactMap { $0 }.joined(separator: " · ")
            aus.append(Eintrag(id: "fr|\(b.id)", name: b.name, kategorie: b.kategorie.isEmpty ? "sight" : b.kategorie,
                               lage: q, abstand: d, unterzeile: unter, ortId: nil, adresse: b.adresse ?? "", inReise: drin))
        }
        return aus.sorted { $0.abstand < $1.abstand }
    }

    /// Overpass-Abfrage entlang des Wegs: höchstens 40 Stützpunkte (Web sugLoadPub)
    public static func overpassAbfrage(_ pfad: [Lage]) -> String {
        let schritt = max(1, Int((Double(pfad.count) / 40).rounded(.up)))
        var pts = stride(from: 0, to: pfad.count, by: schritt).map { pfad[$0] }
        if let l = pfad.last { pts.append(l) }
        let ll = pts.map { String(format: "%.5f,%.5f", $0.breite, $0.laenge) }.joined(separator: ",")
        let a = "(around:\(Int(radius)),\(ll))"
        return "[out:json][timeout:20];("
            + "nwr\(a)[amenity~\"^(restaurant|fast_food|cafe|ice_cream|bar|pub|biergarten|theatre|arts_centre|place_of_worship|spa)$\"][name];"
            + "nwr\(a)[tourism~\"^(museum|gallery|attraction|viewpoint|artwork|zoo|theme_park)$\"][name];"
            + "nwr\(a)[shop~\"^(bakery|confectionery|chocolate|pastry|deli|books|clothes|department_store|gift|boutique|jewelry|shoes)$\"][name];"
            + "nwr\(a)[leisure~\"^(park|garden)$\"][name];"
            + "nwr\(a)[historic~\"^(monument|memorial|building|castle)$\"][name];"
            + ");out center 200;"
    }

    /// Kategorie eines OSM-Orts (Web sugOsmCat)
    public static func kategorie(_ tg: [String: String]) -> String {
        let a = tg["amenity"] ?? "", t = tg["tourism"] ?? "", s = tg["shop"] ?? "", l = tg["leisure"] ?? ""
        if ["restaurant", "fast_food", "food_court"].contains(a) { return "essen" }
        if ["cafe", "ice_cream"].contains(a) || ["bakery", "confectionery", "chocolate", "pastry"].contains(s) { return "cafe" }
        if ["bar", "pub", "biergarten", "nightclub"].contains(a) { return "bar" }
        if ["museum", "gallery"].contains(t) || ["theatre", "arts_centre", "cinema"].contains(a) { return "kultur" }
        if t == "viewpoint" { return "aussicht" }
        if ["park", "garden"].contains(l) || t == "zoo" { return "park" }
        if ["attraction", "artwork"].contains(t) || tg["historic"] != nil || a == "place_of_worship" { return "sight" }
        if !s.isEmpty { return "shop" }
        if a == "spa" || ["sports_centre", "fitness_centre", "water_park", "bowling_alley"].contains(l) || t == "theme_park" { return "erlebnis" }
        return "sight"
    }

    /// Overpass-Antwort lesen: doppelte Namen raus, nur bis 250 m vom Weg, „in der Reise“ markiert (Web sugInTrip)
    public static func oeffentlich(_ j: JSONWert, pfad: [Lage], reise r: Reise) -> [Eintrag] {
        var gesehen = Set<String>(), aus: [Eintrag] = []
        let orte = r.orte.values.compactMap { o -> (String, Lage)? in
            guard let la = o.breite, let lo = o.laenge else { return nil }
            return (String(Gemerkt.norm(o.name).prefix(6)), Lage(breite: la, laenge: lo))
        }
        for e in j["elements"]?.liste ?? [] {
            let tg = (e["tags"]?.objekt ?? [:]).compactMapValues(\.text)
            guard let name = tg["name"], !name.isEmpty,
                  let la = e["lat"]?.zahl ?? e["center"]?["lat"]?.zahl,
                  let lo = e["lon"]?.zahl ?? e["center"]?["lon"]?.zahl else { continue }
            let k = String(Gemerkt.norm(name).prefix(14))
            guard !gesehen.contains(k) else { continue }
            gesehen.insert(k)
            let q = Lage(breite: (la * 1e6).rounded() / 1e6, laenge: (lo * 1e6).rounded() / 1e6)
            let d = abstand(q, pfad)
            guard d <= radius else { continue }
            let adr = [tg["addr:street"].map { s in [s, tg["addr:housenumber"]].compactMap { $0 }.joined(separator: " ") }]
                .compactMap { $0 }.joined()
            let art = (tg["cuisine"]?.split(separator: ";").first.map(String.init)
                       ?? tg["amenity"] ?? tg["tourism"] ?? tg["shop"] ?? tg["leisure"] ?? tg["historic"] ?? "")
                .replacingOccurrences(of: "_", with: " ")
            let n6 = String(Gemerkt.norm(name).prefix(6))
            let drin = orte.contains { $0.0 == n6 && $0.1.entfernung(q) < 80 }
            aus.append(Eintrag(id: "osm|\(e["type"]?.text ?? "")|\(e["id"]?.zahl.map { String(Int64(sicher: $0)) } ?? k)",
                               name: name, kategorie: kategorie(tg), lage: q, abstand: d,
                               unterzeile: [art, adr].filter { !$0.isEmpty }.joined(separator: " · "),
                               ortId: nil, adresse: adr, inReise: drin))
        }
        return aus.sorted { $0.abstand < $1.abstand }
    }
}
