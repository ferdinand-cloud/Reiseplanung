import Testing
import SwiftUI
@testable import Yovamo

/// Blasenform „Weiche Folge“ (Ferdinand 25.12.2026, Entwurf A): kein Zipfel, in einer Folge kleine Ecken zur Seite des Absenders
@Suite("Chat: Blasenform Weiche Folge")
struct BlasenFormTests {
    /// Punkt 3 pt von beiden Kanten einer Ecke: liegt nur bei kleiner Ecke (6 pt) in der Form, bei großer (20 pt) außerhalb
    private func inEcke(_ form: Path, _ r: CGRect, rechts: Bool, unten: Bool) -> Bool {
        form.contains(CGPoint(x: rechts ? r.maxX - 3 : r.minX + 3, y: unten ? r.maxY - 3 : r.minY + 3))
    }

    @Test(arguments: [true, false], [CGSize(width: 90, height: 36), CGSize(width: 248, height: 80), CGSize(width: 180, height: 300)])
    func einzelneBlaseRundumRund(eigen: Bool, groesse: CGSize) {
        let r = CGRect(origin: CGPoint(x: 20, y: 20), size: groesse)
        let form = BlasenForm(eigen: eigen).path(in: r)
        for rechts in [true, false] { for unten in [true, false] { #expect(!inEcke(form, r, rechts: rechts, unten: unten)) } }
        // kein Zipfel: nichts ragt über den Rahmen
        let b = form.boundingRect
        #expect(b.minX >= r.minX - 0.01 && b.maxX <= r.maxX + 0.01 && b.minY >= r.minY - 0.01 && b.maxY <= r.maxY + 0.01)
        #expect(form.contains(CGPoint(x: r.midX, y: r.midY)))
    }

    @Test(arguments: [true, false], [BlasenFolge(vor: false, nach: true), BlasenFolge(vor: true, nach: true), BlasenFolge(vor: true, nach: false)])
    func folgeKleineEckenZurAbsenderseite(eigen: Bool, folge: BlasenFolge) {
        let r = CGRect(x: 10, y: 10, width: 200, height: 80)
        let form = BlasenForm(eigen: eigen, folge: folge).path(in: r)
        // Seite des Absenders: eigene rechts, fremde links
        #expect(inEcke(form, r, rechts: eigen, unten: false) == folge.vor)
        #expect(inEcke(form, r, rechts: eigen, unten: true) == folge.nach)
        // die andere Seite bleibt immer groß gerundet
        #expect(!inEcke(form, r, rechts: !eigen, unten: false))
        #expect(!inEcke(form, r, rechts: !eigen, unten: true))
    }
}
