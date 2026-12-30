import Foundation
import Testing
@testable import YovamoKern

/// Eigener Mitteilungston je Chat (chcfg.ton, 25.12.2026)
@Suite("Chat: Mitteilungston je Chat")
struct ChatTonTests {
    @Test func tonAusEinstellung() {
        #expect(ChatEinstellung(felder: ["ton": "wal"]).ton == "wal")
        #expect(ChatEinstellung(felder: [:]).ton == "")
        let alt = ChatEinstellung()
        #expect(ChatEinstellung.zusammen(neu: ChatEinstellung(felder: ["ton": "biber"]), alt: alt).ton == "biber")
    }
}
