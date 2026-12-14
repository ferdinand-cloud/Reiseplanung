import Foundation

/// Orte aus einer Datei lesen wie Web `ziParse` (07-ziele-suche.js): Google Takeout („Markierte Orte“ als GeoJSON,
/// Listen als CSV), GeoJSON, KML (z. B. My Maps), GPX, CSV/Tabelle. Orte ohne Lage tragen `lage == nil`
/// und werden in der App per Suche gefunden (`ziFind`/`rnpFind`).
public enum OrteDatei {
    public static let hoechstens = 1000

    public struct Ort: Equatable, Sendable {
        public var name: String
        public var adresse: String
        public var notiz: String
        public var kategorie: String
        public var link: String?
        public var lage: Lage?
    }

    public enum Ergebnis: Equatable, Sendable {
        case fehler(String)
        /// `quelle` z. B. „Google Maps · Lissabon“ (wird als `imp` gespeichert), `gekuerzt` = mehr als 1000 Orte
        case orte(quelle: String, orte: [Ort], gekuerzt: Bool)
    }

    public static func lesen(name: String, text roh: String) -> Ergebnis {
        let dateiname = name.lowercased()
        let endung = dateiname.contains(".") ? String(dateiname.split(separator: ".").last ?? "") : ""
        let basis = name.contains(".") ? String(name[..<name.lastIndex(of: ".")!]).trimmingCharacters(in: .whitespaces) : name
        var t = roh
        if t.hasPrefix("\u{FEFF}") { t.removeFirst() }
        t = t.trimmingCharacters(in: .whitespacesAndNewlines)
        if endung == "kmz" || t.hasPrefix("PK") {
            return .fehler("KMZ-Dateien kann die App nicht lesen. Exportiere die Karte als KML (in Google My Maps: „Als KML exportieren“).")
        }
        if t.isEmpty { return .fehler("Die Datei ist leer.") }
        var out: [Ort] = []
        var quelle = ""
        if t.hasPrefix("{") || t.hasPrefix("[") {
            guard let j = try? JSONWert(jsonText: t) else { return .fehler("Die Datei ist kein gültiges GeoJSON.") }
            let fs: [JSONWert]
            if let l = j.liste { fs = l }
            else if j["type"]?.text == "Feature" { fs = [j] }
            else { fs = j["features"]?.liste ?? [] }
            if fs.isEmpty, j["trips"] != nil || j["places"] != nil {
                return .fehler("Das ist eine Sicherung der App. Lade sie in der Web-App im Konto unter „Sicherung laden“.")
            }
            var google = false
            for f in fs {
                let pr = f["properties"] ?? .objekt([:])
                let lo = pr["location"] ?? pr["Location"] ?? .objekt([:])
                if pr["google_maps_url"] != nil || pr["Google Maps URL"] != nil || pr["location"] != nil { google = true }
                var lage: Lage?
                if f["geometry"]?["type"]?.text == "Point", let c = f["geometry"]?["coordinates"]?.liste, c.count >= 2,
                   let x = c[0].zahl, let y = c[1].zahl { lage = Lage(breite: y, laenge: x) }
                let n = erster(pr, ["name", "Title", "title"]) ?? erster(lo, ["name", "Business Name", "business_name"]) ?? ""
                if let o = ort(name: n, adresse: erster(lo, ["address", "Address"]) ?? erster(pr, ["address"]) ?? "",
                               link: erster(pr, ["google_maps_url", "Google Maps URL", "url"]) ?? "",
                               notiz: erster(pr, ["Comment", "comment", "description", "note"]) ?? "",
                               kategorie: erster(pr, ["category", "Kategorie"]) ?? "", lage: lage) { out.append(o) }
            }
            quelle = (google ? "Google Maps · " : "GeoJSON · ") + basis
        } else if t.hasPrefix("<") {
            let x = XMLOrte()
            let p = XMLParser(data: Data(t.utf8))
            p.delegate = x
            guard p.parse() else { return .fehler("Die Datei ist kein gültiges KML oder GPX.") }
            for e in x.orte {
                if let o = ort(name: e.name, adresse: e.adresse, link: "", notiz: e.notiz, kategorie: e.typ, lage: e.lage) { out.append(o) }
            }
            quelle = (x.kml ? "KML · " : "GPX · ") + (x.dokumentName.isEmpty ? basis : x.dokumentName)
            if out.isEmpty { return .fehler("In der Datei sind keine einzelnen Orte (nur Linien oder Strecken).") }
        } else {
            let zeilen = csvZeilen(t)
            guard zeilen.count >= 2 else { return .fehler("In der Datei stehen keine Orte.") }
            let kopf = zeilen[0].map { normal($0).filter { ("a"..."z").contains($0) } }
            func spalte(_ namen: [String]) -> Int? { kopf.firstIndex { namen.contains($0) } }
            let cN = spalte(["title", "titel", "name", "ort", "place", "bezeichnung"])
            let cU = spalte(["url", "link", "googlemapsurl", "maps"])
            let cNo = spalte(["note", "notiz", "notes", "notizen", "beschreibung", "description", "desc"])
            let cCo = spalte(["comment", "kommentar"])
            let cLa = spalte(["lat", "latitude", "breite", "breitengrad", "y"])
            let cLo = spalte(["lon", "lng", "long", "longitude", "laenge", "lange", "langengrad", "laengengrad", "x"])
            let cA = spalte(["address", "adresse", "anschrift"])
            let cC = spalte(["category", "kategorie", "type", "typ"])
            if cN == nil, cU == nil, cLa == nil || cLo == nil {
                return .fehler("Die Tabelle braucht eine Spalte für den Namen (z. B. „Title“ oder „Name“), einen Link oder Breite/Länge.")
            }
            func wert(_ z: [String], _ c: Int?) -> String { c.flatMap { $0 < z.count ? z[$0] : nil }?.trimmingCharacters(in: .whitespaces) ?? "" }
            func zahl(_ s: String) -> Double? { s.isEmpty ? nil : Double(s.replacingOccurrences(of: ",", with: ".")) }
            for z in zeilen.dropFirst() {
                var lage: Lage?
                if let a = zahl(wert(z, cLa)), let b = zahl(wert(z, cLo)) { lage = Lage(breite: a, laenge: b) }
                let notiz = [wert(z, cNo), wert(z, cCo)].filter { !$0.isEmpty }.joined(separator: " · ")
                if let o = ort(name: wert(z, cN), adresse: wert(z, cA), link: wert(z, cU), notiz: notiz, kategorie: wert(z, cC), lage: lage) {
                    out.append(o)
                }
            }
            quelle = (cU != nil && out.contains { ($0.link ?? "").contains("google.") } ? "Google Maps · " : "Tabelle · ") + basis
        }
        if out.isEmpty { return .fehler("In der Datei wurden keine Orte erkannt.") }
        return .orte(quelle: String(quelle.prefix(80)), orte: Array(out.prefix(hoechstens)), gekuerzt: out.count > hoechstens)
    }

