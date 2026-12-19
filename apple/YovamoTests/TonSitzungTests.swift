import Testing
import Foundation
@testable import Yovamo

/// Xcode „AVAudioSession Hang Risk“ (Ferdinand 19.12.2026): Sitzungs-Aufrufe laufen nie auf dem Hauptthread
/// und behalten ihre Reihenfolge (Beenden nach Aktivieren).
@Suite("Audio-Sitzung nicht auf dem Hauptthread")
struct TonSitzungTests {
    @MainActor @Test func laeuftNichtAufDemHauptthread() async throws {
        #expect(Thread.isMainThread)
        let haupt = try await TonSitzung.ausfuehren { Thread.isMainThread }
        #expect(haupt == false)
    }

    @Test func reihenfolgeBleibt() async throws {
        nonisolated final class Liste: @unchecked Sendable { var w: [Int] = []; let l = NSLock()
            func dazu(_ i: Int) { l.lock(); w.append(i); l.unlock() } }
        let liste = Liste()
        for i in 0..<20 { TonSitzung.schlange.async { liste.dazu(i) } }
        try await TonSitzung.ausfuehren { liste.dazu(99) }
        #expect(liste.w == Array(0..<20) + [99])
    }

    @Test func fehlerKommtZurueck() async {
        nonisolated struct Kaputt: Error {}
        await #expect(throws: Kaputt.self) { try await TonSitzung.ausfuehren { throw Kaputt() } }
    }

    /// Quelltext-Wache: AVAudioSession wird nur noch in TonSitzung.swift aufgerufen
    @Test func nurUeberTonSitzung() throws {
        let wurzel = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Yovamo")
        guard let e = FileManager.default.enumerator(at: wurzel, includingPropertiesForKeys: nil) else { return }
        var treffer: [String] = []
        for case let u as URL in e where u.pathExtension == "swift" && u.lastPathComponent != "TonSitzung.swift" {
            let t = (try? String(contentsOf: u, encoding: .utf8)) ?? ""
            if t.contains("AVAudioSession.sharedInstance()") { treffer.append(u.lastPathComponent) }
        }
        #expect(treffer.isEmpty, "AVAudioSession direkt aufgerufen in: \(treffer)")
    }
}
