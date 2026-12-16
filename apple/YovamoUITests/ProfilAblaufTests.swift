import XCTest

/// Oberflächentests Profil/Einstellungen/Mitteilungen (16.12.2026): Zurück führt Schritt für Schritt dorthin, wo man herkam
/// (kein doppeltes Zurück, FALLEN §9), Mitteilungen je Art umschalten. Start ohne Firebase: `-vorschau profil`.
final class ProfilAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func starten() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "profil"]
        app.launch()
        XCTAssertTrue(zahnrad.waitForExistence(timeout: 10), "Profil erscheint nicht (Zahnrad fehlt)")
    }

    @MainActor private var zahnrad: XCUIElement { app.buttons["Konto und Einstellungen"].firstMatch }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Zeile, deren Beschriftung mit dem Titel beginnt (Unterzeile hängt sich an)
    @MainActor private func zeile(_ titel: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", titel)).firstMatch
    }

    @MainActor private func tippe(_ titel: String) {
        let z = zeile(titel)
        XCTAssertTrue(z.waitForExistence(timeout: 4), "Zeile „\(titel)“ fehlt")
        z.tap()
    }

    @MainActor private func seite(_ titel: String, _ was: String) {
        XCTAssertTrue(app.navigationBars[titel].waitForExistence(timeout: 4), "\(was): Seite „\(titel)“ fehlt")
    }

    @MainActor private func zurueck() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    @MainActor private func randWischen() {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Einstellungen › App und Karte › Offline und Speicher, dann dreimal Zurück – jede Seite genau einmal
    @MainActor func testEinstellungenZurueckSchrittweise() {
        starten()
        zahnrad.tap()
        seite("Einstellungen", "Zahnrad")
        tippe("App und Karte")
        seite("App und Karte", "Einstellungen")
        tippe("Offline und Speicher")
        seite("Offline und Speicher", "App und Karte")
        bild("einstellungen-tief")
        zurueck()
        seite("App und Karte", "Zurück 1")
        sleep(1)
        XCTAssertTrue(app.navigationBars["App und Karte"].exists, "Zurück 1: Seite springt weiter (doppeltes Zurück)")
        randWischen()
        seite("Einstellungen", "Zurück 2 (Wischen)")
        zurueck()
        XCTAssertTrue(zahnrad.waitForExistence(timeout: 4), "Zurück 3: nicht wieder auf dem Profil")
        sleep(1)
        XCTAssertFalse(app.navigationBars["Einstellungen"].exists, "Zurück 3: Einstellungen erscheinen wieder")
        bild("einstellungen-zurueck-profil")
    }

    /// Glocke › Mitteilungen › Zurückwischen landet auf dem Profil
    @MainActor func testMitteilungenZurueckWischen() {
        starten()
        let glocke = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mitteilungen'")).firstMatch
        XCTAssertTrue(glocke.waitForExistence(timeout: 4), "Glocke fehlt")
        glocke.tap()
        seite("Mitteilungen", "Glocke")
        randWischen()
        XCTAssertTrue(zahnrad.waitForExistence(timeout: 4), "nicht zurück aufs Profil")
        sleep(1)
        XCTAssertFalse(app.navigationBars["Mitteilungen"].exists, "Mitteilungen erscheinen wieder")
    }

    /// Einstellungen › Mitteilungen › Chat-Nachrichten: Hinweis in der App aus, Stand in der Liste
    @MainActor func testMitteilungenJeArt() {
        starten()
        zahnrad.tap()
        seite("Einstellungen", "Zahnrad")
        tippe("Mitteilungen")
        seite("Mitteilungen", "Einstellungen")
        tippe("Chat-Nachrichten")
        let schalter = app.switches.matching(NSPredicate(format: "label BEGINSWITH 'Hinweis in der App'")).firstMatch
        XCTAssertTrue(schalter.waitForExistence(timeout: 4), "Bereich „Chat-Nachrichten“ ohne Schalter")
        let vorher = schalter.value as? String
        schalter.switches.firstMatch.exists ? schalter.switches.firstMatch.tap() : schalter.tap()
        bild("mitteilungen-art")
        XCTAssertNotEqual(schalter.value as? String, vorher, "Schalter reagiert nicht")
        app.buttons["Schließen"].firstMatch.tap()
        let aus = vorher == "1" ? "Aus" : "Hinweis in der App"
        XCTAssertTrue(app.buttons["Chat-Nachrichten: \(aus)"].waitForExistence(timeout: 4), "Liste zeigt den neuen Stand nicht")
        // zurückstellen (Einstellung bleibt sonst im Simulator)
        tippe("Chat-Nachrichten")
        XCTAssertTrue(schalter.waitForExistence(timeout: 4))
        schalter.switches.firstMatch.exists ? schalter.switches.firstMatch.tap() : schalter.tap()
        app.buttons["Schließen"].firstMatch.tap()
    }

    /// Einstellungen › Privatsphäre › Freunde und Gruppen › Gruppen, dann Zurück auf Privatsphäre (Wert-Link, FALLEN §9)
    @MainActor func testFreundeUndGruppen() {
        starten()
        zahnrad.tap()
        seite("Einstellungen", "Zahnrad")
        tippe("Privatsphäre")
        seite("Privatsphäre", "Einstellungen")
        let freunde = zeile("Freunde und Gruppen")
        for _ in 0..<4 where !freunde.isHittable { app.swipeUp() }
        tippe("Freunde und Gruppen")
        let gruppen = app.segmentedControls.buttons["Gruppen"].firstMatch
        XCTAssertTrue(gruppen.waitForExistence(timeout: 4), "Freunde-Seite ohne Umschalter Freunde | Gruppen")
        bild("freunde-seite")
        gruppen.tap()
        XCTAssertTrue(app.buttons["Neue Gruppe"].firstMatch.waitForExistence(timeout: 4), "Gruppen: Knopf „Neue Gruppe“ fehlt")
        bild("freunde-gruppen")
        zurueck()
        seite("Privatsphäre", "Zurück")
        sleep(1)
        XCTAssertTrue(app.navigationBars["Privatsphäre"].exists, "Zurück springt weiter (doppeltes Zurück)")
    }
}
