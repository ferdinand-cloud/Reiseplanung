import Foundation
import Testing
@testable import YovamoKern

/// „Nach unten“ im Chat: eine weiche Kurve, kein Sprung vorab, kein Neuansatz (Ferdinand 20.12.2026)
@Suite("Chat: Nach unten – eine weiche Kurve")
struct ChatNachUntenKurveTests {
    @Test func kurveVonNullBisEinsUndSteigend() {
        #expect(ChatNachUntenKurve.kurve(0) == 0)
        #expect(ChatNachUntenKurve.kurve(1) == 1)
        var vor = 0.0
        for i in 1...200 {
            let p = ChatNachUntenKurve.kurve(Double(i) / 200)
            #expect(p >= vor - 1e-9)
            vor = p
        }
        // Apple-Standardkurve: zur Hälfte der Zeit gut 80 % des Wegs (weicher Auslauf)
        #expect(abs(ChatNachUntenKurve.kurve(0.5) - 0.8024) < 0.01)
    }

    @Test func dauerWaechstMitDerStreckeAberHoechstensEineHalbeSekunde() {
        let h = 700.0
        let kurz = ChatNachUntenKurve.dauer(strecke: 400, hoehe: h)
        let mittel = ChatNachUntenKurve.dauer(strecke: 2 * h, hoehe: h)
        let lang = ChatNachUntenKurve.dauer(strecke: 80 * h, hoehe: h)
        #expect(kurz >= 0.26 && kurz < mittel && mittel <= lang && lang <= 0.5)
    }

    @Test func kurzeStreckeOhneSprung() {
        let h = 700.0, start = 1000.0, ende = 2500.0
        var vor = start
        for i in 0...120 {
            let y = ChatNachUntenKurve.stelle(start: start, ende: ende, hoehe: h, t: Double(i) / 120)
            #expect(y >= vor - 1e-9)
            // kein Schritt größer als ein halber Bildschirm (bei 120 Bildern)
            #expect(y - vor < h / 2)
            vor = y
        }
        #expect(vor == ende)
    }

    /// Lange Strecke: der Anfang bewegt sich vom Start weg (kein Sprung vor der Bewegung), genau EIN großer Sprung
    /// mitten in der schnellsten Phase, danach gleitet es weich ans Ende
    @Test func langeStreckeSpringtNurEinmalInDerSchnellstenPhase() {
        let h = 700.0, start = 0.0, ende = 60 * h
        let erste = ChatNachUntenKurve.stelle(start: start, ende: ende, hoehe: h, t: 1.0 / 60)
        #expect(erste - start < h / 2, "erstes Bild springt")
        var vor = start, spruenge = 0
        var sprungT = 0.0
        for i in 1...120 {
            let t = Double(i) / 120
            let y = ChatNachUntenKurve.stelle(start: start, ende: ende, hoehe: h, t: t)
            #expect(y >= vor)
            if y - vor > h { spruenge += 1; sprungT = t }
            vor = y
        }
        #expect(spruenge == 1)
        #expect(sprungT < 0.4, "Sprung liegt nicht in der schnellen Phase")
        #expect(vor == ende)
        // Auslauf: im letzten Viertel weniger als ein halber Bildschirm Weg
        let spaet = ChatNachUntenKurve.stelle(start: start, ende: ende, hoehe: h, t: 0.75)
        #expect(ende - spaet < h / 2)
    }

    /// Das Ende wächst unterwegs (LazyVStack schätzt Höhen): die Bewegung läuft ohne Rücksprung zum neuen Ende
    @Test func endeWaechstUnterwegsOhneRuecksprung() {
        let h = 700.0, start = 0.0
        var vor = start
        for i in 0...120 {
            let t = Double(i) / 120
            let ende = 1800 + 400 * t   // Ende rückt beim Fahren um 400 pt nach hinten
            let y = ChatNachUntenKurve.stelle(start: start, ende: ende, hoehe: h, t: t)
            #expect(y >= vor - 1e-9)
            vor = y
        }
        #expect(vor == 2200)
    }
}
