import Foundation
import Testing
@testable import YovamoKern

@Suite("Offline-Karte: Gebiet und Kacheln wie Web offBox/offPlan")
struct OfflineGebietTests {
    @Test func stadtBisZoom16() throws {
        let r = try Reise(id: "t", jsonText: """
        {"name":"T","start":"2026-12-10","end":"2026-12-11",
         "places":{"a":{"n":"A","la":52.5,"lo":13.4},"b":{"n":"B","la":52.51,"lo":13.4},"x":{"n":"Ohne Lage"}},
         "hotels":[{"n":"H","la":52.52,"lo":13.45}]}
        """)
        let g = try #require(r.offlineGebiet)
        // Werte aus der Web-Funktion offPlan für dieselben Punkte
        #expect(g.kacheln == 286 && g.bisZoom == 16)
        #expect(abs(g.west - 13.388) < 1e-9 && abs(g.nord - 52.532) < 1e-9)
        #expect(g.megabyte == 14)
    }

    @Test func grossesGebietBleibtUnterGrenze() throws {
        let g = try #require(OfflineGebiet(punkte: [(38.7, -9.2), (41.15, -8.6)]))
        #expect(g.kacheln == 421 && g.bisZoom == 12)
    }

    @Test func ohneOrteKeinGebiet() throws {
        let r = try Reise(id: "t", jsonText: #"{"name":"T","places":{"x":{"n":"Ohne Lage"}}}"#)
        #expect(r.offlineGebiet == nil)
    }

    @Test func laenderDerLinienkarte() throws {
        let g = try #require(OfflineGebiet(punkte: [(38.7, -9.2), (38.75, -9.1)]))
        #expect(g.schneidet([-9.6, 36.9, -6.1, 42.2]))        // Portugal
        #expect(!g.schneidet([-8.765, 35.154, 5.099, 44.149]))  // Spanien beginnt östlich
        #expect(!g.schneidet([1, 2, 3]))
    }
}
