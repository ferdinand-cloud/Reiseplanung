import XCTest

/// Oberflächentests für Abläufe, die Ferdinand am iPhone gemeldet hat (16.12.2026): Zurückwischen aus dem Chat
/// (auch aus archivierten), fixierte Chats öffnen. Start mit Beispieldaten ohne Firebase: `-vorschau chat-ablauf`.
/// Läuft in der Action „iPhone-App“ (xcodebuild test) – rot = Ablauf kaputt, nicht in main.
final class ChatAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-ablauf"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 10), "Chat-Übersicht erscheint nicht")
    }

    /// Bild für den Zweig ablauf-bilder-<zweig> (Action „iPhone-App“)
    private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    private var eingabe: XCUIElement { app.descendants(matching: .any)["chat-eingabe"].firstMatch }

    /// Zurückwischen vom linken Rand (wie der Daumen am iPhone)
    private func randWischen() {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Wischen aus der Mitte (iOS 26: Zurück geht von überall, wo keine eigene Geste liegt)
    private func mitteWischen() {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.25))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.25))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    private func zeile(_ name: String) -> XCUIElement { app.staticTexts[name].firstMatch }

    /// nach dem Zurück: Ziel-Seite steht, kein Chat mehr offen – auch nicht nach einer Weile (Doppelt-Öffnen)
    private func pruefeZurueck(auf titel: String, _ was: String) {
        let ok = app.navigationBars[titel].waitForExistence(timeout: 4)
        bild("zurueck " + was)
        XCTAssertTrue(ok, "\(was): nicht zurück auf „\(titel)“")
        XCTAssertTrue(app.navigationBars[titel].waitForExistence(timeout: 4), "\(was): nicht zurück auf „\(titel)“")
        sleep(2)
        XCTAssertFalse(eingabe.exists, "\(was): nach dem Zurück ist wieder ein Chat offen")
        XCTAssertTrue(app.navigationBars[titel].exists, "\(was): „\(titel)“ nicht mehr sichtbar")
    }

    private func oeffne(_ name: String) {
        XCTAssertTrue(zeile(name).waitForExistence(timeout: 4), "Zeile „\(name)“ fehlt")
        zeile(name).tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 5), "Chat „\(name)“ öffnet nicht")
    }

    func testChatRandWischenZurUebersicht() {
        oeffne("anna")
        randWischen()
        pruefeZurueck(auf: "Chats", "Chat anna, Randwischen")
    }

    func testChatMitteWischenZurUebersicht() {
        oeffne("anna")
        mitteWischen()
        pruefeZurueck(auf: "Chats", "Chat anna, Wischen aus der Mitte")
    }

    func testChatZurueckKnopf() {
        oeffne("anna")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        pruefeZurueck(auf: "Chats", "Chat anna, Zurück-Knopf")
    }

    func testArchivierterChatRandWischen() {
        oeffne("Archiviert", nurListe: true)
        oeffne("Clara")
        randWischen()
        pruefeZurueck(auf: "Archiviert", "Archivierter Chat, Randwischen")
        randWischen()
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 4), "Archiv: nicht zurück zur Übersicht")
        sleep(1)
        XCTAssertFalse(app.navigationBars["Archiviert"].exists, "Archiv erscheint nach dem Zurück wieder")
    }

    func testArchivierterChatMitteWischen() {
        oeffne("Archiviert", nurListe: true)
        oeffne("Clara")
        mitteWischen()
        pruefeZurueck(auf: "Archiviert", "Archivierter Chat, Wischen aus der Mitte")
    }

    func testFixierteChatsOeffnenDenGetipptenUndZurueck() {
        // zwei fixierte Kreise: Tipp auf den ersten öffnet genau ihn (nicht den letzten), Zurück führt in die Übersicht
        oeffne("Lissabon 2027")
        XCTAssertTrue(app.navigationBars.staticTexts["Lissabon 2027"].exists || app.staticTexts["Lissabon 2027"].exists)
        randWischen()
        pruefeZurueck(auf: "Chats", "Fixierter Chat Lissabon")
        oeffne("Ludwig")
        randWischen()
        pruefeZurueck(auf: "Chats", "Fixierter Chat Ludwig")
    }

    private func oeffne(_ name: String, nurListe: Bool) {
        XCTAssertTrue(zeile(name).waitForExistence(timeout: 4), "Zeile „\(name)“ fehlt")
        zeile(name).tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 4), "„\(name)“ öffnet nicht")
    }

    /// Bilder der Menüs zum Vergleich mit der Web-App (kein Prüfpunkt außer „erscheint“)
    func testMenueBilder() {
        bild("menue-0-uebersicht")
        // ⋯ oben links
        app.navigationBars["Chats"].buttons.element(boundBy: 0).tap()
        sleep(1); bild("menue-1-punkte")
        app.tap()   // schließen
        sleep(1)
        // Zeile halten: Vorschau + Menü
        zeile("anna").press(forDuration: 1.2)
        sleep(1); bild("menue-2-zeile-halten")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)).tap()
        sleep(1)
        // Wischen nach links: Archivieren / Mehr
        zeile("anna").swipeLeft()
        sleep(1); bild("menue-3-wischen-links")
        if app.buttons["Mehr"].exists { app.buttons["Mehr"].tap(); sleep(1); bild("menue-4-mehr") }
    }

    func testNachrichtHaltenBild() {
        oeffne("anna")
        sleep(1); bild("chat-0-verlauf")
        let m = app.staticTexts["Samstag passt perfekt"].firstMatch
        if m.waitForExistence(timeout: 3) { m.press(forDuration: 1.0); sleep(1); bild("chat-1-nachricht-halten") }
    }
}
