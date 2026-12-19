import Foundation
import Testing
@testable import YovamoKern

@Suite("Reisefotos später hochladen (Speicherkonzept 17.12.2026)")
struct HochladenRegelTests {
    @Test func wlanSofort() {
        #expect(HochladenRegel.entscheiden(.init(netz: .wlan), mobil: .offen) == .jetzt)
        #expect(HochladenRegel.entscheiden(.init(netz: .wlan), mobil: .nurWlan) == .jetzt)
    }

    @Test func mobilNachAntwort() {
        #expect(HochladenRegel.entscheiden(.init(netz: .mobil), mobil: .offen) == .fragen)
        #expect(HochladenRegel.entscheiden(.init(netz: .mobil), mobil: .erlaubt) == .jetzt)
        #expect(HochladenRegel.entscheiden(.init(netz: .mobil), mobil: .nurWlan) == .warten(.wlan))
    }

    @Test func pausen() {
        #expect(HochladenRegel.entscheiden(.init(netz: .wlan, stromsparen: true), mobil: .erlaubt) == .warten(.stromsparen))
        #expect(HochladenRegel.entscheiden(.init(netz: .wlan, wenigDaten: true), mobil: .erlaubt) == .warten(.wenigDaten))
        #expect(HochladenRegel.entscheiden(.init(netz: .keins), mobil: .erlaubt) == .warten(.keinNetz))
    }

    @Test func vonHandUebergehtAllesAusserKeinNetz() {
        #expect(HochladenRegel.entscheiden(.init(netz: .mobil, wenigDaten: true, stromsparen: true), mobil: .nurWlan, vonHand: true) == .jetzt)
        #expect(HochladenRegel.entscheiden(.init(netz: .keins), mobil: .erlaubt, vonHand: true) == .warten(.keinNetz))
    }

    @Test func hinweisText() {
        #expect(HochladenRegel.hinweis(anzahl: 1, grund: .wlan) == "1 Foto wartet auf WLAN")
        #expect(HochladenRegel.hinweis(anzahl: 3, grund: .wlan) == "3 Fotos warten auf WLAN")
        #expect(HochladenRegel.hinweis(anzahl: 2, grund: .stromsparen) == "2 Fotos pausiert (Stromsparmodus)")
    }
}
