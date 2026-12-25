import Testing
import SwiftUI
@testable import Yovamo

/// Zipfel der Nachrichtenblase (Ferdinand 25.12.2026): Kante ohne Stufe zwischen Blase und Zipfel
@Suite("Chat: Blase und Zipfel ohne Stufe")
struct BlasenFormTests {
    @Test(arguments: [true, false], [CGSize(width: 90, height: 36), CGSize(width: 248, height: 80), CGSize(width: 180, height: 300)])
    func kanteOhneStufe(eigen: Bool, groesse: CGSize) {
        let r = CGRect(origin: CGPoint(x: 20, y: 20), size: groesse)
        let form = BlasenForm(eigen: eigen, zipfel: true).path(in: r)
        let innen: CGFloat = eigen ? -1 : 1
        let seite = eigen ? r.maxX : r.minX
        // unten: von der Spitze bis zur Mitte bis an den Rand gefüllt
        for d in stride(from: CGFloat(0.5), to: r.width / 2, by: 0.5) {
            #expect(form.contains(CGPoint(x: seite + innen * d, y: r.maxY - 0.1)), "Lücke unten, \(d) pt vom Rand")
        }
        // Seite: von unten bis zur Mitte bis an den Rand gefüllt
        for d in stride(from: CGFloat(0.5), to: r.height / 2, by: 0.5) {
            #expect(form.contains(CGPoint(x: seite + innen * 0.1, y: r.maxY - d)), "Lücke an der Seite, \(d) pt von unten")
        }
        // Zipfel ragt nach außen, die übrigen drei Ecken bleiben rund
        #expect(form.contains(CGPoint(x: seite - innen * 2, y: r.maxY - 0.2)))
        let gegenueber = eigen ? r.minX + 1 : r.maxX - 1
        #expect(!form.contains(CGPoint(x: gegenueber, y: r.maxY - 1)))
        #expect(!form.contains(CGPoint(x: gegenueber, y: r.minY + 1)))
        #expect(!form.contains(CGPoint(x: seite + innen, y: r.minY + 1)))
    }

    @Test func ohneZipfelBleibtRund() {
        let r = CGRect(x: 0, y: 0, width: 120, height: 60)
        let form = BlasenForm(eigen: true, zipfel: false).path(in: r)
        #expect(!form.contains(CGPoint(x: 119, y: 59)))
        #expect(form.boundingRect.maxX <= 120.01)
    }
}
