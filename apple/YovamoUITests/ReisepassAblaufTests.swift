import XCTest

/// Reisepass mit Weltkugel (Ferdinand 21.12.2026, Runde 2 Variante 3): Pass-Leiste öffnet die Vollansicht, Tipp auf ein Siegel zeigt
/// die Reise mit „Reise öffnen“, Wischen nach unten und × schließen. Start ohne Firebase: `-vorschau reisepass-leiste`.
final class ReisepassAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    @MainActor func testPassLeisteVollansichtSiegelUndSchliessen() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "reisepass-leiste"]
        app.launch()
        let leiste = app.buttons["reisepass-leiste"]
        XCTAssertTrue(leiste.waitForExistence(timeout: 10), "Pass-Leiste fehlt")
        XCTAssertTrue(leiste.label.contains("5 Stempel") && leiste.label.contains("4 Länder"), "Beschriftung der Leiste falsch: \(leiste.label)")
        bild("reisepass-leiste")
        leiste.tap()
        let kyoto = app.buttons["siegel-t_kyo"]
        XCTAssertTrue(kyoto.waitForExistence(timeout: 5), "Vollansicht mit Siegeln öffnet nicht")
        XCTAssertTrue(app.buttons["siegel-t_ny"].exists && app.buttons["siegel-t_alg"].exists, "Nicht alle Siegel da")
        kyoto.tap()
        let oeffnen = app.buttons["reisepass-oeffnen"]
        XCTAssertTrue(oeffnen.waitForExistence(timeout: 3), "„Reise öffnen“ erscheint nach dem Tipp aufs Siegel nicht")
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "Kyoto · Japan")).firstMatch.exists, "Ort und Land fehlen")
        sleep(1)
        bild("reisepass-siegel")
        // nach unten wegwischen (am Kopf angesetzt) schließt
        let zu = app.buttons["reisepass-zu"]
        let start = zu.coordinate(withNormalizedOffset: CGVector(dx: 4, dy: 0.5))
        start.press(forDuration: 0.05, thenDragTo: start.withOffset(CGVector(dx: 0, dy: 400)))
        XCTAssertTrue(kyoto.waitForNonExistence(timeout: 3), "Wischen nach unten schließt den Reisepass nicht")
        leiste.tap()
        XCTAssertTrue(app.buttons["siegel-t_lis"].waitForExistence(timeout: 5), "Vollansicht öffnet nicht erneut")
        app.buttons["siegel-t_lis"].tap()
        XCTAssertTrue(oeffnen.waitForExistence(timeout: 3))
        oeffnen.tap()
        XCTAssertTrue(app.staticTexts["vorschau-geoeffnet"].waitForExistence(timeout: 4), "„Reise öffnen“ öffnet die Reise nicht")
        XCTAssertEqual(app.staticTexts["vorschau-geoeffnet"].label, "geöffnet: Lissabon & Porto")
    }
}
