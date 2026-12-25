import Testing
import UIKit
@testable import Yovamo
import YovamoKern

/// Seiten beim ersten Öffnen schneller (Fehlerprotokoll 16.12.2026): Bilder werden im Hintergrund entpackt
/// und liegen danach sofort bereit; Vorladen findet alle Vorschaubilder einer Nachricht.
@Suite("Leistung: Vorladen und Bilder im Hintergrund")
@MainActor
struct LeistungTests {
    /// 1×1-PNG als data-URL
    static let png = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC"

    @Test func chatBildNachVorbereitenSofortDa() async {
        // jedes Mal ein anderes Bild: bei einer Wiederholung im selben Prozess läge ein festes schon im Speicher
        let farbe = UIColor(red: .random(in: 0...1), green: .random(in: 0...1), blue: .random(in: 0...1), alpha: 1)
        let bild = UIGraphicsImageRenderer(size: CGSize(width: 1, height: 1)).image { farbe.setFill(); $0.fill(CGRect(x: 0, y: 0, width: 1, height: 1)) }
        let url = "data:image/png;base64," + (bild.pngData()?.base64EncodedString() ?? "")
        #expect(ChatBilder.shared.bereit(url) == nil)
        await ChatBilder.shared.vorbereiten([url])
        #expect(ChatBilder.shared.bereit(url) != nil)
    }

    @Test func chatBildLeerBleibtLeer() async {
        await ChatBilder.shared.vorbereiten(["", "kein bild"])
        #expect(ChatBilder.shared.bereit("") == nil)
    }

    @Test func fotoLaderEntpacktBase64ImHintergrund() async {
        let b = await FotoLader.shared.bild(.daten(Self.png), kante: 48)
        #expect(b != nil)
        #expect(FotoLader.shared.sofort(.daten(Self.png), kante: 48) != nil)
    }

    @Test func bildQuellenEinerNachricht() {
        let m = ChatNachricht(id: "m1", felder: ["from": "a", "at": 1, "img": Self.png, "t": ""])
        #expect(Vorladen.bildQuellen(m) == [Self.png])
        let leer = ChatNachricht(id: "m2", felder: ["from": "a", "at": 1, "t": "Hallo"])
        #expect(Vorladen.bildQuellen(leer).isEmpty)
    }

    /// Kartenstil aus dem Gerätespeicher: Globus an, Kamera-Werte des Stils entfernt (sonst springt die Karte)
    @Test func kartenStilAufbereiten() throws {
        let roh = #"{"version":8,"center":[1,2],"zoom":3,"bearing":4,"pitch":5,"sources":{},"layers":[]}"#
        let s = try #require(KartenStil.aufbereiten(Data(roh.utf8)))
        let o = try #require(try JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any])
        #expect((o["projection"] as? [String: Any])?["type"] as? String == "globe")
        for k in ["center", "zoom", "bearing", "pitch"] { #expect(o[k] == nil) }
        #expect(KartenStil.aufbereiten(Data("kein json".utf8)) == nil)
        #expect(KartenStil.aufbereiten(Data(#"{"version":8}"#.utf8)) == nil)   // ohne Ebenen kein Stil
    }

    /// Fotos in Zielgröße entpacken (ImageIO), Seitenverhältnis bleibt, kleine Fotos bleiben unangetastet
    @Test func fotoDirektInZielgroesse() throws {
        let gross = UIGraphicsImageRenderer(size: CGSize(width: 1200, height: 800), format: {
            let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f
        }()).jpegData(withCompressionQuality: 0.8) { k in UIColor.systemBlue.setFill(); k.fill(CGRect(x: 0, y: 0, width: 1200, height: 800)) }
        let b = try #require(FotoLader.verkleinert(gross, kurzeSeitePx: 200))
        let cg = try #require(b.cgImage)
        #expect(abs(cg.height - 200) <= 1)
        #expect(abs(cg.width - 300) <= 1)
        #expect(FotoLader.verkleinert(gross, kurzeSeitePx: 1000) == nil)
    }
}