    /// Ein Ort wie `ziItem`: Name aus Link oder Adresse, Lage aus Link, „Ort“ als Rückfall; nil ohne Name und Lage
    static func ort(name: String, adresse: String, link: String, notiz: String, kategorie: String, lage: Lage?) -> Ort? {
        let url = link.lowercased().hasPrefix("http") ? link : ""
        // 0,0 gilt als keine Lage (Takeout-Listen ohne Stecknadel); dann zählt die Lage aus dem Link
        let echt = lage.flatMap(gueltig).flatMap { abs($0.breite) < 1e-6 && abs($0.laenge) < 1e-6 ? nil : $0 }
        var l = echt ?? (url.isEmpty ? nil : lageAusLink(url))
        var n = name.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        if n.isEmpty, !url.isEmpty, let z = NachgetragenSeite.zeile(url) {
            if z.name != "Ort" { n = z.name }
            l = l ?? z.lage
        }
        if n.isEmpty, !adresse.isEmpty { n = adresse.split(separator: ",").first.map { $0.trimmingCharacters(in: .whitespaces) } ?? "" }
        if n.isEmpty && l == nil { return nil }
        let ohneTags = notiz.replacingOccurrences(of: "<[^>]+>", with: " ", options: .regularExpression)
            .split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return Ort(name: String((n.isEmpty ? "Ort" : n).prefix(80)), adresse: String(adresse.trimmingCharacters(in: .whitespaces).prefix(120)),
                   notiz: String(ohneTags.prefix(400)), kategorie: kategorieAus(kategorie),
                   link: url.isEmpty ? nil : String(url.prefix(500)), lage: l)
    }

