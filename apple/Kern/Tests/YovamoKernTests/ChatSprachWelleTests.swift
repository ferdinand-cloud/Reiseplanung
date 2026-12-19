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
}
