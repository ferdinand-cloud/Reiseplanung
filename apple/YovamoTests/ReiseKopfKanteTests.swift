import Testing
import Foundation
@testable import Yovamo

/// Reiseseite: Solange das randlose Titelbild unter dem Kopf liegt, bleibt Apples Scroll-Kante oben aus
/// (sonst heller, hart abgesetzter Streifen über Statusleiste und Knöpfen, Ferdinand 20.12.2026, IMG_3599).
@Suite("Reiseseite: keine Kante über dem Titelbild")
struct ReiseKopfKanteTests {
    @Test func kanteAusSolangeBildUnterKopf() {
        #expect(TitelBild.unterKopf(versatz: 0))
        #expect(TitelBild.unterKopf(versatz: -80))   // Herunterziehen (Bild dehnt sich)
        #expect(TitelBild.unterKopf(versatz: 100))
    }

    @Test func kanteAnWennBildDurch() {
        #expect(!TitelBild.unterKopf(versatz: TitelBild.hoeheRandlos - TitelBild.kopfHoehe))
        #expect(!TitelBild.unterKopf(versatz: 400))
    }

    @Test func reiseSeiteSchaltetKante() throws {
        let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yovamo/Reisen/ReiseSeite.swift")
        let text = try String(contentsOf: datei, encoding: .utf8)
        #expect(text.contains(".scrollEdgeEffectHidden(bildUnterKopf, for: .top)"))
    }
}
