import Foundation

/// ÖPNV-Verbindungen mit Umstiegen – dieselbe Quelle wie die Web-App (src/teile/11-oepnv.js `extFor`):
/// Transitous (MOTIS, api.transitous.org/api/v5/plan).
/// ACHTUNG Lizenz: Transitous ist nicht für kommerzielle Nutzung freigegeben (Prüfung 12.12.2026) –
/// vor dem Store-Start durch eigenen MOTIS-Server oder einen Bezahl-Dienst ersetzen (nur `basisAdresse` tauschen).
public enum OEPNV {
    public static let basisAdresse = URL(string: "https://api.transitous.org/api/v5/plan")!

    public struct Punkt: Sendable, Equatable {
        public let breite: Double
        public let laenge: Double
        public init(breite: Double, laenge: Double) { self.breite = breite; self.laenge = laenge }
    }

    /// Wie die Web-App: bis zu 5 Verbindungen, Sprache Deutsch, Abfahrt (oder Ankunft) zum Zeitpunkt
    public static func anfrage(von a: Punkt, nach b: Punkt, zeit: Date, ankunft: Bool = false, anzahl: Int = 5) -> URL {
        var k = URLComponents(url: basisAdresse, resolvingAgainstBaseURL: false)!
        let iso = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        var q = [
            URLQueryItem(name: "fromPlace", value: String(format: "%.6f,%.6f", a.breite, a.laenge)),
            URLQueryItem(name: "toPlace", value: String(format: "%.6f,%.6f", b.breite, b.laenge)),
            URLQueryItem(name: "time", value: iso.string(from: zeit)),
            URLQueryItem(name: "numItineraries", value: String(anzahl)),
            URLQueryItem(name: "language", value: "de")
        ]
        if ankunft { q.insert(URLQueryItem(name: "arriveBy", value: "true"), at: 3) }
        k.queryItems = q
        return k.url!
    }

    /// Antwort lesen → Verbindungen (höchstens 6, wie `extSlim`)
    public static func verbindungen(aus daten: Data) throws -> [Verbindung] {
        let antwort = try JSONDecoder().decode(Antwort.self, from: daten)
        return (antwort.itineraries ?? []).prefix(6).map(Verbindung.init)
    }

    // MARK: Ergebnis

    public struct Verbindung: Sendable, Equatable, Identifiable {
        public let id: String
        public let dauer: Int              // Sekunden
        public let start: Date?
        public let ende: Date?
        public let umstiege: Int
        public let abschnitte: [Abschnitt]

        /// Nur Fahrten (ohne Fußwege)
        public var fahrten: [Abschnitt] { abschnitte.filter(\.istFahrt) }

        /// Zeitzone am Anfang bzw. Ende (Web `l.f.tz`): Fahrplanzeiten sind Ortszeiten. Mit der Zeitzone des Geräts zeigte die App
        /// beim Planen von zu Hause für New York 15:00 statt 09:00 (Analyse 31.12.2026).
        public var startZone: TimeZone? { halte.lazy.compactMap(\.zone).first }
        public var endZone: TimeZone? { halte.reversed().lazy.compactMap(\.zone).first }
        private var halte: [Halt] { abschnitte.flatMap { [$0.von, $0.nach] } }
    }

    public struct Abschnitt: Sendable, Equatable {
        public let art: String             // MOTIS-Mode (WALK, BUS, SUBWAY, …)
        public let linie: String           // kurzer Name wie die Web-App (höchstens 16 Zeichen)
        public let farbe: String?          // "RRGGBB" ohne #, wenn gültig
        public let textFarbe: String?
        public let richtung: String
        public let betreiber: String
        public let von: Halt
        public let nach: Halt
        public let dauer: Int
        public let strecke: Double         // Meter
        public let zwischenhalte: [Halt]
        public let verlauf: [Punkt]        // Streckenverlauf zum Zeichnen

