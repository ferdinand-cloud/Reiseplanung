import Testing
@testable import YovamoKern

@Suite("Chat-Fotos ohne Rahmen wie WhatsApp")
struct ChatFotoRahmenTests {
    @Test("Nur Foto ohne Blase, mit Text bündig, mit Zitat/Sprache Rand")
    func arten() {
        #expect(ChatFotoRahmen.art(fotos: true, zitat: false, sprache: false, text: false) == .nurFoto)
        #expect(ChatFotoRahmen.art(fotos: true, zitat: false, sprache: false, text: true) == .buendig)
        #expect(ChatFotoRahmen.art(fotos: true, zitat: true, sprache: false, text: true) == .mitRand)
        #expect(ChatFotoRahmen.art(fotos: true, zitat: false, sprache: true, text: false) == .mitRand)
        #expect(ChatFotoRahmen.art(fotos: false, zitat: true, sprache: false, text: true) == .ohneFoto)
        #expect(ChatFotoRahmen.art(fotos: false, zitat: false, sprache: false, text: true) == .ohneFoto)
    }
}