    static func gueltig(_ l: Lage) -> Lage? { abs(l.breite) <= 90 && abs(l.laenge) <= 180 ? l : nil }

    /// Lage aus einem Kartenlink (`ziLoc` + `parseLoc`): `/maps/search/la,lo`, `!3d…!4d…`, `@la,lo`, `?q=la,lo`/`ll=`
    static func lageAusLink(_ s: String) -> Lage? {
        let muster = [#"/maps/search/\+?(-?\d+\.\d+),\s*\+?(-?\d+\.\d+)"#, #"!3d(-?\d+(?:\.\d+)?)!4d(-?\d+(?:\.\d+)?)"#,
                      #"@(-?\d+(?:\.\d+)?),(-?\d+(?:\.\d+)?)"#, #"[?&](?:q|query|destination|ll)=(-?\d+(?:\.\d+)?)(?:,|%2C)\s*(-?\d+(?:\.\d+)?)"#]
        for m in muster {
            guard let r = try? NSRegularExpression(pattern: m, options: [.caseInsensitive]),
                  let t = r.firstMatch(in: s, range: NSRange(s.startIndex..., in: s)),
                  let a = Range(t.range(at: 1), in: s), let b = Range(t.range(at: 2), in: s),
                  let la = Double(s[a]), let lo = Double(s[b]) else { continue }
            return gueltig(Lage(breite: la, laenge: lo))
        }
        return nil
    }

    /// Kategorie wie `ziCat`: Schlüssel oder Name der Web-Kategorien, sonst Stichworte, sonst „sight“
    static let kategorien: [(String, String)] = [("essen", "Restaurant"), ("cafe", "Café & Süßes"), ("bar", "Bar"), ("kultur", "Museum & Kunst"),
        ("aussicht", "Aussicht"), ("sight", "Sehenswürdigkeit"), ("park", "Park & Spaziergang"), ("shop", "Shopping & Markt"),
        ("erlebnis", "Erlebnis & Wellness"), ("hotel", "Unterkunft"), ("event", "Event")]

    static func kategorieAus(_ roh: String) -> String {
        let v = normal(roh)
        if v.isEmpty { return "sight" }
        if let k = kategorien.first(where: { normal($0.0) == v || normal($0.1) == v }) { return k.0 }
        let regeln: [(String, String)] = [("hotel|hostel|unterkunft|lodging", "hotel"), ("restaurant|essen|food", "essen"),
                                          ("cafe|coffee", "cafe"), ("bar|pub", "bar"), ("museum|galerie|gallery", "kultur"), ("park", "park")]
        return regeln.first { v.range(of: $0.0, options: .regularExpression) != nil }?.1 ?? "sight"
    }

    /// `norm`: klein, ohne Akzente
    static func normal(_ s: String) -> String {
        s.lowercased().folding(options: .diacriticInsensitive, locale: Locale(identifier: "de_DE"))
            .replacingOccurrences(of: "’", with: "'")
    }

    private static func erster(_ w: JSONWert, _ schluessel: [String]) -> String? {
        for k in schluessel { if let t = w[k]?.text, !t.isEmpty { return t } }
        return nil
    }

    /// CSV wie `ziCsvRows`: Trenner , ; oder Tab (nach der Kopfzeile), Anführungszeichen mit "" als Escape
    static func csvZeilen(_ text: String) -> [[String]] {
        let kopf = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? ""
        let semi = kopf.filter { $0 == ";" }.count, komma = kopf.filter { $0 == "," }.count
        let trenner: Character = semi > komma ? ";" : (kopf.contains("\t") && !kopf.contains(",") ? "\t" : ",")
        var zeilen: [[String]] = [], zeile: [String] = [], feld = "", inAnf = false
        var it = Array(text)
        it.append("\n")
        var i = 0
        while i < it.count {
            let c = it[i]
            if inAnf {
                if c == "\"" {
                    if i + 1 < it.count, it[i + 1] == "\"" { feld.append("\""); i += 1 } else { inAnf = false }
                } else { feld.append(c) }
            } else if c == "\"" { inAnf = true }
            else if c == trenner { zeile.append(feld); feld = "" }
            else if c == "\n" || c == "\r" || c == "\r\n" {
                zeile.append(feld); zeilen.append(zeile); zeile = []; feld = ""
            } else { feld.append(c) }
            i += 1
        }
        return zeilen.filter { $0.contains { !$0.trimmingCharacters(in: .whitespaces).isEmpty } }
    }
}

/// KML-Placemarks mit Point und GPX-Wegpunkte (`wpt`) sammeln
final class XMLOrte: NSObject, XMLParserDelegate {
    struct Eintrag { var name = "", notiz = "", adresse = "", typ = "", lage: Lage? }
    var orte: [Eintrag] = []
    var kml = false
    var dokumentName = ""
    private var aktuell: Eintrag?
    private var inPunkt = false
    private var koordinaten = ""
    private var text = ""
    private var pfad: [String] = []

