import XCTest

/// Regel „keine Seite darf seitlich verschoben/verschiebbar sein“ (Web 07.12., iPhone-App 20.12.2026):
/// Ist ein Baustein breiter als das iPhone (z. B. feste Kachelbreiten), wird der ganze Inhalt breiter und mittig gesetzt –
/// links und rechts fehlt dann ein Stück (IMG_3603: Reiseseite New York, Titel, „Abgeschlossen“, Tage, Personen abgeschnitten).
/// Erkennbar daran, dass Text oder Knöpfe links über den Bildschirmrand ragen. Wisch-Leisten starten immer links im Bild,
/// darum ist links ein sicheres Merkmal (rechts dürfen Wisch-Leisten anschneiden).
/// Neue Seiten mit `-vorschau`: in `seiten` eintragen.
final class SeitenBreiteTests: XCTestCase {
    private let seiten = ["planer-reise", "planer-reise-fotos", "profil"]

    override func setUpWithError() throws {
        continueAfterFailure = true
    }

    @MainActor func testKeineSeiteRagtSeitlichUeberDenRand() throws {
        for seite in seiten {
            let app = XCUIApplication()
            app.launchArguments = ["-vorschau", seite]
            app.launch()
            XCTAssertTrue(app.buttons.firstMatch.waitForExistence(timeout: 10), "\(seite): Seite lädt nicht")
            sleep(2) // Übergänge und Nachladen abwarten
            try pruefe(app, seite)
            // auch weiter unten (Inseln, Fotos, Aktivitäten)
            app.swipeUp(velocity: .slow)
            sleep(1)
            try pruefe(app, "\(seite) (gescrollt)")
            let a = XCTAttachment(screenshot: app.screenshot())
            a.name = "breite-\(seite)"
            a.lifetime = .keepAlways
            add(a)
            app.terminate()
        }
    }

    @MainActor private func pruefe(_ app: XCUIApplication, _ was: String) throws {
        let breite = app.frame.width
        var raus: [String] = []
        func gehe(_ e: XCUIElementSnapshot) {
            let f = e.frame
            if e.elementType == .staticText || e.elementType == .button,
               f.width > 0, f.height > 0, f.maxX > 0, f.minX < breite, f.minX < -1 {
                raus.append("„\(e.label.prefix(30))“ x=\(Int(f.minX))")
            }
            e.children.forEach(gehe)
        }
        gehe(try app.snapshot())
        XCTAssertTrue(raus.isEmpty, "\(was): ragt links über den Rand – Seite ist breiter als das iPhone: \(raus.prefix(6).joined(separator: ", "))")
    }
}
