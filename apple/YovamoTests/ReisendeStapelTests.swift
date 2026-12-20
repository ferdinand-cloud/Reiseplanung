import Testing
import Foundation
@testable import Yovamo

/// Reiseseite: Reisende als Gesichter-Stapel (Entwurf A, Ferdinand 20.12.2026) – gleiche Regel wie Web `rspFaces`
@Suite("Reiseseite: Gesichter-Stapel der Reisenden")
struct ReisendeStapelTests {
    @Test func zuZweitBisZuViertAlleGesichter() {
        #expect(ReisendeStapel.teile(ich: "ich", mitreisende: ["a"]) == .init(gezeigt: ["ich", "a"], mehr: 0))
        #expect(ReisendeStapel.teile(ich: "ich", mitreisende: ["a", "b", "c"]) == .init(gezeigt: ["ich", "a", "b", "c"], mehr: 0))
    }

    @Test func abFuenfDuUndDreiPlusRest() {
        #expect(ReisendeStapel.teile(ich: "ich", mitreisende: ["a", "b", "c", "d"]) == .init(gezeigt: ["ich", "a", "b", "c"], mehr: 1))
        #expect(ReisendeStapel.teile(ich: "ich", mitreisende: ["a", "b", "c", "d", "e", "f"]).mehr == 3)
    }

    @Test func eigenesBildZuerst() {
        #expect(ReisendeStapel.teile(ich: "ich", mitreisende: ["a", "b"]).gezeigt.first == "ich")
    }

    @Test func reiseSeiteNutztStapel() throws {
        let datei = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Yovamo/Reisen/ReiseSeite.swift")
        let text = try String(contentsOf: datei, encoding: .utf8)
        #expect(text.contains("ReisendeStapel(ich: ich, mitreisende: mitreisende)"))
    }
}