    func parser(_ parser: XMLParser, didStartElement e: String, namespaceURI: String?, qualifiedName: String?, attributes a: [String: String] = [:]) {
        let n = e.split(separator: ":").last.map(String.init) ?? e
        pfad.append(n)
        text = ""
        switch n {
        case "kml": kml = true
        case "Placemark": kml = true; aktuell = Eintrag(); inPunkt = false; koordinaten = ""
        case "Point": inPunkt = true
        case "wpt":
            var w = Eintrag()
            if let la = a["lat"].flatMap(Double.init), let lo = a["lon"].flatMap(Double.init) { w.lage = Lage(breite: la, laenge: lo) }
            aktuell = w
        default: break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters s: String) { text += s }
    func parser(_ parser: XMLParser, foundCDATA d: Data) { text += String(decoding: d, as: UTF8.self) }

    func parser(_ parser: XMLParser, didEndElement e: String, namespaceURI: String?, qualifiedName: String?) {
        let n = e.split(separator: ":").last.map(String.init) ?? e
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let eltern = pfad.dropLast().last ?? ""
        if var a = aktuell {
            switch n {
            case "name" where eltern == "Placemark" || eltern == "wpt": if a.name.isEmpty { a.name = t }
            case "description" where eltern == "Placemark", "desc" where eltern == "wpt": if a.notiz.isEmpty { a.notiz = t }
            case "cmt" where eltern == "wpt": if a.notiz.isEmpty { a.notiz = t }
            case "address" where eltern == "Placemark": a.adresse = t
            case "type" where eltern == "wpt": a.typ = t
            case "coordinates" where inPunkt: koordinaten = t
            case "Point": inPunkt = false
            default: break
            }
            aktuell = a
            if n == "Placemark" {
                let c = koordinaten.split(separator: ",").map { Double($0.trimmingCharacters(in: .whitespacesAndNewlines)) }
                if c.count >= 2, let lo = c[0], let la = c[1] { a.lage = Lage(breite: la, laenge: lo); orte.append(a) }
                aktuell = nil
            } else if n == "wpt" {
                if a.lage != nil { orte.append(a) }
                aktuell = nil
            }
        } else if n == "name", eltern == "Document", dokumentName.isEmpty {
            dokumentName = t
        }
        text = ""
        pfad.removeLast()
    }
}
