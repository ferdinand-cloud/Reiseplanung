import Testing
import Foundation
import YovamoKern
@testable import Yovamo

/// Fehler-Rundgang 21.12.2026: Darstellung auf kleinen iPhones und lange Wege
@Suite("Rundgang 21.12.: Trennen, Dauer")
struct RundgangTests {
    @Test func platzhalterNamenAnDerWortfugeGetrennt() {
        #expect(PlatzhalterNeuBlatt.getrennt("Mittagessen") == "Mittag-\nessen")
        #expect(PlatzhalterNeuBlatt.getrennt("Abendessen") == "Abend-\nessen")
        #expect(PlatzhalterNeuBlatt.getrennt("Abendprogramm") == "Abend-\nprogramm")
        #expect(PlatzhalterNeuBlatt.getrennt("Frühstück") == "Früh-\nstück")
        #expect(PlatzhalterNeuBlatt.getrennt("Kaffee") == "Kaffee")
    }

    @Test func langeEtappenInStundenUndMinuten() {
        #expect(Navigation.dauer(12 * 60) == "12 Min.")
        #expect(Navigation.dauer(343 * 60) == "5 Std. 43 Min.")
        #expect(Navigation.dauer(120 * 60) == "2 Std.")
    }
}
