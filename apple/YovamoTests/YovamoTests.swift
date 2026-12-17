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

    /// Ohne Netz Hinweis statt Karte, außer eine Offline-Karte der Reise ist fertig geladen (Haupt/Netz.swift, 17.12.2026)
    @Test func karteOhneNetz() {
        #expect(Netz.karteGesperrt(online: false, offlineKarteFertig: false))
        #expect(!Netz.karteGesperrt(online: false, offlineKarteFertig: true))
        #expect(!Netz.karteGesperrt(online: true, offlineKarteFertig: false))
    }

    @Test func rechtAdressen() {
        #expect(Recht.datenschutz.absoluteString.hasSuffix("recht/datenschutz.html"))
    }
}
