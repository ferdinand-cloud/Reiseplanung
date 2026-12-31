import Foundation

/// Leihrad-Stationen mit Live-Stand (Web 15-blatt-navigation.js cbLoad/gbfsFind/gbfsDiscover/gbfsProbe/cbStat).
/// Quelle: offener GBFS-Katalog von MobilityData (systems.csv). Er nennt Land und Stadt, aber keine Lage: passende Einträge
/// werden über Stadtname/Land gefunden und geprüft (Stationen? Fahrräder? Stationen rund ums Ziel?).
/// Dazu frei abgestellte Räder (GBFS 2.x free_bike_status, 3.x vehicle_status) wie Web cbFree: je Rad ein Punkt, nur Fahrräder.
/// Kommerziell: GBFS-Erlaubnisliste vor dem Start (Lizenzprüfung 12.12.: Lime/Dott nicht gedeckt).
public enum Leihrad {
    public static let katalog = "https://raw.githubusercontent.com/MobilityData/gbfs/master/systems.csv"
    /// Carsharing und Mopeds vorab aussortieren (Web GBFS_NO)
    static let nein = "\\b(getaround|cooltra|felyx|yego|zipcar|miles|share ?now|cityscoot|gocar|communauto|cambio|stadtmobil|flinkster|free2move|zity|evo|modo|moped|car ?shar\\w*|e-?carsharing)\\b"

    public struct Eintrag: Codable, Sendable, Equatable {
        public let land: String
        public let name: String
        public let ort: String
        public let adresse: String
        public let web: String
    }

    public struct System: Codable, Sendable, Equatable {
        public let name: String
        public let anbieter: String
        public let web: String
        public let status: String
        /// Feed der frei abgestellten Räder (leer/nil = keine), Fahrzeugtypen Fahrrad bzw. davon mit Motor
        public var frei: String?
        public var radTypen: [String]?
        public var eTypen: [String]?
        public init(name: String, anbieter: String, web: String, status: String, frei: String? = nil, radTypen: [String]? = nil, eTypen: [String]? = nil) {
            self.name = name; self.anbieter = anbieter; self.web = web; self.status = status
            self.frei = frei; self.radTypen = radTypen; self.eTypen = eTypen
        }
    }

