import XCTest

/// Mitteilung auf dem Home-Bildschirm antippen (25.12.2026): Die App darf dabei nicht abstürzen, weder aus dem Hintergrund noch
/// beendet. Die Mitteilung kommt örtlich aus der App (`-testpush`, nur Debug-Bau) mit denselben Angaben wie vom Server.
final class PushAblaufTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = false }

    @MainActor private var springboard: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.springboard") }

    /// App starten, Mitteilungen erlauben, zum Home-Bildschirm und das Banner antippen
    @MainActor private func antippen(go: String, cid: String, beenden: Bool) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-vorschau", "profil", "-testpush", go, cid]
        app.launch()
        for t in ["Allow", "Erlauben"] {
            let k = springboard.buttons[t]
            if k.waitForExistence(timeout: 3) { k.tap(); break }
        }
        sleep(1)
        XCUIDevice.shared.press(.home)
        if beenden { sleep(1); app.terminate() }
        let banner = springboard.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS 'Testmitteilung'")).firstMatch
        XCTAssertTrue(banner.waitForExistence(timeout: 30), "Mitteilung erscheint nicht")
        banner.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 15), "App kommt nach dem Antippen nicht nach vorn")
        sleep(4)
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = "push-\(cid == "-" ? "ohne-chat" : "chat")-\(beenden ? "beendet" : "hintergrund")"
        a.lifetime = .keepAlways
        add(a)
        XCTAssertEqual(app.state, .runningForeground, "App ist nach dem Antippen abgestürzt")
        return app
    }

    @MainActor func testOhneChatAusDemHintergrund() {
        let app = antippen(go: "?story=abc", cid: "-", beenden: false)
        XCTAssertTrue(app.navigationBars["Mitteilungen"].waitForExistence(timeout: 5), "Mitteilungen gehen nicht auf")
    }

    @MainActor func testOhneChatBeendet() { _ = antippen(go: "?story=abc", cid: "-", beenden: true) }

    @MainActor func testChatAusDemHintergrund() { _ = antippen(go: "?chat=x", cid: "x", beenden: false) }

    @MainActor func testChatBeendet() { _ = antippen(go: "?chat=x", cid: "x", beenden: true) }
}
