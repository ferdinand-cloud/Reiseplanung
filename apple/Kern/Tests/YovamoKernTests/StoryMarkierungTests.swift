import Testing
@testable import YovamoKern

/// @Sticker auf dem Foto und „Personen markieren“ gehören zusammen (Ferdinand 25.12.2026)
@Suite struct StoryMarkierungTests {
    @Test func stickerStehtImMenueUndNurEinmal() {
        #expect(StoryMarkierung.alle(sticker: ["ludwig"], menue: []) == ["ludwig"])
        #expect(StoryMarkierung.alle(sticker: ["ludwig", "ludwig"], menue: ["anna", "ludwig"]) == ["ludwig", "anna"])
    }

    @Test func stickerWegOhneMenueWahlVerschwindet() {
        // Menü geöffnet und unverändert geschlossen: Ludwig bleibt nur über den Sticker markiert
        let e = StoryMarkierung.nachWahl(["ludwig"], sticker: ["ludwig"], menue: [])
        #expect(e.menue.isEmpty && e.stickerWeg.isEmpty)
        #expect(StoryMarkierung.alle(sticker: [], menue: e.menue).isEmpty)
    }

    @Test func stickerWegMitMenueWahlBleibt() {
        let e = StoryMarkierung.nachWahl(["ludwig", "anna"], sticker: ["ludwig"], menue: ["ludwig"])
        #expect(e.menue == ["ludwig", "anna"] && e.stickerWeg.isEmpty)
        #expect(StoryMarkierung.alle(sticker: [], menue: e.menue) == ["anna", "ludwig"])
    }

    @Test func abwaehlenImMenueNimmtSticker() {
        let e = StoryMarkierung.nachWahl(["anna"], sticker: ["ludwig", "anna"], menue: ["ludwig"])
        #expect(e.menue.isEmpty)
        #expect(e.stickerWeg == ["ludwig"])
    }

    @Test func grenzeVerliertKeinenSticker() {
        let menue = Set((0..<20).map { "a\($0)" })
        #expect(StoryMarkierung.alle(sticker: ["z"], menue: menue).prefix(StoryMarkierung.hoechstens).contains("z"))
    }
}
