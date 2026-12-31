import XCTest

/// Proben (25.12.2026): Wege, die `ChatTastaturFaelleTests` nicht abdecken – gesucht ist ein Fall, der auf dem
/// Stand von Build 1005 unter iOS 27.3 rot ist (Ferdinand: „die Tastatur geht über den Chat, man muss nach unten scrollen“).
final class ChatTastaturProbeTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func starten(_ vorschau: String) {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", vorschau]
        app.launch()
    }

    @MainActor private var eingabe: XCUIElement {
        let typen = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: "elementType IN %@ AND identifier == %@", typen, "chat-eingabe")).firstMatch
    }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    @MainActor private func zeileLudwig() -> XCUIElement {
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 10), "Chat-Übersicht erscheint nicht")
        var z = app.staticTexts["Ludwig"].firstMatch
        if !z.waitForExistence(timeout: 3) { z = app.buttons["Ludwig"].firstMatch }
        XCTAssertTrue(z.waitForExistence(timeout: 5), "Zeile „Ludwig“ fehlt")
        return z
    }

    /// Ablauf des Tastatur-Ankers (nur Vorschau), damit ein roter Nachtlauf die Ursache gleich nennt
    @MainActor private var protokoll: String {
        let p = app.staticTexts["tastatur-protokoll"].firstMatch
        return p.exists ? p.label : "-"
    }

    /// unterste ganz sichtbare „Lang …“-Nachricht über dem Feld
    @MainActor private func untersteLang() -> XCUIElement? {
        let feld = eingabe.frame.minY
        let alle = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang '")).allElementsBoundByIndex
        return alle.filter { $0.isHittable && $0.frame.maxY <= feld + 1 && $0.frame.minY > 120 }
            .max { $0.frame.maxY < $1.frame.maxY }
    }

    /// Nachricht über ihren Anfang „Lang NNN:“ (ganzer Text ist als Abfrage zu lang, höchstens 128 Zeichen)
    @MainActor private func lang(_ label: String) -> XCUIElement {
        let kopf = String(label.prefix { $0 != ":" }) + ":"
        return app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", kopf)).firstMatch
    }

    @MainActor private func pruefe(_ ziel: XCUIElement, _ fall: String) {
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "\(fall): Tastatur erscheint nicht")
        sleep(1)
        bild("probe-\(fall)")
        XCTAssertTrue(ziel.exists && ziel.isHittable, "\(fall): Nachricht nach dem Öffnen der Tastatur nicht sichtbar")
        XCTAssertLessThanOrEqual(ziel.frame.maxY, eingabe.frame.minY + 1, "\(fall): Nachricht liegt hinter dem Feld · \(protokoll)")
    }

    /// Probe 1: Tipp ins Feld sofort nach dem Öffnen (Chat fährt noch von rechts herein, Verlauf baut sich auf)
    @MainActor func testProbeSofortNachOeffnen() {
        starten("chat-lang")
        zeileLudwig().tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        eingabe.tap()
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        pruefe(letzte, "sofort")
    }

    /// Probe 2: Verlauf ein Stück hochgeschoben (nicht ganz unten), dann Tipp ins Feld – die unterste sichtbare Nachricht
    /// (die man beantworten will) muss über dem Feld bleiben
    @MainActor func testProbeHochgeschoben() {
        starten("chat-lang")
        zeileLudwig().tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        start.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62)))
        sleep(2)
        bild("probe-hoch-vorher")
        guard let ziel = untersteLang() else { return XCTFail("keine Nachricht über dem Feld") }
        let label = ziel.label
        eingabe.tap()
        pruefe(lang(label), "hochgeschoben")
    }

    /// Probe 3: zurück in die Übersicht und wieder in den Chat, dann sofort ins Feld (zweites Öffnen desselben Chats)
    @MainActor func testProbeZweitesOeffnen() {
        starten("chat-lang")
        zeileLudwig().tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        sleep(1)
        zeileLudwig().tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht (2)")
        sleep(1)
        eingabe.tap()
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        pruefe(letzte, "zweites-oeffnen")
    }

    /// Probe 4 (Ferdinand 25.12.2026 13:17: „nur wenn ich in dem Chat bereits einmal gescrollt habe“): im Chat hoch- und
    /// wieder ganz runterscrollen (Finger), dann ins Feld – die neueste Nachricht muss über dem Feld stehen
    @MainActor func testProbeNachScrollen() {
        starten("chat-lang")
        zeileLudwig().tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        let oben = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
        let unten = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.65))
        oben.press(forDuration: 0.05, thenDragTo: unten)   // Verlauf nach oben
        sleep(2)
        for _ in 0..<3 { unten.press(forDuration: 0.05, thenDragTo: oben); sleep(1) }   // wieder ganz nach unten
        sleep(2)
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        bild("probe-nach-scrollen-vorher")
        XCTAssertTrue(letzte.exists && letzte.isHittable, "Vorbedingung: Verlauf steht nach dem Scrollen nicht unten")
        eingabe.tap()
        pruefe(letzte, "nach-scrollen")
    }

    /// Probe 5: nach dem Scrollen ein Stück oberhalb stehen geblieben, dann ins Feld – die unterste sichtbare Nachricht bleibt
    @MainActor func testProbeNachScrollenOben() {
        starten("chat-lang")
        zeileLudwig().tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)))
        sleep(2)
        bild("probe-nach-scrollen-oben-vorher")
        guard let ziel = untersteLang() else { return XCTFail("keine Nachricht über dem Feld") }
        let label = ziel.label
        eingabe.tap()
        pruefe(lang(label), "nach-scrollen-oben")
    }
}
