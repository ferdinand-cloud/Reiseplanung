import Testing
import SwiftUI
import UIKit
import YovamoKern
@testable import Yovamo

/// Akzent „Logo dunkel“ im Stil Apple-Glas (Ferdinand 19.12.2026), Werte abgestimmt mit der Web-App.
@Suite("Gestaltung: Akzent Logo dunkel")
struct AkzentTests {
    private func hex(_ farbe: Color, dunkel: Bool) -> UInt32 {
        let ui = UIColor(farbe).resolvedColor(with: UITraitCollection(userInterfaceStyle: dunkel ? .dark : .light))
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ui.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (UInt32((r * 255).rounded()) << 16) | (UInt32((g * 255).rounded()) << 8) | UInt32((b * 255).rounded())
    }

    @Test func grundton() {
        #expect(hex(Farbe.akzent, dunkel: false) == 0x467B95)
        #expect(hex(Farbe.akzent, dunkel: true) == 0x86B4CB)
        #expect(hex(Farbe.aufAkzent, dunkel: false) == 0xFFFFFF)
        #expect(hex(Farbe.aufAkzent, dunkel: true) == 0x10151F)
    }

    /// Eigene Chat-Blase (Standard = Akzent): im Dunkelmodus ist der Akzent hell, weiße Schrift hätte nur 2,2:1 (25.12.2026)
    @Test func schriftAufEigenerBlase() {
        #expect(hex(ChatAussehen().aufEigen, dunkel: false) == 0xFFFFFF)
        #expect(hex(ChatAussehen().aufEigen, dunkel: true) == 0x10151F)
        #expect(hex(ChatAussehen().hakenGelesen, dunkel: false) == 0xA6E1FF)
        #expect(hex(ChatAussehen().hakenGelesen, dunkel: true) == 0x003C8F)
    }

    @Test func verlaufWieWeb() {
        // oben Ton + 13 % Weiß, unten Ton × 0,87 (Web: Schwarz 13 %)
        #expect(Farbe.mische(0x467B95, weiss: 0.13) == 0x5E8CA3)
        #expect(Farbe.dunkler(0x467B95, 0.87) == 0x3D6B82)
        #expect(Farbe.mische(0x86B4CB, weiss: 0.13) == 0x96BED2)
        #expect(Farbe.dunkler(0x86B4CB, 0.87) == 0x759DB1)
    }

    @Test func appFarbeImKatalog() {
        // AccentColor (Systemknöpfe, .glassProminent ohne eigenes .tint) = neuer Akzent
        let ui = UIColor(named: "AccentColor")
        #expect(ui != nil)
        if let ui { #expect(hex(Color(uiColor: ui), dunkel: false) == 0x467B95) }
    }
}

/// Schalter in Bereichen von unten in Akzentfarbe, nicht in der geerbten Textfarbe des öffnenden Knopfs
/// (Ferdinand 20.12.2026, „Reise ankündigen“ aus dem Reise-Menü: Schalter schwarz)
@Suite("Gestaltung: Akzent in Bereichen von unten")
struct BlattAkzentTests {
    @Test func blattSetztAkzentNeu() {
        let ui = UIColor(BlattGrund.tint).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let text = UIColor(Farbe.text).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        let akzent = UIColor(Farbe.akzent).resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
        #expect(ui == akzent)
        #expect(ui != text)
    }
}
