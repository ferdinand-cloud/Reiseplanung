import Testing
import Foundation
@testable import Yovamo

/// Chat-Fotos auf dem Gerät (Ferdinand 17.12.2026): ablegen, wieder lesen, über der Grenze die ältesten zuerst löschen.
@Suite("Chat: Fotos auf dem Gerät", .serialized)
struct ChatFotoAblageTests {
    @Test func ablegenUndLesen() {
        ChatFotoAblage.leeren()
        ChatFotoAblage.ablegen(cid: "u1_u2", foto: "al_a", Data(repeating: 7, count: 1000))
        #expect(ChatFotoAblage.lesen(cid: "u1_u2", foto: "al_a")?.count == 1000)
        #expect(ChatFotoAblage.lesen(cid: "u1_u2", foto: "gibt-es-nicht") == nil)
        #expect(ChatFotoAblage.groesse() > 0)
        ChatFotoAblage.leeren()
        #expect(ChatFotoAblage.groesse() == 0)
    }

    @Test func aeltesteZuerstWeg() throws {
        ChatFotoAblage.leeren()
        let fm = FileManager.default
        for (i, n) in ["alt", "mittel", "neu"].enumerated() {
            try Data(repeating: 1, count: 100_000).write(to: ChatFotoAblage.datei(cid: "c", foto: n))
            try fm.setAttributes([.modificationDate: Date(timeIntervalSinceNow: Double(i - 10) * 60)],
                                 ofItemAtPath: ChatFotoAblage.datei(cid: "c", foto: n).path)
        }
        // „alt“ eben angesehen → zählt jetzt als neuestes
        _ = ChatFotoAblage.lesen(cid: "c", foto: "alt")
        ChatFotoAblage.aufraeumen(grenze: 250_000, ziel: 220_000)
        #expect(fm.fileExists(atPath: ChatFotoAblage.datei(cid: "c", foto: "alt").path))
        #expect(!fm.fileExists(atPath: ChatFotoAblage.datei(cid: "c", foto: "mittel").path))
        #expect(fm.fileExists(atPath: ChatFotoAblage.datei(cid: "c", foto: "neu").path))
        ChatFotoAblage.leeren()
    }
}
