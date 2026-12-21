import Foundation

/// Titelbild-Quellen wie die Web-App (Ferdinand 20.12.2026, Entwurf A „Eine Seite“, `coverSrc`/`TMO`/`tmoFor` in 09-profil.js):
/// `cover` = `{ph}` Foto der Reise · `{mo}` gezeichnetes Motiv (Postkarte, Pastellflächen) · `{st}` Foto aus der Mediathek
/// (nur Titelbild, Storage `trips/<id>/titel/<hash>`) · `{txt,col}` Buchstaben · fehlt = automatisch (neuestes Foto, ohne Foto passendes Motiv).
/// Die Anzeige-Kennung (`ReiseKopf.titelbild`, `Reise.titelbildAnzeige`) ist eine Foto-ID, „mo:<motiv>“ oder „st:trips/…“.
public enum Titelmotive {
    public struct Motiv: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        /// Suchwörter im Reisenamen und in den Zielen (nur Städte)
        public let woerter: [String]
        public var istStadt: Bool { !woerter.isEmpty }
    }

    /// Reihenfolge wie `TMO` der Web-App; Bilder: `bilder/titel/<id>.svg` (Web), Asset „titel-<id>“ (iPhone)
    public static let alle: [Motiv] = [
        Motiv(id: "paris", name: "Paris", woerter: ["paris"]),
        Motiv(id: "newyork", name: "New York", woerter: ["new york", "nyc", "manhattan", "brooklyn"]),
        Motiv(id: "rom", name: "Rom", woerter: ["rom", "roma", "rome"]),
        Motiv(id: "london", name: "London", woerter: ["london"]),
        Motiv(id: "barcelona", name: "Barcelona", woerter: ["barcelona"]),
        Motiv(id: "lissabon", name: "Lissabon", woerter: ["lissabon", "lisboa", "lisbon"]),
        Motiv(id: "strand", name: "Strand", woerter: []),
        Motiv(id: "stadt", name: "Stadt", woerter: []),
        Motiv(id: "berge", name: "Berge", woerter: []),
        Motiv(id: "roadtrip", name: "Roadtrip", woerter: []),
        Motiv(id: "insel", name: "Insel", woerter: []),
        Motiv(id: "winter", name: "Winter", woerter: []),
    ]
    public static var staedte: [Motiv] { alle.filter(\.istStadt) }
    public static var allgemein: [Motiv] { alle.filter { !$0.istStadt } }
    public static func motiv(_ id: String) -> Motiv? { alle.first { $0.id == id } }

    /// Passendes Stadt-Motiv (`tmoFor`): Reisename und Ziele kleingeschrieben, alles außer a–z, 0–9, äöüß wird Leerzeichen
    public static func passend(name: String, ziele: [String]) -> String? {
        let text = suchtext(name: name, ziele: ziele)
        return staedte.first { m in m.woerter.contains { text.contains(" " + $0 + " ") } }?.id
    }

    /// Landschafts-Motive nach Suchwörtern (`TMO_LAND` der Web-App), Reihenfolge = Vorrang
    static let landschaft: [(motiv: String, woerter: [String])] = [
        ("winter", ["ski", "skiurlaub", "skifahren", "skireise", "snowboard", "winterurlaub", "winterreise", "lappland"]),
        ("roadtrip", ["roadtrip", "road trip", "rundreise", "camper", "wohnmobil", "campervan", "vanlife", "route 66"]),
        ("insel", ["insel", "inseln", "mallorca", "menorca", "ibiza", "formentera", "kreta", "korfu", "rhodos", "kos", "santorini", "mykonos", "naxos", "sardinien", "sizilien", "korsika", "zypern", "malta", "madeira", "azoren", "kanaren", "teneriffa", "gran canaria", "lanzarote", "fuerteventura", "la palma", "bali", "lombok", "malediven", "mauritius", "seychellen", "hawaii", "maui", "karibik", "kuba", "jamaika", "sansibar", "sylt", "rügen", "usedom"]),
        ("strand", ["strand", "strandurlaub", "badeurlaub", "beach", "meer", "küste", "ostsee", "nordsee", "algarve", "riviera", "costa brava", "costa del sol", "adria", "amalfiküste", "rimini", "phuket"]),
        ("berge", ["berge", "gebirge", "alpen", "wandern", "wanderurlaub", "hüttentour", "dolomiten", "tirol", "südtirol", "allgäu", "zermatt", "garmisch", "zugspitze", "berchtesgaden", "schwarzwald", "harz", "pyrenäen", "himalaya", "patagonien"]),
    ]

    /// Motiv für Reisen ohne Foto und ohne eigene Wahl (`tmoAuto`, Ferdinand 21.12.2026): Stadt, sonst Landschaft, sonst „Stadt“
    public static func automatisch(name: String, ziele: [String]) -> String {
        if let m = passend(name: name, ziele: ziele) { return m }
        let text = suchtext(name: name, ziele: ziele)
        return landschaft.first { l in l.woerter.contains { text.contains(" " + $0 + " ") } }?.motiv ?? "stadt"
    }

    private static func suchtext(name: String, ziele: [String]) -> String {
        let roh = ([name] + ziele).filter { !$0.isEmpty }.joined(separator: " ").lowercased()
        var t = ""
        var leer = false
        for z in roh {
            let ok = ("a"..."z").contains(z) || ("0"..."9").contains(z) || "äöüß".contains(z)
            if ok { t.append(z); leer = false } else if !leer { t.append(" "); leer = true }
        }
        return " " + t + " "
    }

    /// Erlaubter Speicherpfad eines Mediathek-Titelbilds dieser Reise („st:trips/<id>/titel/<datei>“)
    public static func speicherOk(_ st: String, reise: String) -> Bool {
        let vorne = "st:trips/\(reise)/titel/"
        guard st.hasPrefix(vorne), !st.contains("..") else { return false }
        let datei = st.dropFirst(vorne.count)
        return !datei.isEmpty && datei.count <= 80 && datei.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }
    }

    /// Anzeige-Kennung wie `coverSrc`: Buchstaben → nil, Motiv → „mo:<id>“, Mediathek → „st:…“, gewähltes Foto (wenn noch da), sonst neuestes,
    /// ohne Foto das Motiv `auto` (nur Reisen, nicht Ziele der Wunschliste)
    public static func anzeige(cover: JSONWert?, fotos: [String], reise: String, motiv auto: String? = nil) -> String? {
        if cover?["txt"]?.istWahr ?? false { return nil }
        if let mo = cover?["mo"]?.text, motiv(mo) != nil { return "mo:" + mo }
        if let st = cover?["st"]?.text, speicherOk(st, reise: reise) { return st }
        if let ph = cover?["ph"]?.text, !ph.isEmpty, fotos.contains(ph) { return ph }
        return fotos.last ?? auto.map { "mo:" + $0 }
    }

    /// Art der Wahl für die Auswahl: "letters", "motif", "library", "photo" oder "auto"
    public static func art(cover: JSONWert?) -> String {
        if cover?["txt"]?.istWahr ?? false { return "letters" }
        if cover?["mo"]?.text.map({ motiv($0) != nil }) ?? false { return "motif" }
        if !(cover?["st"]?.text ?? "").isEmpty { return "library" }
        if !(cover?["ph"]?.text ?? "").isEmpty { return "photo" }
        return "auto"
    }

    /// Pastellfarben für Buchstaben (`CV_COLS` der Web-App, gleiche Werte wie `ReiseMenue.farben`)
    public static var farben: [String] { ReiseMenue.farben.map { String(format: "#%06X", $0) } }
}

