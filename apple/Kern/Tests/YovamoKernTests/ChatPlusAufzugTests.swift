import Foundation
import Testing
@testable import YovamoKern

/// Chat › Plus: Fotos hochwischen wie WhatsApp (19.12.2026)
@Suite("Chat-Plus: Fotos hochwischen wie WhatsApp")
struct ChatPlusAufzugTests {
    @Test("Fortschritt folgt der Höhe und bleibt zwischen 0 und 1")
    func fortschritt() {
        #expect(ChatPlusAufzug.fortschritt(hoehe: 400, halb: 400, hoch: 800) == 0)
        #expect(ChatPlusAufzug.fortschritt(hoehe: 600, halb: 400, hoch: 800) == 0.5)
        #expect(ChatPlusAufzug.fortschritt(hoehe: 900, halb: 400, hoch: 800) == 1)
        #expect(ChatPlusAufzug.fortschritt(hoehe: 300, halb: 400, hoch: 800) == 0)
        #expect(ChatPlusAufzug.fortschritt(hoehe: 399, halb: 400, hoch: 400) == 0)
    }

    @Test("Raster: halbhoch unter den Kacheln, hoch unter dem Kopf")
    func raster() {
        #expect(ChatPlusAufzug.rasterOben(0, kachelnUnten: 210, kopf: 70) == 210)
        #expect(ChatPlusAufzug.rasterOben(1, kachelnUnten: 210, kopf: 70) == 70)
        #expect(ChatPlusAufzug.rasterOben(0.5, kachelnUnten: 210, kopf: 70) == 140)
    }

    @Test("Raster steigt schneller als die Oberkante des Bereichs")
    func schneller() {
        // iPhone 17: halbhoch ≈ 430, hoch ≈ 800, Kacheln bis 210, Kopf 70
        let t = ChatPlusAufzug.rasterTempo(halb: 430, hoch: 800, kachelnUnten: 210, kopf: 70)
        #expect(t > 1.3)
        // auf dem Bildschirm: Oberkante + Rasteroberkante im Bereich
        let bildschirm = { (p: Double) in -(430 + 370 * p) + ChatPlusAufzug.rasterOben(p, kachelnUnten: 210, kopf: 70) }
        #expect(bildschirm(0) - bildschirm(1) > 370)
    }

    @Test("Kopf erst in der Restlücke, ganz da vor dem Ende; Kacheln treten vorher zurück")
    func kopf() {
        #expect(ChatPlusAufzug.kopfDeckkraft(0) == 0)
        #expect(ChatPlusAufzug.kopfDeckkraft(0.5) == 0)
        #expect(ChatPlusAufzug.kopfDeckkraft(0.95) == 1)
        #expect(ChatPlusAufzug.kachelDeckkraft(0) == 1)
        #expect(ChatPlusAufzug.kachelDeckkraft(0.7) == 0)
        // Kacheln sind weg, bevor der Kopf voll da ist (nie beides übereinander)
        for p in stride(from: 0.0, through: 1.0, by: 0.05) {
            #expect(ChatPlusAufzug.kachelDeckkraft(p) == 0 || ChatPlusAufzug.kopfDeckkraft(p) < 0.5)
        }
    }

    @Test("Fingerzug gleitet direkt, Sprung mit Feder")
    func sprung() {
        #expect(!ChatPlusAufzug.istSprung(0.40, 0.43))
        #expect(ChatPlusAufzug.istSprung(0, 1))
    }
}
