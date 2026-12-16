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
