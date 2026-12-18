import Foundation
import Testing
@testable import YovamoKern

@Suite("Blurhash für Chat-Fotos (Speicherkonzept 17.12.2026)")
struct BlurhashTests {
    @Test func einfarbigRot() throws {
        let w = 8, h = 6
        var px: [UInt8] = []
        for _ in 0..<(w * h) { px += [255, 0, 0, 255] }
        let hash = try #require(Blurhash.kodieren(rgba: px, breite: w, hoehe: h))
        #expect(hash.count == 28)   // 1 + 1 + 4 + 2 · 11
        let f = try #require(Blurhash.mittelfarbe(hash))
        #expect(f.0 == 255 && f.1 == 0 && f.2 == 0)
    }

    @Test func verlaufHatWechselanteile() throws {
        let w = 16, h = 4
        var px: [UInt8] = []
        for _ in 0..<h { for x in 0..<w { let v = UInt8(x * 255 / (w - 1)); px += [v, v, v, 255] } }
        let hash = try #require(Blurhash.kodieren(rgba: px, breite: w, hoehe: h))
        #expect(hash.count == 28)
        #expect(Array(hash)[1] != "0")   // Wechselanteile vorhanden
    }

    @Test func base83() {
        #expect(Blurhash.kodiere83(0, laenge: 1) == "0")
        #expect(Blurhash.kodiere83(82, laenge: 1) == "~")
        #expect(Blurhash.kodiere83(83, laenge: 2) == "10")
    }

    @Test func ungueltig() {
        #expect(Blurhash.kodieren(rgba: [], breite: 0, hoehe: 0) == nil)
    }
}
