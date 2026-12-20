import Testing
import Foundation
@testable import Yovamo
import YovamoKern

/// Halten-Menü (Ferdinand 20.12.2026): fixierte Kreise und Chat-Zeilen nutzen dieselbe Liste – „Zu Favoriten“ zuerst, Löschen zuletzt.
@Suite("Chat: Halten-Menü gleich für Zeilen und fixierte Kreise")
@MainActor
struct ChatHaltenMenueTests {
    @Test func gleicheListeMitFavorit() {
        let m = ChatModell()
        let c = Chat(id: "a_b", felder: ["members": ["a", "b"]], ich: "a")
        let p = m.haltenPunkte(c) {}
        #expect(p.first?.titel == "Zu Favoriten")
        #expect(p.map(\.titel).contains("Fixieren"))
        #expect(p.last?.titel == "Chat löschen" && p.last?.loeschen == true)
        #expect(p.filter(\.loeschen).count == 1)
    }

    /// Quelltext-Wache: FixierteReihe baut ihr Menü nur aus haltenPunkte (kein eigenes zweites Menü mehr)
    @Test func fixierteReiheNutztGemeinsameListe() throws {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yovamo/Chat/FixierteReihe.swift")
        guard let s = try? String(contentsOf: url, encoding: .utf8) else { return }
        #expect(s.contains("haltenPunkte("))
        #expect(!s.contains("UIAction(title: \"Lösen\""))
    }
}
