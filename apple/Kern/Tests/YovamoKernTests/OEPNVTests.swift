import Foundation
import Testing
@testable import YovamoKern

@Suite("ÖPNV über Transitous")
struct OEPNVTests {
    @Test func anfrageWieWebApp() {
        let u = OEPNV.anfrage(von: .init(breite: 52.5251, laenge: 13.3694), nach: .init(breite: 52.5076, laenge: 13.3904),
                              zeit: Date(timeIntervalSince1970: 1_765_702_800))
        let s = u.absoluteString
        #expect(s.hasPrefix("https://api.transitous.org/api/v5/plan?"))
        #expect(s.contains("fromPlace=52.525100,13.369400"))
        #expect(s.contains("toPlace=52.507600,13.390400"))
        #expect(s.contains("numItineraries=5"))
        #expect(s.contains("language=de"))
        #expect(s.contains("time=2025-12-14T09:00:00.000Z"))
        #expect(!s.contains("arriveBy"))
        let a = OEPNV.anfrage(von: .init(breite: 1, laenge: 2), nach: .init(breite: 3, laenge: 4), zeit: .now, ankunft: true)
        #expect(a.absoluteString.contains("arriveBy=true"))
    }

    @Test func polylineGoogleBeispiel() {
        // Beispiel aus Googles Doku (Genauigkeit 5)
        let p = OEPNV.verlauf("_p~iF~ps|U_ulLnnqC_mqNvxq`@", genauigkeit: 5)
        #expect(p.count == 3)
        #expect(abs(p[0].breite - 38.5) < 1e-9 && abs(p[0].laenge - -120.2) < 1e-9)
        #expect(abs(p[1].breite - 40.7) < 1e-9 && abs(p[1].laenge - -120.95) < 1e-9)
        #expect(abs(p[2].breite - 43.252) < 1e-9 && abs(p[2].laenge - -126.453) < 1e-9)
    }

    @Test func antwortLesen() throws {
        let json = #"""
        {"itineraries":[{"id":"i1","duration":1260,"startTime":"2026-12-14T09:02:00Z","endTime":"2026-12-14T09:23:00Z","transfers":1,
          "legs":[
            {"mode":"WALK","from":{"name":"START","lat":52.5251,"lon":13.3694},"to":{"name":"Berlin Hbf","lat":52.5250,"lon":13.3690,"track":"3"},
             "duration":180,"distance":150,"startTime":"2026-12-14T09:02:00Z","endTime":"2026-12-14T09:05:00Z"},
            {"mode":"SUBURBAN","routeShortName":"S5","routeColor":"ff6600","headsign":"Strausberg Nord","agencyName":"S-Bahn Berlin",
             "from":{"name":"Berlin Hbf","lat":52.5250,"lon":13.3690},"to":{"name":"Friedrichstraße","lat":52.5202,"lon":13.3870},
             "duration":240,"startTime":"2026-12-14T09:06:00Z","endTime":"2026-12-14T09:10:00Z",
             "intermediateStops":[{"name":"Hackescher Markt","lat":52.52,"lon":13.40,"departure":"2026-12-14T09:08:00Z"}],
             "legGeometry":{"points":"_p~iF~ps|U_ulLnnqC","precision":5}},
            {"mode":"SUBWAY","displayName":"U6 sehr langer Linienname X","routeColor":"zzz",
             "from":{"name":"Friedrichstraße"},"to":{"name":"Kochstraße"},"duration":300},
            {"mode":"WALK","from":{"name":"Kochstraße"},"to":{"name":"END"},"duration":120,"distance":90}
          ]}]}
        """#
        let v = try OEPNV.verbindungen(aus: Data(json.utf8))
        #expect(v.count == 1)
        let x = v[0]
        #expect(x.dauer == 1260 && x.umstiege == 1)
        #expect(x.fahrten.map(\.linie) == ["S5", "U6 sehr langer …"])
        #expect(x.abschnitte[1].farbe == "FF6600")
        #expect(x.abschnitte[2].farbe == "3D6E9E")        // ungültige Farbe → Ersatz für U-Bahn
        #expect(x.abschnitte[1].artName == "S-Bahn")
        #expect(x.abschnitte[1].zwischenhalte.first?.name == "Hackescher Markt")
        #expect(x.abschnitte[1].verlauf.count == 2)
        #expect(x.abschnitte[0].von.name == "START" && x.abschnitte[0].nach.gleis == "3")
        #expect(!x.abschnitte[0].istFahrt && x.abschnitte[0].linie.isEmpty)
        #expect(x.start != nil)
    }

    @Test func leereAntwort() throws {
        #expect(try OEPNV.verbindungen(aus: Data("{}".utf8)).isEmpty)
    }
}

@Suite("ÖPNV-Zeitpunkt")
struct OEPNVZeitTests {
    let iso = ISO8601DateFormatter()

    @Test func andererTagNeunUhrOrtszeit() {
        // Berlin (13,4° → +1 h): 09:00 Ortszeit = 08:00 UTC
        let d = OEPNV.zeitpunkt(tag: "2026-12-20", uhr: nil, laenge: 13.4, heute: "2026-12-13")
        #expect(iso.string(from: d) == "2026-12-20T08:00:00Z")
        // New York (−74° → −5 h): 10:30 Ortszeit = 15:30 UTC
        let n = OEPNV.zeitpunkt(tag: "2026-12-20", uhr: "10:30", laenge: -74.0, heute: "2026-12-13")
        #expect(iso.string(from: n) == "2026-12-20T15:30:00Z")
    }

    @Test func heuteOhneUhrzeitJetzt() {
        let jetzt = Date(timeIntervalSince1970: 1_765_703_123)
        let d = OEPNV.zeitpunkt(tag: "2026-12-13", uhr: nil, laenge: 13.4, heute: "2026-12-13", jetzt: jetzt)
        #expect(d.timeIntervalSince1970 == 1_765_702_800)
    }

    /// Fahrplanzeiten sind Ortszeiten (Analyse 31.12.2026): 09:00 in New York bleibt 09:00, auch wenn das iPhone in Berlin steht
    @Test func ortszeit() throws {
        let ny = TimeZone(identifier: "America/New_York")!, berlin = TimeZone(identifier: "Europe/Berlin")!
        let a = OEPNV.zeitpunkt(tag: "2026-12-20", uhr: "09:00", laenge: -74, zone: ny, heute: "2026-12-13")
        #expect(a == OEPNV.datum("2026-12-20T14:00:00Z"))
        // Sommerzeit: grob nach Längengrad läge Berlin eine Stunde daneben
        #expect(OEPNV.zeitpunkt(tag: "2026-07-20", uhr: "09:00", laenge: 13.4, zone: berlin, heute: "2026-12-13") == OEPNV.datum("2026-07-20T07:00:00Z"))
        let json = #"{"itineraries":[{"duration":600,"legs":[{"mode":"WALK","from":{"name":"START"},"to":{"name":"A","tz":"America/New_York"}},{"mode":"SUBWAY","from":{"name":"A","tz":"America/New_York"},"to":{"name":"B","tz":"America/New_York"}}]}]}"#
        let v = try #require(try OEPNV.verbindungen(aus: Data(json.utf8)).first)
        #expect(v.startZone == ny && v.endZone == ny)
    }
}