        public var istFahrt: Bool { !["WALK", "BIKE", "CAR", "RENTAL"].contains(art) }
        /// Deutscher Name der Verkehrsart (wie EXTMODE)
        public var artName: String { OEPNV.artNamen[art] ?? (istFahrt ? "Fahrt" : "Fußweg") }
    }

    public struct Halt: Sendable, Equatable {
        public let name: String
        public let breite: Double
        public let laenge: Double
        public let zeit: Date?
        public let gleis: String?
        public var zone: TimeZone? = nil
    }

    public static let artNamen: [String: String] = [
        "WALK": "Fußweg", "RAIL": "Zug", "HIGHSPEED_RAIL": "Zug", "LONG_DISTANCE": "Zug", "NIGHT_RAIL": "Nachtzug",
        "REGIONAL_RAIL": "Zug", "REGIONAL_FAST_RAIL": "Zug", "SUBURBAN": "S-Bahn", "SUBWAY": "U-Bahn", "METRO": "U-Bahn",
        "TRAM": "Tram", "BUS": "Bus", "COACH": "Fernbus", "FERRY": "Fähre", "FUNICULAR": "Standseilbahn",
        "AERIAL_LIFT": "Seilbahn", "AIRPLANE": "Flug"
    ]

    /// Ersatzfarben je Art, wenn der Fahrplan keine liefert (wie EXTCOL)
    public static let ersatzFarben: [String: String] = [
        "BUS": "5E7FA8", "COACH": "5E7FA8", "FERRY": "2E86AB", "TRAM": "B0563A",
        "SUBWAY": "3D6E9E", "METRO": "3D6E9E", "SUBURBAN": "2F7D5B"
    ]

    /// Google-Polyline-Format (MOTIS: Genauigkeit meist 6 Stellen), wie `polyDec`
    public static func verlauf(_ s: String, genauigkeit: Int = 6) -> [Punkt] {
        let f = pow(10.0, Double(genauigkeit))
        let b = Array(s.utf8)
        var i = 0, la = 0, lo = 0
        var r: [Punkt] = []
        while i < b.count {
            var v = [0, 0]
            for j in 0..<2 {
                var sh = 0, wert = 0, c = 0
                repeat {
                    guard i < b.count else { return r }
                    c = Int(b[i]) - 63; i += 1
                    wert |= (c & 31) << sh
                    sh += 5
                } while c >= 32
                v[j] = (wert & 1) != 0 ? ~(wert >> 1) : (wert >> 1)
            }
            la += v[0]; lo += v[1]
            r.append(Punkt(breite: Double(la) / f, laenge: Double(lo) / f))
        }
        return r
    }

    // MARK: MOTIS-Antwort (nur benötigte Felder)

    struct Antwort: Decodable { let itineraries: [Reiseweg]? }
    struct Reiseweg: Decodable {
        let id: String?; let duration: Int?; let startTime: String?; let endTime: String?
        let transfers: Int?; let legs: [Leg]?
    }
    struct Leg: Decodable {
        let mode: String?; let from: Ort?; let to: Ort?; let duration: Int?; let distance: Double?
        let startTime: String?; let endTime: String?; let headsign: String?; let agencyName: String?
        let routeColor: String?; let routeTextColor: String?; let routeShortName: String?
        let displayName: String?; let routeLongName: String?; let tripShortName: String?
        let intermediateStops: [Ort]?; let legGeometry: Linie?
    }
    struct Ort: Decodable {
        let name: String?; let lat: Double?; let lon: Double?
        let arrival: String?; let departure: String?; let track: String?; let tz: String?
    }
    struct Linie: Decodable { let points: String?; let precision: Int? }

