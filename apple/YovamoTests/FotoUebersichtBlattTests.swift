import Testing
import SwiftUI
import UIKit
import YovamoKern
@testable import Yovamo

/// Reiseseite › Fotos: Fotoübersicht als Bereich von unten (Entwurf C „Erinnerungen“, Ferdinand 21.12.2026, IMG_3613).
@Suite("Fotoübersicht der Reise")
@MainActor
struct FotoUebersichtBlattTests {
    private func quelle(_ pfad: String) throws -> String {
        let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent(pfad)
        return try String(contentsOf: datei, encoding: .utf8)
    }

    /// Zeile „Fotos“ und Kachel „+n“ öffnen die Übersicht, nicht mehr direkt das erste Foto
    @Test func reiseSeiteOeffnetDieUebersicht() throws {
        let text = try quelle("Yovamo/Reisen/ReiseSeite.swift")
        #expect(text.contains("Button { fotoUebersicht = true } label:"))
        #expect(text.contains("mehr: { fotoUebersicht = true }"))
        #expect(text.contains(".sheet(isPresented: $fotoUebersicht)"))
        #expect(!text.contains("Button { galerie = GalerieAuswahl(fotos: fotos, start: fotos[0]) }"))
    }

    /// Bereich von unten mit einer festen Höhe, Raster darüber ebenso
    @Test func bereichVonUntenFastVollbild() throws {
        let text = try quelle("Yovamo/Fotos/FotoUebersichtBlatt.swift")
        #expect(text.components(separatedBy: ".bereich(nurHoch: true)").count == 3)
        #expect(text.contains("BereichKopf(titel: \"Fotos\""))
        #expect(text.contains("HauptAktion(titel: nachgetragen ? \"Fotos zuordnen\" : \"Fotos hinzufügen\""))
    }

    @Test func tagBeschriftung() throws {
        let t = try #require(try Reise(id: "t", jsonText: #"{"start":"2026-10-21","end":"2026-10-21"}"#).tage.first)
        #expect(FotoUebersichtBlatt.tagKurz(t) == "Mi 21.")
        #expect(FotoUebersichtBlatt.tagLang(t) == "Mi 21. Okt.")
    }

    /// Raster passt in jede iPhone-Breite (nichts schiebt die Seite seitlich, FALLEN 11)
    @Test(arguments: [311.0, 343.0, 408.0])
    func rasterPasstInDieBreite(platz: Double) {
        let raster = FotoRaster(reise: "r", fotos: (0..<9).map { "f\($0)" }, spalten: 4)
        let g = UIHostingController(rootView: raster).sizeThatFits(in: CGSize(width: platz, height: 2000))
        #expect(g.width <= platz + 0.5)
    }
}
