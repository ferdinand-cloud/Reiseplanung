import Testing
import Foundation
import UIKit
import YovamoKern
@testable import Yovamo

/// Story teilen (Ferdinand 25.12.2026): sofort sichtbar, klarer Zustand, nie doppelt, geht nicht verloren
@Suite("Story hochladen", .serialized)
struct StoryHochladenTests {
    /// zählt Versuche; die ersten `fehler` scheitern
    private actor Server {
        var versuche: [String] = []
        let fehler: Int
        init(fehler: Int = 0) { self.fehler = fehler }
        func annehmen(_ id: String) throws {
            versuche.append(id)
            if versuche.count <= fehler { throw URLError(.networkConnectionLost) }
        }
    }

    private static let jpeg: Data = UIGraphicsImageRenderer(size: CGSize(width: 8, height: 8)).jpegData(withCompressionQuality: 0.8) { c in
        UIColor.gray.setFill()
        c.fill(CGRect(x: 0, y: 0, width: 8, height: 8))
    }

    private func ordner() -> URL { FileManager.default.temporaryDirectory.appendingPathComponent("story-test-\(UUID().uuidString)", isDirectory: true) }

    private func auftrag() -> StoryAuftrag { StoryAuftrag(ich: "u_ich", um: Date().timeIntervalSince1970 * 1000) }

    private func warten(_ was: () -> Bool) async {
        for _ in 0..<200 where !was() { try? await Task.sleep(for: .milliseconds(20)) }
    }

    @Test func sofortSichtbarUndDoppeltippEinmal() async {
        let s = Server()
        let h = StoryHochladen(ordner: ordner(), weg: { a, _, f in f(0.5); try await Task.sleep(for: .milliseconds(80)); try await s.annehmen(a.id) })
        let a = auftrag()
        #expect(h.teilen(a, jpeg: Self.jpeg, melden: true))
        #expect(h.teilen(a, jpeg: Self.jpeg, melden: true))
        #expect(h.eintraege("u_ich").map(\.id) == [a.id])
        #expect(h.eintraege("u_andere").isEmpty)
        #expect(h.liste[a.id]?.zustand == .laeuft)
        await warten { h.liste[a.id]?.zustand == .fertig }
        #expect(h.liste[a.id]?.zustand == .fertig)
        #expect(h.meldung?.text == "Story geteilt")
        #expect(await s.versuche == [a.id])
    }

    @Test func fehlerBleibtUndErneutNutztDieselbeKennung() async {
        let s = Server(fehler: 1)
        let o = ordner()
        let h = StoryHochladen(ordner: o, weg: { a, _, _ in try await s.annehmen(a.id) })
        let a = auftrag()
        _ = h.teilen(a, jpeg: Self.jpeg, melden: false)
        await warten { h.liste[a.id]?.zustand != .laeuft }
        #expect(h.liste[a.id]?.zustand == .fehler)
        // App-Neustart: Story ist noch da
        let neu = StoryHochladen(ordner: o, weg: { a, _, _ in try await s.annehmen(a.id) })
        #expect(neu.eintraege("u_ich").map(\.id) == [a.id])
        neu.losschicken(a.id, vonHand: true)
        await warten { neu.liste[a.id]?.zustand == .fertig }
        #expect(neu.liste[a.id]?.zustand == .fertig)
        #expect(await s.versuche == [a.id, a.id])
        #expect(StoryHochladen(ordner: o, weg: { _, _, _ in }).liste.auftraege.isEmpty)
    }

    /// App endet mitten im Versuch: im Vordergrund (Absturz) nur noch von Hand, im Hintergrund (iOS beendet sie) von selbst weiter
    @Test func absturzStartetNichtVonSelbst() async {
        let s = Server()
        let o = ordner()
        let h = StoryHochladen(ordner: o, weg: { _, _, _ in try await Task.sleep(for: .seconds(3)) })
        let a = auftrag()
        _ = h.teilen(a, jpeg: Self.jpeg, melden: false)
        func neustart() -> StoryHochladen { StoryHochladen(ordner: o, weg: { a, _, _ in try await s.annehmen(a.id) }) }
        let jetzt = Date().timeIntervalSince1970 * 1000
        #expect(neustart().liste[a.id]?.zustand == .unterbrochen)
        #expect(neustart().liste.vonSelbst(ich: "u_ich", jetzt: jetzt).isEmpty)
        h.hintergrund(true)
        #expect(neustart().liste.vonSelbst(ich: "u_ich", jetzt: jetzt) == [a.id])
        h.hintergrund(false)
        let neu = neustart()
        #expect(neu.liste[a.id]?.zustand == .unterbrochen)
        #expect(neu.eintraege("u_ich").map(\.id) == [a.id])
        neu.losschicken(a.id, vonHand: true)
        await warten { neu.liste[a.id]?.zustand == .fertig }
        #expect(neu.liste[a.id]?.zustand == .fertig)
        #expect(await s.versuche == [a.id])
    }

    /// Hängt der Weg, steht nach der Geduld „Nicht geteilt“; kommt er doch noch an, gilt die Story als geteilt
    @Test func haengenderVersuch() async {
        let h = StoryHochladen(ordner: nil, weg: { _, _, _ in try await Task.sleep(for: .milliseconds(1200)) })
        h.geduld = 0.2
        let a = auftrag()
        _ = h.teilen(a, jpeg: Self.jpeg, melden: false)
        await warten { h.liste[a.id]?.zustand == .fehler }
        #expect(h.liste[a.id]?.zustand == .fehler)
        await warten { h.liste[a.id]?.zustand == .fertig }
        #expect(h.liste[a.id]?.zustand == .fertig)
    }

    @Test func verwerfen() async {
        let h = StoryHochladen(ordner: nil, weg: { _, _, _ in throw URLError(.timedOut) })
        let a = auftrag()
        _ = h.teilen(a, jpeg: Self.jpeg, melden: false)
        await warten { h.liste[a.id]?.zustand == .fehler }
        #expect(h.verwerfen(a.id))
        #expect(h.eintraege("u_ich").isEmpty)
        #expect(!h.verwerfen(a.id))
    }

    /// Felder wie Web `stPost` (docs/DATENMODELL.md)
    @Test func felder() {
        var a = auftrag()
        a.stufe = "g"; a.an = ["x"]; a.markiert = ["y"]; a.teilbar = false; a.engeFreunde = true
        a.ort = .init(name: "Brooklyn Bridge", kategorie: "sight", breite: 40.7, laenge: -73.9, adresse: "")
        let d = StorySenden.felder(a, exp: a.ablauf)
        #expect(d["by"] as? String == "u_ich")
        #expect(d["st"] as? Int == 1)
        #expect(d["to"] as? [String] == ["x"])
        #expect(d["tg"] as? [String] == ["y"])
        #expect(d["fw"] as? Bool == false)
        #expect(d["cf"] as? Bool == true)
        #expect((d["pl"] as? [String: Any])?["n"] as? String == "Brooklyn Bridge")
        #expect(d["rp"] == nil)
    }
}