    static func datum(_ s: String?) -> Date? {
        guard let s else { return nil }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let d = f.date(from: s) { return d }
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    static func farbe(_ s: String?) -> String? {
        guard let s, s.count == 6, s.allSatisfy(\.isHexDigit) else { return nil }
        return s.uppercased()
    }
}

extension OEPNV.Verbindung {
    init(_ w: OEPNV.Reiseweg) {
        let teile = (w.legs ?? []).map(OEPNV.Abschnitt.init)
        self.init(id: w.id ?? UUID().uuidString, dauer: w.duration ?? 0,
                  start: OEPNV.datum(w.startTime), ende: OEPNV.datum(w.endTime),
                  umstiege: w.transfers ?? max(0, teile.filter(\.istFahrt).count - 1),
                  abschnitte: teile)
    }
}

extension OEPNV.Abschnitt {
    init(_ l: OEPNV.Leg) {
        let art = l.mode ?? "WALK"
        let fahrt = !["WALK", "BIKE", "CAR", "RENTAL"].contains(art)
        var name = fahrt ? [l.routeShortName, l.displayName, l.routeLongName, l.tripShortName]
            .compactMap { $0 }.first { !$0.isEmpty } ?? OEPNV.artNamen[art] ?? "" : ""
        if name.count > 16 { name = String(name.prefix(15)) + "…" }
        let start = OEPNV.datum(l.startTime), ende = OEPNV.datum(l.endTime)
        self.init(
            art: art, linie: name,
            farbe: OEPNV.farbe(l.routeColor) ?? (fahrt ? OEPNV.ersatzFarben[art] : nil),
            textFarbe: OEPNV.farbe(l.routeTextColor),
            richtung: l.headsign ?? "", betreiber: l.agencyName ?? "",
            von: OEPNV.Halt(l.from, zeit: start), nach: OEPNV.Halt(l.to, zeit: ende),
            dauer: l.duration ?? Int((ende?.timeIntervalSince(start ?? ende!) ?? 0)),
            strecke: l.distance ?? 0,
            zwischenhalte: fahrt ? (l.intermediateStops ?? []).map { OEPNV.Halt($0, zeit: OEPNV.datum($0.departure ?? $0.arrival)) } : [],
            verlauf: l.legGeometry?.points.map { OEPNV.verlauf($0, genauigkeit: l.legGeometry?.precision ?? 6) } ?? []
        )
    }
}

extension OEPNV.Halt {
    init(_ o: OEPNV.Ort?, zeit: Date?) {
        self.init(name: o?.name ?? "", breite: o?.lat ?? 0, laenge: o?.lon ?? 0, zeit: zeit,
                  gleis: o?.track.flatMap { $0.isEmpty ? nil : $0 }, zone: o?.tz.flatMap { TimeZone(identifier: $0) })
    }
}

public extension OEPNV {
    /// Abfragezeitpunkt wie `extWhen`: heute → jetzt (auf 10 min gerundet), sonst Tag + Uhrzeit (Standard 09:00)
    /// in grober Ortszeit nach Längengrad (Stunden = Längengrad / 15). Die Web-App rechnet in New York genauer.
    /// Mit bekannter Zeitzone des Orts genau, sonst grob (Sommerzeit und Länder abseits ihres Längengrads lägen bis zu 2 Stunden daneben).
    static func zeitpunkt(tag: String, uhr: String?, laenge: Double, zone: TimeZone? = nil, heute: String, jetzt: Date = Date()) -> Date {
        if tag == heute && (uhr ?? "").isEmpty {
            return Date(timeIntervalSince1970: (jetzt.timeIntervalSince1970 / 600).rounded(.down) * 600)
        }
        let u = (uhr?.isEmpty == false ? uhr! : "09:00").split(separator: ":").compactMap { Int($0) }
        let t = tag.split(separator: "-").compactMap { Int($0) }
        var k = Calendar(identifier: .gregorian)
        k.timeZone = zone ?? TimeZone(identifier: "UTC")!
        guard t.count == 3, u.count >= 2,
              let basis = k.date(from: DateComponents(year: t[0], month: t[1], day: t[2], hour: u[0], minute: u[1]))
        else { return jetzt }
        if zone != nil { return basis }
        return basis.addingTimeInterval(-Double(Int((laenge / 15).rounded())) * 3600)
    }
}
