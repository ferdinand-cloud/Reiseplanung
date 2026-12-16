import XCTest

/// Oberflächentests Reiseseite, Planer, Tagesplan, Ortskarte, Tagesrückblick (Planer-Thread, 16.12.2026).
/// Ferdinand 16.12.: Abläufe durchklicken und auf Springen/Flackern prüfen. Prüft je Schritt:
/// Zurück (Knopf und Wischen vom Rand) landet genau eine Ebene höher, Inhalte stehen nach dem Übergang still
/// (`ruhig`: gleiche Lage nach 0,6 s), Bereiche öffnen/schließen sauber. Start ohne Firebase: `-vorschau planer-…`
/// (Beispielreise „Lissabon und Porto“, heute = Tag 3). Änderungen bleiben lokal.
final class PlanerAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func starten(_ seite: String) {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", seite]
        app.launch()
    }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    @MainActor private func knopf(_ anfang: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", anfang)).firstMatch
    }

    @MainActor private func enthaelt(_ teil: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label CONTAINS %@", teil)).firstMatch
    }

    /// Anzahl offener Haken im Tagesplan
    @MainActor private func offen() -> Int {
        app.buttons.matching(NSPredicate(format: "label == %@", "Als erledigt markieren")).count
    }

    @MainActor private func warte(_ e: XCUIElement, _ was: String, _ zeit: TimeInterval = 6) {
        XCTAssertTrue(e.waitForExistence(timeout: zeit), was)
    }

    /// Steht das Element still? (kein Nachrutschen/Springen nach einem Übergang)
    @MainActor private func ruhig(_ e: XCUIElement, _ was: String) {
        let a = e.frame
        usleep(600_000)
        let b = e.frame
        XCTAssertEqual(a.minY, b.minY, accuracy: 1, "\(was): springt um \(Int(b.minY - a.minY)) pt")
        XCTAssertEqual(a.minX, b.minX, accuracy: 1, "\(was): rutscht seitlich um \(Int(b.minX - a.minX)) pt")
    }

    @MainActor private func zurueck() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    @MainActor private func randWischen() {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Bereich von unten am Griff nach unten ziehen
    @MainActor private func bereichRunter() {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Reiseseite › Planer › Zurück, dann Tag-Kreis › Tagesplan › Zurückwischen – jede Seite genau einmal
    @MainActor func testReiseseitePlanerTagesplanZurueck() {
        starten("planer-reise")
        let planer = knopf("Planer")
        warte(planer, "Reiseseite ohne Knopf „Planer“", 10)
        ruhig(planer, "Reiseseite nach dem Start")
        bild("planer-ablauf-1-reiseseite")

        planer.tap()
        let ziel = knopf("Reiseziel")
        warte(ziel, "Planer öffnet sich nicht (Knopf „Reiseziel“ fehlt)")
        ruhig(ziel, "Planer nach dem Öffnen")
        bild("planer-ablauf-2-planer")
        zurueck()
        warte(planer, "Zurück vom Planer: Reiseseite fehlt")
        sleep(1)
        XCTAssertFalse(ziel.exists, "Zurück vom Planer: Planer erscheint wieder")

        let tag2 = knopf("Tag 2,")
        warte(tag2, "Tag-Kreis „Tag 2“ fehlt auf der Reiseseite")
        tag2.tap()
        let tagMenue = app.buttons["Tag bearbeiten"].firstMatch
        warte(tagMenue, "Tagesplan öffnet sich nicht (⋯ fehlt)")
        ruhig(tagMenue, "Tagesplan nach dem Öffnen")
        bild("planer-ablauf-3-tagesplan")
        randWischen()
        warte(planer, "Zurückwischen vom Tagesplan: Reiseseite fehlt")
        sleep(1)
        XCTAssertFalse(tagMenue.exists, "Zurückwischen: Tagesplan erscheint wieder")
        ruhig(planer, "Reiseseite nach dem Zurückwischen")
        bild("planer-ablauf-4-zurueck")
    }

    /// Tagesplan: Abhaken klappt den Stopp wie Web `hidedone` in „1 erledigt · zeigen“ ein, Aufklappen zeigt ihn
    /// abgehakt, Zurücknehmen holt ihn zurück – dabei steht der Kopf still, nichts springt
    @MainActor func testTagesplanAbhakenOhneSpringen() {
        starten("planer-tag")
        let haken = app.buttons["Als erledigt markieren"].firstMatch
        warte(haken, "Tagesplan ohne offenen Stopp", 10)
        let kopf = app.buttons["Tag bearbeiten"].firstMatch
        warte(kopf, "Tagesplan ohne ⋯")
        let offenVorher = offen()
        haken.tap()
        let zeigen = enthaelt("1 erledigt")
        warte(zeigen, "Abhaken wirkt nicht (Zeile „1 erledigt · zeigen“ fehlt)")
        usleep(500_000)
        ruhig(zeigen, "Zeile „1 erledigt“ nach dem Abhaken")
        ruhig(kopf, "Kopf des Tagesplans nach dem Abhaken")
        XCTAssertEqual(offen(), offenVorher - 1, "Abgehakter Stopp bleibt offen stehen")
        bild("planer-ablauf-5-abgehakt")
        zeigen.tap()
        let zurueckNehmen = app.buttons["Erledigt, antippen zum Zurücknehmen"].firstMatch
        warte(zurueckNehmen, "„zeigen“ klappt den erledigten Stopp nicht auf")
        usleep(500_000)
        ruhig(zurueckNehmen, "Aufgeklappter erledigter Stopp")
        zurueckNehmen.tap()
        usleep(800_000)
        XCTAssertEqual(offen(), offenVorher, "Zurücknehmen wirkt nicht")
        XCTAssertFalse(enthaelt("1 erledigt").exists, "Nach dem Zurücknehmen steht noch „1 erledigt“")
        ruhig(kopf, "Kopf des Tagesplans nach dem Zurücknehmen")
    }

    /// Tagesplan › Stopp › Ortskarte (Bereich von unten), nach unten wegziehen → wieder der Tagesplan, Liste unverändert
    @MainActor func testOrtskarteAufUndWegziehen() {
        starten("planer-tag")
        let tagMenue = app.buttons["Tag bearbeiten"].firstMatch
        warte(tagMenue, "Tagesplan fehlt", 10)
        let name = app.staticTexts["Castelo de São Jorge"].firstMatch
        warte(name, "Stopp „Castelo de São Jorge“ fehlt")
        let vorher = name.frame
        name.tap()
        let mehr = knopf("Mehr")
        warte(mehr, "Ortskarte öffnet sich nicht (Mehr fehlt)")
        ruhig(mehr, "Ortskarte nach dem Öffnen")
        bild("planer-ablauf-6-ortskarte")
        bereichRunter()
        sleep(1)
        XCTAssertFalse(mehr.exists, "Ortskarte lässt sich nicht nach unten wegziehen")
        XCTAssertTrue(tagMenue.exists, "Nach dem Wegziehen fehlt der Tagesplan")
        XCTAssertEqual(name.frame.minY, vorher.minY, accuracy: 1, "Tagesplan steht nach der Ortskarte an anderer Stelle")
    }

    /// Tagesplan › ⋯ › „Rückblick des Tages“: nach rechts wischen = Tag davor, × schließt zurück zum Tagesplan
    @MainActor func testTagesrueckblickWischenUndSchliessen() {
        starten("planer-tag")
        let menue = app.buttons["Tag bearbeiten"].firstMatch
        warte(menue, "⋯ des Tages fehlt", 10)
        menue.tap()
        let rb = app.buttons["Rückblick des Tages"].firstMatch
        warte(rb, "⋯ ohne „Rückblick des Tages“")
        rb.tap()
        warte(app.staticTexts["Tag 3"].firstMatch, "Tagesrückblick zeigt nicht Tag 3")
        bild("planer-ablauf-7-rueckblick-heute")
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.6))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.6))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
        warte(app.staticTexts["Tag 2"].firstMatch, "Wischen nach rechts wechselt nicht zu Tag 2")
        ruhig(app.staticTexts["Tag 2"].firstMatch, "Tagesrückblick nach dem Wechsel")
        bild("planer-ablauf-8-rueckblick-tag2")
        app.buttons["Schließen"].firstMatch.tap()
        warte(app.buttons["Tag bearbeiten"].firstMatch, "× führt nicht zurück zum Tagesplan")
    }

    /// Reiseseite › Orte & Gemerkt › Liste, × schließt zurück auf die Reiseseite (gleiche Stelle)
    @MainActor func testGemerktAufUndZu() {
        starten("planer-reise")
        let orte = knopf("Orte & Gemerkt")
        warte(orte, "Zeile „Orte & Gemerkt“ fehlt", 10)
        if !orte.isHittable { app.swipeUp() }
        let vorher = orte.frame
        orte.tap()
        let suche = app.textFields.matching(NSPredicate(format: "placeholderValue BEGINSWITH 'In Gemerkt'")).firstMatch
        warte(suche, "Gemerkt-Liste öffnet sich nicht")
        ruhig(suche, "Gemerkt-Liste nach dem Öffnen")
        bild("planer-ablauf-9-gemerkt")
        app.buttons["Schließen"].firstMatch.tap()
        sleep(1)
        XCTAssertFalse(suche.exists, "× schließt die Gemerkt-Liste nicht")
        XCTAssertEqual(orte.frame.minY, vorher.minY, accuracy: 1, "Reiseseite nach dem Schließen verschoben")
    }
}
