import Testing
@testable import YovamoKern

struct EmojiKatalogTests {
    @Test func kategorien() {
        let k = EmojiKatalog.kategorien
        #expect(k.count == 8)
        #expect(k.allSatisfy { !$0.emojis.isEmpty })
        #expect(k[0].emojis.contains("😀"))
        // keine Doppelten über alle Kategorien, keine Hautfarben-Bausteine
        let alle = k.flatMap(\.emojis)
        #expect(Set(alle).count == alle.count)
        #expect(!alle.contains("🏻"))
        #expect(k.last?.emojis.contains("🇩🇪") == true)
    }

    @Test func suche() {
        #expect(EmojiKatalog.suchen("herz").contains("❤️"))
        #expect(EmojiKatalog.suchen("Daumen").contains("👍"))
        #expect(EmojiKatalog.suchen("rocket").contains("🚀"))
        #expect(EmojiKatalog.suchen("  ").isEmpty)
    }
}
