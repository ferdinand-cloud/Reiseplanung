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

    /// Herunterziehen dehnt das Titelbild; die Abdunkelung muss mitgedehnt werden, sonst zieht ihre Oberkante eine
    /// waagerechte Kante durchs Foto (Ferdinand 21.12.2026, New York)
    @Test func verlaufDehntSichMitDemBild() throws {
        let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yovamo/Reisen/ReiseSeite.swift")
        let text = try String(contentsOf: datei, encoding: .utf8)
        let titel = try #require(text.range(of: "struct TitelBild"))
        let rest = text[titel.lowerBound...]
        let verlauf = try #require(rest.range(of: ".overlay { verlauf }"))
        let dehnen = try #require(rest.range(of: ".visualEffect"))
        #expect(verlauf.lowerBound < dehnen.lowerBound, "Verlauf muss vor .visualEffect am Bild hängen")
        #expect(rest.components(separatedBy: "LinearGradient(stops: Self.verlaufRandlos").count == 2, "Verlauf nur einmal")
        #expect(TitelBild.verlaufRandlos.count == 4)
    }
}