    public struct Station: Codable, Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        public let breite: Double
        public let laenge: Double
        public let plaetzeGesamt: Int
        public let system: Int
        public var raeder = 0
        public var ebikes = 0
        /// freie Rückgabeplätze, -1 = ohne Angabe
        public var plaetze = -1
        public var inBetrieb = true
        public var bekannt = false
        /// frei abgestelltes Rad (keine Station, kein Rückgabeplatz)
        public var frei: Bool?
        public var istFrei: Bool { frei == true }
        public init(id: String, name: String, breite: Double, laenge: Double, plaetzeGesamt: Int, system: Int) {
            self.id = id; self.name = name; self.breite = breite; self.laenge = laenge; self.plaetzeGesamt = plaetzeGesamt; self.system = system
        }
    }

    public struct Stand: Codable, Sendable, Equatable {
        public let zeit: Double
        public let systeme: [System]
        public let stationen: [Station]
        public init(zeit: Double, systeme: [System], stationen: [Station]) { self.zeit = zeit; self.systeme = systeme; self.stationen = stationen }
    }

    /// Ort des Ziels: Stadtnamen (verschiedene Sprachen) und Ländercode
    public struct Platz: Sendable {
        public let namen: [String]
        public let land: String
        public let landNamen: [String]
        public init(namen: [String], land: String, landNamen: [String]) {
            self.namen = Array(Set(namen.map(norm).filter { $0.count > 1 }))
            self.land = land.uppercased()
            self.landNamen = Array(Set((landNamen + [land]).map(norm)))
        }
    }

    // MARK: Katalog

    /// CSV mit Anführungszeichen (Web csvRows)
    static func csvZeilen(_ t: String) -> [[String]] {
        var zeilen: [[String]] = [], zeile: [String] = [], f = "", q = false
        var i = t.startIndex
        while i < t.endIndex {
            let c = t[i]
            let n = t.index(after: i)
            if q {
                if c == "\"" && n < t.endIndex && t[n] == "\"" { f.append("\""); i = t.index(after: n); continue }
                if c == "\"" { q = false } else { f.append(c) }
            } else if c == "\"" { q = true }
            else if c == "," { zeile.append(f); f = "" }
            else if c == "\n" || c == "\r" || c == "\r\n" {
                zeile.append(f); f = ""
                if zeile.count > 1 { zeilen.append(zeile) }
                zeile = []
            } else { f.append(c) }
            i = n
        }
        zeile.append(f)
        if zeile.count > 1 { zeilen.append(zeile) }
        return zeilen
    }

    /// systems.csv → Einträge mit https-Auto-Discovery und ohne Anmeldung
    public static func katalogLesen(_ t: String) -> [Eintrag] {
        var z = csvZeilen(t)
        guard !z.isEmpty else { return [] }
        let kopf = z.removeFirst().map { $0.trimmingCharacters(in: .whitespaces).lowercased() }
        func ix(_ n: String) -> Int? { kopf.firstIndex(of: n) }
        guard let c = ix("country code"), let l = ix("location"), let u = ix("auto-discovery url") else { return [] }
        let n = ix("name"), w = ix("url"), a = ix("authentication type")
        func feld(_ r: [String], _ i: Int?) -> String { i.flatMap { $0 < r.count ? r[$0].trimmingCharacters(in: .whitespaces) : nil } ?? "" }
        return z.compactMap { r in
            let url = feld(r, u)
            guard url.hasPrefix("https://"), feld(r, a).isEmpty else { return nil }
            let web = feld(r, w)
            return Eintrag(land: feld(r, c).uppercased(), name: String(feld(r, n).prefix(60)), ort: String(feld(r, l).prefix(60)),
                           adresse: url, web: web.hasPrefix("https://") ? web : "")
        }
    }

    static func norm(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil).lowercased()
            .replacingOccurrences(of: "[^a-z0-9]+", with: " ", options: .regularExpression).trimmingCharacters(in: .whitespaces)
    }

    /// Passende Systeme: Stadt in „location“ oder im Namen (höchstens 12), dazu landesweite Anbieter (höchstens 4)
    public static func kandidaten(_ katalog: [Eintrag], platz p: Platz) -> [Eintrag] {
        func passtNicht(_ e: Eintrag) -> Bool {
            e.name.range(of: nein, options: [.regularExpression, .caseInsensitive]) != nil
        }
        var a = katalog.filter { e in
            if !p.land.isEmpty && e.land != p.land { return false }
            if passtNicht(e) { return false }
            let ort = norm(e.ort.split(separator: ",").first.map(String.init) ?? ""), name = " \(norm(e.name)) "
            return p.namen.contains { $0 == ort || name.contains(" \($0) ") }
        }.prefix(12).map { $0 }
        let land = katalog.filter { e in
            !p.land.isEmpty && e.land == p.land && p.landNamen.contains(norm(e.ort)) && !passtNicht(e) && !a.contains(e)
        }.prefix(4)
        a.append(contentsOf: land)
        return a
    }

    // MARK: Feeds

    static func zahl(_ w: JSONWert?) -> Double? { w?.zahl ?? w?.text.flatMap(Double.init) }
    static func text(_ w: JSONWert?) -> String? {
        if let t = w?.text { return t }
        if let z = w?.zahl { return z == z.rounded() ? String(Int(sicher: z)) : String(z) }
        return nil
    }

    /// gbfs.json → Feed-Adressen (1.x/2.x je Sprache, 3.x direkt)
    public static func feeds(_ j: JSONWert) -> [String: String] {
        let d = j["data"]
        var liste = d?["feeds"]?.liste
        if liste == nil, case .objekt(let o)? = d {
            liste = (o["de"] ?? o["en"] ?? o.values.first)?["feeds"]?.liste
        }
        var u: [String: String] = [:]
        for f in liste ?? [] { if let n = f["name"]?.text, let a = f["url"]?.text { u[n] = a } }
        return u
    }

    /// Fahrzeugtypen: false, wenn es Typen gibt und keiner ein Fahrrad ist (dann z. B. nur Roller)
    public static func hatRaeder(_ typen: JSONWert?) -> Bool {
        guard let t = typen?["data"]?["vehicle_types"]?.liste, !t.isEmpty else { return true }
        return t.contains { ($0["form_factor"]?.text ?? "").contains("bicycle") }
    }

    /// Name in der passenden Sprache (GBFS 3.x: Liste mit language/text)
    static func name(_ w: JSONWert?) -> String? {
        if let l = w?.liste {
            let h = l.first { ($0["language"]?.text ?? "").lowercased().hasPrefix("de") }
                ?? l.first { ($0["language"]?.text ?? "").lowercased().hasPrefix("en") } ?? l.first
            return h?["text"]?.text
        }
        return w?.text
    }

    /// station_information → Stationen im Umkreis des Ziels
    public static func stationen(_ j: JSONWert, system: Int, la: Double, lo: Double, radius: Double) -> [Station] {
        (j["data"]?["stations"]?.liste ?? []).compactMap { x in
            guard let id = text(x["station_id"]), let b = zahl(x["lat"]), let l = zahl(x["lon"]), b != 0 || l != 0,
                  Geo.entfernung((b, l), (la, lo)) < radius + 4000 else { return nil }
            return Station(id: "\(system)~\(id)", name: String((name(x["name"]) ?? "Station").prefix(60)),
                           breite: (b * 1e6).rounded() / 1e6, laenge: (l * 1e6).rounded() / 1e6,
                           plaetzeGesamt: Int(sicher: zahl(x["capacity"]) ?? 0), system: system)
        }
    }

    /// station_status → Verfügbarkeit (GBFS 1.x–3.x), E-Bikes getrennt gezählt
    public static func statusAnwenden(_ j: JSONWert, system: Int, auf st: inout [Station]) {
        var ix: [String: Int] = [:]
        for (i, s) in st.enumerated() where s.system == system { ix[s.id] = i }
        for x in j["data"]?["stations"]?.liste ?? [] {
            guard let id = text(x["station_id"]), let i = ix["\(system)~\(id)"] else { continue }
            let alle = Int(sicher: zahl(x["num_bikes_available"]) ?? zahl(x["num_vehicles_available"]) ?? 0)
            let e = min(alle, Int(sicher: zahl(x["num_ebikes_available"]) ?? 0))
            st[i].raeder = alle - e
            st[i].ebikes = e
            st[i].plaetze = Int(sicher: zahl(x["num_docks_available"]) ?? -1)
            func aus(_ k: String) -> Bool {
                if case .wahr(false)? = x[k] { return true }
                return x[k]?.zahl == 0
            }
            st[i].inBetrieb = !(aus("is_installed") || aus("is_renting") || aus("is_returning"))
            st[i].bekannt = true
        }
    }

    /// Fahrzeugtypen → (Fahrräder, davon mit Motor); nil = keine Typen-Liste
    public static func radTypen(_ typen: JSONWert?) -> (alle: [String], e: [String])? {
        guard let t = typen?["data"]?["vehicle_types"]?.liste else { return nil }
        let r = t.filter { ($0["form_factor"]?.text ?? "").contains("bicycle") }
        let e = r.filter { ($0["propulsion_type"]?.text).map { $0 != "human" } ?? false }
        return (r.compactMap { text($0["vehicle_type_id"]) }, e.compactMap { text($0["vehicle_type_id"]) })
    }

    /// Frei abgestellte Räder eines Systems rund ums Ziel (Web cbFreeOf/cbFree): nicht reserviert/defekt, ohne Station,
    /// nur Fahrrad-Typen; höchstens 3000. Je Rad eine „Station“ mit 1 Rad bzw. 1 E-Bike.
    public static func freieRaeder(_ j: JSONWert, system i: Int, sys: System, la: Double, lo: Double, radius: Double) -> [Station] {
        let rad = Set(sys.radTypen ?? []), e = Set(sys.eTypen ?? [])
        let liste = j["data"]?["bikes"]?.liste ?? j["data"]?["vehicles"]?.liste ?? []
        var aus: [Station] = []
        for v in liste {
            guard let b = zahl(v["lat"]), let l = zahl(v["lon"]), b != 0 || l != 0 else { continue }
            if v["is_reserved"]?.istWahr == true || v["is_disabled"]?.istWahr == true { continue }
            if let st = text(v["station_id"]), !st.isEmpty { continue }
            guard let typ = text(v["vehicle_type_id"]), rad.contains(typ) else { continue }
            guard Geo.entfernung((b, l), (la, lo)) < radius + 4000 else { continue }
            let istE = e.contains(typ)
            let id = text(v["bike_id"]) ?? text(v["vehicle_id"]) ?? "\(aus.count)"
            var s = Station(id: "\(i)~f\(id)", name: "\(sys.name) \(istE ? "E-Bike" : "Fahrrad")",
                            breite: (b * 1e6).rounded() / 1e6, laenge: (l * 1e6).rounded() / 1e6, plaetzeGesamt: 0, system: i)
            s.raeder = istE ? 0 : 1
            s.ebikes = istE ? 1 : 0
            s.bekannt = true
            s.frei = true
            aus.append(s)
            if aus.count >= 3000 { break }
        }
        return aus
    }

    /// Frei abgestellte Räder eines Systems ersetzen (Web cbFree: alte dieses Systems raus, neue dazu)
    public static func freieErsetzen(_ neu: [Station], system i: Int, in st: inout [Station]) {
        st.removeAll { $0.istFrei && $0.system == i }
        st.append(contentsOf: neu)
    }

    /// Ergebnisse zusammenführen: meiste Stationen zuerst, höchstens 4 Systeme, dasselbe Netz doppelt im Katalog weglassen
    public static func zusammen(_ treffer: [(System, [Station])]) -> ([System], [Station]) {
        var sys: [System] = [], st: [Station] = [], gesehen = Set<String>()
        func zelle(_ s: Station) -> String { "\(Int((s.breite * 2000).rounded())),\(Int((s.laenge * 1500).rounded()))" }
        for (s, liste) in treffer.sorted(by: { $0.1.count > $1.1.count }) {
            guard sys.count < 4, Double(liste.filter { gesehen.contains(zelle($0)) }.count) <= Double(liste.count) / 2 else { continue }
            let k = sys.count
            sys.append(s)
            for x in liste.prefix(4000 - st.count) {
                gesehen.insert(zelle(x))
                let roh = x.id.split(separator: "~", maxSplits: 1).last.map(String.init) ?? x.id
                st.append(Station(id: "\(k)~\(roh)", name: x.name, breite: x.breite, laenge: x.laenge, plaetzeGesamt: x.plaetzeGesamt, system: k))
            }
        }
        return (sys, st)
    }

    /// Anzeigename des Systems (Web: „Bike Share“, Stadt am Ende weg)
    public static func kurzname(_ n: String) -> String {
        let a = n.replacingOccurrences(of: "\\s+(Bike ?Share|Bikeshare)$", with: "", options: [.regularExpression, .caseInsensitive])
            .replacingOccurrences(of: "\\s+(Berlin|Germany|Deutschland)$", with: "", options: [.regularExpression, .caseInsensitive])
        return a.isEmpty ? "Leihrad" : a
    }

    // MARK: Rad-Etappe mit Leihrad (Web bikeRoute/cbPair/cbNear/cbAvail)

    /// Gehen inkl. Umwegfaktor (Web WALK) und Radfahren (Web BIKE, ca. 15 km/h) in m/s
    public static let gehen = 1.33 / 1.3
    public static let radeln = 4.2

    /// Rad holen an `holen` (`hin` m zu Fuß), abgeben an `abgeben`, dann `weg` m zu Fuß
    public struct Paar: Sendable, Equatable {
        public let holen: Station
        public let hin: Double
        public let abgeben: Station
        public let weg: Double
    }

    /// Nächste Station bis `max` m: zum Holen mit Rad (bekannt: mindestens eins), zum Abgeben mit Platz (bekannt: nicht 0)
    public static func naechste(_ st: [Station], la: Double, lo: Double, holen: Bool, max: Double) -> (Station, Double)? {
        var best: (Station, Double)?
        for s in st where s.inBetrieb {
            if holen && s.bekannt && s.raeder + s.ebikes < 1 { continue }
            if !holen && (s.istFrei || (s.bekannt && s.plaetze == 0)) { continue }
            let d = StandortLogik.entfernung(la, lo, s.breite, s.laenge)
            if d <= max && d < (best?.1 ?? .infinity) { best = (s, d) }
        }
        return best
    }

    /// Web cbPair(a, b, 900): nil, wenn eine Seite fehlt oder beide dieselbe Station sind
    public static func paar(_ st: [Station], von a: (Double, Double), nach b: (Double, Double), max: Double = 900) -> Paar? {
        guard let s1 = naechste(st, la: a.0, lo: a.1, holen: true, max: max),
              let s2 = naechste(st, la: b.0, lo: b.1, holen: false, max: max), s1.0.id != s2.0.id else { return nil }
        return Paar(holen: s1.0, hin: s1.1, abgeben: s2.0, weg: s2.1)
    }

    /// Gesamtdauer in s wie Web: hin gehen + 90 s Ausleihen + fahren + 60 s Abgeben + weg gehen
    public static func dauer(_ p: Paar, fahrt: Double) -> Double {
        p.hin / gehen + 90 + fahrt / radeln + 60 + p.weg / gehen
    }

    /// Web cbAvail: „3 Räder (1 E-Bike) · 5 freie Plätze“, ohne Live-Stand „Verfügbarkeit wird geladen …“
    public static func verfuegbar(_ s: Station) -> String {
        guard s.bekannt else { return "Verfügbarkeit wird geladen …" }
        let r = s.raeder + s.ebikes
        var t = "\(r) " + (r == 1 ? "Rad" : "Räder")
        if s.ebikes > 0 { t += " (\(s.ebikes) E-Bike" + (s.ebikes == 1 ? "" : "s") + ")" }
        if s.plaetze >= 0 { t += " · \(s.plaetze) " + (s.plaetze == 1 ? "freier Platz" : "freie Plätze") }
        return t
    }
}
