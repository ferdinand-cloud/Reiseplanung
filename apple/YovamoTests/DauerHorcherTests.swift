import Foundation
import Testing
import FirebaseFirestore
@testable import Yovamo

/// Ein Firestore-Horcher ist nach einem Fehler tot; `DauerHorcher` meldet ihn neu an, bis er beendet wird.
@Suite("Horcher melden sich nach einem Fehler neu an")
@MainActor struct DauerHorcherTests {
    private final class Falsch: NSObject, ListenerRegistration {
        nonisolated(unsafe) var beendet = 0
        nonisolated func remove() { beendet += 1 }
    }
    private final class Zaehler { nonisolated(unsafe) var n = 0 }

    private func warten(_ bis: () -> Bool) async throws {
        for _ in 0..<100 where !bis() { try await Task.sleep(for: .milliseconds(20)) }
    }

    @Test func wartezeitWaechst() {
        #expect((1...5).map(DauerHorcher.wartezeit) == [15, 45, 135, 300, 300])
    }

    @Test func nachFehlerNeuHoechstensFuenfmal() async throws {
        let z = Zaehler(), f = Falsch()
        let h = DauerHorcher(pause: { _ in 0 }) { _ in z.n += 1; return f }
        #expect(z.n == 1)
        for i in 1...5 {
            h.gemeldet(fehler: true, vomServer: false)
            try await warten { z.n == i + 1 }
            #expect(z.n == i + 1)
        }
        h.gemeldet(fehler: true, vomServer: false)
        try await Task.sleep(for: .milliseconds(100))
        #expect(z.n == 6)
        h.remove()
    }

    @Test func serverStandSetztZurueckUndEndeGilt() async throws {
        let z = Zaehler(), f = Falsch()
        let h = DauerHorcher(pause: { _ in 0 }) { _ in z.n += 1; return f }
        for i in 1...8 {
            h.gemeldet(fehler: true, vomServer: false)
            try await warten { z.n == i + 1 }
            h.gemeldet(fehler: false, vomServer: true)
        }
        #expect(z.n == 9)
        h.gemeldet(fehler: true, vomServer: false)
        h.remove()   // beendet, während die neue Anmeldung aussteht
        try await Task.sleep(for: .milliseconds(100))
        #expect(z.n == 9)
    }

    @Test func beendenReichtDurch() {
        let f = Falsch()
        let h = DauerHorcher { _ in f }
        h.remove(); h.remove()
        #expect(f.beendet == 1)
    }
}
