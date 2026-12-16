import Foundation
import Testing
@testable import YovamoKern

struct EinheitenTests {
    @Test func meilenWieWeb() {
        // fmtDist der Web-App im Meilen-Zweig
        #expect(Einheiten.meilenText(100) == "330 ft")
        #expect(Einheiten.meilenText(1609.344 * 1.24) == "1,2 mi")
        #expect(Einheiten.meilenText(1609.344 * 35.4) == "35 mi")
        #expect(Geo.text(1931, meilen: true) == "1,2 mi")
        #expect(Geo.text(1931, meilen: false) == "1,9 km")
    }
}

@Test func bisherigeTageLaufendeReise() {
    #expect(ReiseZahlen.bisherigeTage(start: "2026-12-14", heute: "2026-12-16") == 3)
    #expect(ReiseZahlen.bisherigeTage(start: "2026-12-16", heute: "2026-12-16") == 1)
    #expect(ReiseZahlen.bisherigeTage(start: "", heute: "2026-12-16") == nil)
}