/// Was im Titelbild-Blatt gewählt ist (vor „Übernehmen“)
public enum TitelWahl: Sendable, Equatable, Hashable {
    case automatisch
    case foto(String)
    case motiv(String)
    /// schon hochgeladenes Mediathek-Foto („st:trips/…/titel/…“)
    case speicher(String)
    case buchstaben(farbe: String)

    /// Aktuelle Wahl aus `cover`
    public init(cover: JSONWert?) {
        if cover?["txt"]?.istWahr ?? false {
            self = .buchstaben(farbe: cover?["col"]?.text ?? "")
        } else if let mo = cover?["mo"]?.text, Titelmotive.motiv(mo) != nil {
            self = .motiv(mo)
        } else if let st = cover?["st"]?.text, !st.isEmpty {
            self = .speicher(st)
        } else if let ph = cover?["ph"]?.text, !ph.isEmpty {
            self = .foto(ph)
        } else {
            self = .automatisch
        }
    }

    /// Neuer Wert für `cover` (nil = Feld entfernen)
    public var cover: JSONWert? {
        switch self {
        case .automatisch: return nil
        case .foto(let f): return f.isEmpty ? nil : .objekt(["ph": .text(f)])
        case .motiv(let m): return Titelmotive.motiv(m) == nil ? nil : .objekt(["mo": .text(m)])
        case .speicher(let s): return s.isEmpty ? nil : .objekt(["st": .text(s)])
        case .buchstaben(let c):
            var o: [String: JSONWert] = ["txt": .zahl(1)]
            if !c.isEmpty { o["col"] = .text(c) }
            return .objekt(o)
        }
    }
}
