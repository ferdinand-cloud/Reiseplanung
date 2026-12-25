import Testing
@testable import YovamoKern

@Suite("Sprachnachricht: Welle mit fester Balkenzahl")
struct ChatSprachWelleTests {
    @Test("Kurze, lange und leere Wellen ergeben immer gleich viele Balken")
    func feste() {
        #expect(ChatSprachWelle.angepasst(Array(repeating: 2, count: 18)).count == ChatSprachWelle.balken)
        #expect(ChatSprachWelle.angepasst(Array(0..<70)).count == ChatSprachWelle.balken)
        #expect(ChatSprachWelle.angepasst([]).count == ChatSprachWelle.balken)
    }

    @Test("Längere Welle behält die Spitzen, kürzere wird gestreckt")
    func werte() {
        var w = Array(repeating: 1, count: 60); w[31] = 9
        #expect(ChatSprachWelle.angepasst(w).max() == 9)
        #expect(ChatSprachWelle.angepasst([1, 5], anzahl: 4) == [1, 1, 5, 5])
    }

    @Test func tempo() {
        #expect(ChatSprachWelle.tempo(0) == 1 && ChatSprachWelle.tempo(1.5) == 1.5)
        #expect([1, 1.5, 2].map(ChatSprachWelle.naechstesTempo) == [1.5, 2, 1])
        #expect([1, 1.5, 2].map(ChatSprachWelle.tempoText) == ["1×", "1,5×", "2×"])
    }
}
