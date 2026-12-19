import Foundation
import Testing
@testable import YovamoKern

/// Chat › Plus › Mediathek: Fotos wählen wie WhatsApp (19.12.2026)
@Suite("Chat-Mediathek: Auswahl wie WhatsApp")
struct ChatMediathekAuswahlTests {
    @Test("Tipp wählt mit Reihenfolge, erneuter Tipp wählt ab und Nummern rücken auf")
    func reihenfolge() {
        var g: [String] = []
        g = ChatMediathekAuswahl.umschalten(g, "a")
        g = ChatMediathekAuswahl.umschalten(g, "b")
        g = ChatMediathekAuswahl.umschalten(g, "c")
        #expect(ChatMediathekAuswahl.nummer(g, "c") == 3)
        g = ChatMediathekAuswahl.umschalten(g, "a")
        #expect(g == ["b", "c"])
        #expect(ChatMediathekAuswahl.nummer(g, "c") == 2)
        #expect(ChatMediathekAuswahl.nummer(g, "a") == nil)
    }

    @Test("Höchstens ein Album, Abwählen geht auch dann")
    func grenze() {
        let voll = (1...ChatSenden.albumMax).map { "f\($0)" }
        #expect(ChatMediathekAuswahl.umschalten(voll, "neu") == voll)
        #expect(ChatMediathekAuswahl.umschalten(voll, "f1").count == ChatSenden.albumMax - 1)
    }

    @Test("Leere Bildunterschrift lässt den Text im Feld stehen")
    func unterschrift() {
        #expect(ChatMediathekAuswahl.unterschrift("  \n") == nil)
        #expect(ChatMediathekAuswahl.unterschrift(" Strand ") == "Strand")
    }
}
