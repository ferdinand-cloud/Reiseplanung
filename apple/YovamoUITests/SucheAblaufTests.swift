import XCTest

/// Oberflächentest Such-Reiter (Ferdinand 20.12.2026): Suchfeld steht oben fest und zieht sich beim Herunterziehen nicht
/// mit; beim Scrollen der Treffer nach unten verschwindet es, beim Scrollen nach oben ist es sofort wieder da.
/// Start ohne Firebase mit 40 Reisen „Reise 1…40“: `-vorschau suche` (Vorschau/Vorschau.swift › SucheVorschau).
final class SucheAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    @MainActor func testSuchfeldFestUndBeimScrollenWegUndWieder() throws {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "suche"]
        app.launch()
        let feld = app.textFields["suche-feld"]
        XCTAssertTrue(feld.waitForExistence(timeout: 10), "Suchfeld fehlt")
        let oben = feld.frame.minY
        XCTAssertLessThan(oben, app.frame.height * 0.2, "Suchfeld steht nicht oben")

        // Herunterziehen ohne Treffer: Feld bleibt an seiner Stelle (vorher zog es sich samt großem Titel mit)
        let mitte = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        mitte.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)))
        XCTAssertEqual(feld.frame.minY, oben, accuracy: 1, "Suchfeld hat sich verschoben")

        feld.tap()
        feld.typeText("Reise")
        let erste = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Reise 1")).firstMatch
        XCTAssertTrue(erste.waitForExistence(timeout: 5), "Treffer fehlen")
        bild("suche-treffer")

        // nach unten scrollen (Tastatur geht weg): Feld verschwindet
        app.swipeUp()
        sleep(1)
        XCTAssertFalse(feld.exists && feld.isHittable, "Suchfeld bleibt beim Runterscrollen stehen")
        bild("suche-runtergescrollt")

        // ein Stück nach oben: Feld ist wieder da, an derselben Stelle
        let unten = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        unten.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)))
        sleep(1)
        XCTAssertTrue(feld.isHittable, "Suchfeld erscheint beim Hochscrollen nicht wieder")
        XCTAssertEqual(feld.frame.minY, oben, accuracy: 2, "Suchfeld kommt an anderer Stelle zurück")
        bild("suche-hochgescrollt")
    }
}
