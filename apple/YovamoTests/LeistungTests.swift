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
        let url = String(Self.png.dropFirst("data:image/png;base64,".count))   // reines Base64, eigener Schlüssel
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
}
