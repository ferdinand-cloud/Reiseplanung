import Testing
@testable import Yovamo

@Suite("App-Hilfen")
struct YovamoTests {
    @Test func zeitraumDeutsch() {
        let t = Zeitraum.text(start: "2026-12-10", ende: "2026-12-20")
        #expect(t != nil)
        #expect(t?.contains("Dez") == true)
    }

    @Test func zeitraumUngueltig() {
        #expect(Zeitraum.text(start: "", ende: "2026-12-20") == nil)
    }

    @Test func tagesfarbenWiederholen() {
        #expect(Farbe.tag(8) == Farbe.tag(1))
    }
}
