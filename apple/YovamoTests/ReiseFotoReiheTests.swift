import Testing
import SwiftUI
import UIKit
@testable import Yovamo

/// Reiseseite › Erinnerungen: Die Fotoreihe (4 Fotos + „+n“) darf nie breiter sein als der Platz – sonst wird die ganze
/// Seite breiter als das iPhone und rutscht seitlich (Titel, Tage-Reihe, Personen abgeschnitten, IMG_3603 20.12.2026).
@Suite("Reiseseite: Fotoreihe passt in die Breite")
@MainActor
struct ReiseFotoReiheTests {
    private func breite(_ fotos: Int, platz: CGFloat) -> CGFloat {
        let reihe = FotoVorschauReihe(reise: "r", fotos: (0..<fotos).map { "f\($0)" })
        return UIHostingController(rootView: reihe).sizeThatFits(in: CGSize(width: platz, height: 400)).width
    }

    /// iPhone SE (375) bis Pro Max (440): Seite − 2 × 16 Rand − 2 × 16 Insel-Innenrand
    @Test(arguments: [311.0, 338.0, 344.0, 376.0])
    func passtInDieBreite(platz: Double) {
        #expect(breite(12, platz: platz) <= platz + 0.5)
        #expect(breite(5, platz: platz) <= platz + 0.5)
    }

    @Test func kachelnHoechstens72() {
        // viel Platz: Kacheln bleiben 72 pt, Reihe linksbündig
        let g = UIHostingController(rootView: FotoVorschauReihe(reise: "r", fotos: ["a", "b"]))
            .sizeThatFits(in: CGSize(width: 1000, height: 400))
        #expect(g.height <= FotoVorschauReihe.kante + 0.5)
    }

    @Test func reiseSeiteNutztReihe() throws {
        let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yovamo/Reisen/ReiseSeite.swift")
        let text = try String(contentsOf: datei, encoding: .utf8)
        #expect(text.contains("FotoVorschauReihe(reise: reise.id, fotos: fotos)"))
        #expect(!text.contains("FotoKachel(reise: reise.id, foto: f, kante: 72)"))
    }
}
