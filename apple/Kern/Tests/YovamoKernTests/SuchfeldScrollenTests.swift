import Foundation
import Testing
@testable import YovamoKern

/// Suchfeld der Suchseite: fest oben, beim Runterscrollen weg, beim Hochscrollen wieder da (Ferdinand 20.12.2026)
@Suite("Suche: Suchfeld beim Scrollen")
struct SuchfeldScrollenTests {
    private func lauf(_ lagen: [Double], ende: Double = 2000, fokus: Bool = false) -> SuchfeldScrollen {
        var s = SuchfeldScrollen()
        for y in lagen { s.lage(y, ende: ende, feldHoehe: 60, fokus: fokus) }
        return s
    }

    @Test func obenUndBeimUeberziehenImmerSichtbar() {
        #expect(lauf([0, -40, -120, -10, 0]).sichtbar)
        #expect(lauf([0, 30, 59]).sichtbar)
        // nach dem Verschwinden: zurück nach ganz oben → wieder da
        #expect(lauf([0, 100, 300, 40]).sichtbar)
    }

    @Test func runterscrollenBlendetAus() {
        #expect(!lauf([0, 80, 120, 200]).sichtbar)
    }

    @Test func hochscrollenZeigtSofortWieder() {
        // weit unten, wenig nach oben (mehr als die Schwelle) genügt
        #expect(lauf([0, 400, 900, 1200, 1185]).sichtbar)
        // Zittern unter der Schwelle ändert nichts
        #expect(!lauf([0, 400, 900, 1200, 1195]).sichtbar)
        // danach wieder nach unten → wieder weg
        #expect(!lauf([0, 400, 900, 1200, 1180, 1200, 1250]).sichtbar)
    }

    @Test func zurueckfedernAmEndeZaehltNichtAlsHoch() {
        // Ende bei 1000: überzogen bis 1080, federt zurück auf 1000 → bleibt weg
        #expect(!lauf([0, 400, 900, 1000, 1080, 1040, 1000], ende: 1000).sichtbar)
    }

    @Test func mitTastaturBleibtEsStehen() {
        #expect(lauf([0, 400, 900], fokus: true).sichtbar)
    }
}
