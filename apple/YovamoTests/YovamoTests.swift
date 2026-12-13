import Testing
@testable import Yovamo

@Suite("App-Hilfen")
struct YovamoTests {
    @Test func zeitraumDeutsch() {
        let t = Zeitraum.text(start: "2026-12-10", ende: "2026-12-20")
        #expect(t != nil)
        #expect(t == "10.–20. Dez.")   // wie rangeLabel der Web-App
        #expect(Zeitraum.text(start: "2026-11-30", ende: "2026-12-02") == "30.11.–2.12.")
    }

    @Test func zeitraumUngueltig() {
        #expect(Zeitraum.text(start: "", ende: "2026-12-20") == nil)
    }

    @Test func tagesfarbenWiederholen() {
        #expect(Farbe.tag(8) == Farbe.tag(1))
    }

    @Test func nutzungsbedingungenNurMitProfilname() {
        #expect(Recht.zustimmungNoetig(profil: nil) == false)
        #expect(Recht.zustimmungNoetig(profil: ["tos": 0]) == false)
        #expect(Recht.zustimmungNoetig(profil: ["name": "Ana"]) == true)
        #expect(Recht.zustimmungNoetig(profil: ["name": "Ana", "tos": 1]) == false)
        #expect(Recht.zustimmungNoetig(profil: ["name": "Ana", "tos": 0.0]) == true)
    }

    @Test func rechtAdressen() {
        #expect(Recht.datenschutz.absoluteString.hasSuffix("recht/datenschutz.html"))
    }
}
