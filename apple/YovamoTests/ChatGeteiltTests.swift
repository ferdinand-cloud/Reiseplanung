import Testing
import Foundation
@testable import Yovamo
import YovamoKern

/// Chat mit einer Person ließ sich nicht öffnen (Ferdinand 20.12.2026, Watchdog 0x8BADF00D auf dem iPhone): `ChatGeteilt`
/// lief bei jedem Neuaufbau der `GespraechAnsicht` samt Link-Suche über alle Texte. Jetzt: Erzeugen filtert nur,
/// Fotos/Orte/Links rechnen erst beim Lesen, Riesentexte werden nur am Anfang nach Links durchsucht.
@Suite("Chat: Geteilt erst beim Lesen berechnen")
@MainActor
struct ChatGeteiltTests {
    private func verlauf(_ n: Int, langerText: Bool) -> [ChatNachricht] {
        var L = (0..<n).map { i in
            ChatNachricht(id: "m\(i)", felder: ["from": i % 2 == 0 ? "a" : "b", "at": Int64(1_000 + i), "t": "Nachricht \(i) https://beispiel.de/\(i)"])
        }
        if langerText {
            let riesig = String(repeating: "Langer eingefügter Text ohne Ende www.beispiel.de ", count: 40_000)   // ~2 MB
            L.append(ChatNachricht(id: "lang", felder: ["from": "b", "at": Int64(1_000 + n), "t": riesig]))
        }
        return L
    }

    @Test func erzeugenIstSchnellUndOhneLinkSuche() {
        let L = verlauf(3_000, langerText: true)
        let t0 = Date()
        for _ in 0..<50 { _ = ChatGeteilt(L, einstellung: ChatEinstellung()).nachrichten.count }
        // 50 Neuaufbauten: vorher je Aufbau eine Link-Suche über ~2 MB Text (Sekunden), jetzt nur der Filter
        #expect(Date().timeIntervalSince(t0) < 1.0)
    }

    @Test func linksWerdenBeimLesenGefundenAuchMitRiesentext() {
        let g = ChatGeteilt(verlauf(20, langerText: true), einstellung: ChatEinstellung())
        let t0 = Date()
        let k = g.links
        #expect(Date().timeIntervalSince(t0) < 2.0)
        #expect(k.filter { $0.nachricht.id != "lang" }.count == 20)
        #expect(k.contains { $0.nachricht.id == "lang" })   // Anfang des Riesentexts wird weiter durchsucht
    }

    @Test func gleicherVerlaufGibtDieselbeInstanz() {
        let L = verlauf(10, langerText: false)
        let a = ChatGeteilt.fuer("c1", L, einstellung: ChatEinstellung())
        let b = ChatGeteilt.fuer("c1", L, einstellung: ChatEinstellung())
        #expect(a === b)
        let c = ChatGeteilt.fuer("c1", verlauf(11, langerText: false), einstellung: ChatEinstellung())
        #expect(c !== a)
    }

    @Test func sichtbarFiltertVerborgeneUndGeleerte() {
        var e = ChatEinstellung()
        e.geleert = 1_004
        let s = ChatGeteilt.sichtbar(verlauf(10, langerText: false), einstellung: e)
        #expect(s.map(\.id) == ["m5", "m6", "m7", "m8", "m9"])
    }
}
