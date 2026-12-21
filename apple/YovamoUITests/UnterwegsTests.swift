import XCTest

/// Live-Anzeige „Nächster Stopp“ auf dem Sperrbildschirm (Ferdinand 21.12.2026): startet, ändert sich beim Abhaken, verschwindet
@MainActor
final class UnterwegsTests: XCTestCase {
    private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot()); a.name = name; a.lifetime = .keepAlways; add(a)
    }

    func testLiveAnzeigeFolgtDemAbhaken() {
        let app = XCUIApplication()
        app.launchArguments = ["-vorschau", "unterwegs"]
        app.launch()
        let haken = app.buttons["Stopp abhaken"]
        XCTAssertTrue(haken.waitForExistence(timeout: 20))
        sleep(2)
        let sb = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        func sperren() {
            XCUIDevice.shared.press(.home); sleep(1); bild("insel")
            sb.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.0)).press(forDuration: 0.05, thenDragTo: sb.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.9)))
            sleep(2)
        }
        sperren(); bild("sperr-1")
        XCTAssertTrue(sb.staticTexts["Cervejaria Ramiro"].waitForExistence(timeout: 10), "Nächster Stopp steht nicht auf dem Sperrbildschirm")
        // iOS fragt beim ersten Mal auf dem Sperrbildschirm, ob Live-Aktivitäten erlaubt sind
        if sb.buttons["Erlauben"].exists { sb.buttons["Erlauben"].tap(); sleep(1); bild("sperr-erlaubt") }
        app.activate()
        XCTAssertTrue(haken.waitForExistence(timeout: 10))
        haken.tap(); sleep(2)
        sperren(); bild("sperr-2")
        XCTAssertTrue(sb.staticTexts["Miradouro da Graça"].waitForExistence(timeout: 10), "Anzeige hat sich nach dem Abhaken nicht geändert")
        app.activate()
        sleep(1); bild("app-vor")
        app.buttons["Beenden"].tap(); sleep(2); bild("app-nach")
        XCTAssertTrue(app.staticTexts["laufend: 0"].waitForExistence(timeout: 10)); sleep(2); bild("app-ende")
        sperren(); bild("sperr-3")
        XCTAssertFalse(sb.staticTexts["Miradouro da Graça"].exists, "Anzeige bleibt nach dem Beenden stehen")
    }
}
