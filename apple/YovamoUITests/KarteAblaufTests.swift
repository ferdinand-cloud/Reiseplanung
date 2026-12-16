import XCTest

/// Oberflächentests Karte (Thread „iPhone-Karte und Grundgerüst angleichen“, 16.12.2026): Abläufe, die Bilder allein nicht
/// zeigen – Bereich über Bereich öffnen und wieder schließen, ohne dass etwas hängen bleibt.
/// Start mit Beispielreise ohne Firebase: `-vorschau karte` (Vorschau/Vorschau.swift › KartenVorschau).
final class KarteAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func starten() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "karte"]
        app.launch()
        XCTAssertTrue(app.buttons["Kartenebenen"].waitForExistence(timeout: 15), "Kartenseite erscheint nicht")
        sleep(2)   // Karte und Beispielreise laden
    }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Bereich von unten nach unten wegwischen (am Griff oben im Bereich)
    @MainActor private func bereichWegwischen(ab y: CGFloat) {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.98))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Karten-Menü › ÖPNV ⌄ öffnet den zweiten Bereich (Web lfOpen), Alle/Keine wirken, Wegwischen führt zurück ins Karten-Menü
    @MainActor func testKartenMenueFilterBereich() {
        starten()
        let ebenen = app.buttons["Kartenebenen"].firstMatch
        ebenen.tap()
        // Karte lädt in der Vorschau noch: einmal nachtippen, wenn der erste Tipp nicht ankam
        let kopf = app.staticTexts.matching(NSPredicate(format: "label == 'Auf der Karte' OR label == '3D-Ansicht'")).firstMatch
        if !kopf.waitForExistence(timeout: 4) { bild("karten-menue-erster-tipp"); ebenen.tap() }
        let ok = kopf.waitForExistence(timeout: 6)
        bild("karten-menue-offen")
        XCTAssertTrue(ok, "Karten-Menü öffnet nicht")
        let knopf = app.buttons["Verkehrsmittel auswählen"].firstMatch
        XCTAssertTrue(knopf.waitForExistence(timeout: 3), "⌄ am ÖPNV-Knopf fehlt")
        knopf.tap()
        XCTAssertTrue(app.staticTexts["Verkehrsmittel"].waitForExistence(timeout: 5), "Filter-Bereich ÖPNV öffnet nicht")
        XCTAssertTrue(app.buttons["Keine"].exists, "„Keine“ fehlt")
        bild("oepnv-filter")
        app.buttons["Keine"].tap()
        bild("oepnv-filter-keine")
        app.buttons["Alle"].tap()
        bereichWegwischen(ab: 0.53)
        sleep(1)
        XCTAssertFalse(app.staticTexts["Verkehrsmittel"].exists, "Filter-Bereich bleibt nach dem Wegwischen stehen")
        XCTAssertTrue(kopf.exists, "nach dem Filter-Bereich ist das Karten-Menü weg")
        bild("zurueck-karten-menue")
    }

    /// Reise ⌄ öffnet das Reise-Menü (Web tmHTML) mit „Wechseln“; Wegwischen schließt es, die Karte bleibt bedienbar
    @MainActor func testReiseMenueOeffnenSchliessen() {
        starten()
        let reise = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reise:'")).firstMatch
        XCTAssertTrue(reise.waitForExistence(timeout: 5), "Reise-Kapsel fehlt")
        reise.tap()
        XCTAssertTrue(app.staticTexts["Wechseln"].waitForExistence(timeout: 5), "Reise-Menü öffnet nicht")
        XCTAssertTrue(app.staticTexts["Welt"].exists, "Zeile „Welt“ fehlt")
        bild("reise-menue")
        bereichWegwischen(ab: 0.53)
        sleep(1)
        XCTAssertFalse(app.staticTexts["Wechseln"].exists, "Reise-Menü bleibt nach dem Wegwischen offen")
        XCTAssertTrue(app.buttons["Kartenebenen"].isHittable, "Karte nach dem Schließen nicht bedienbar")
    }

    /// Tageslinie antippen → kompakter Plan (Web kvPlan); Etappe aufklappen zeigt Auge (Web legvis);
    /// Auge blendet die Etappe aus und wieder ein; × schließt die Insel, die Tageslinie ist wieder da
    @MainActor func testKompakterPlanEtappeAuge() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        stopp.tap()
        let etappe = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Etappe '")).firstMatch
        XCTAssertTrue(etappe.waitForExistence(timeout: 4), "Kompakter Plan mit Etappe öffnet nicht")
        bild("plan-0-offen")
        etappe.tap()
        let auge = app.buttons["Etappe auf der Karte ausblenden"].firstMatch
        XCTAssertTrue(auge.waitForExistence(timeout: 3), "Auge an der Etappe fehlt")
        bild("plan-1-etappe")
        auge.tap()
        XCTAssertTrue(app.buttons["Etappe auf der Karte einblenden"].waitForExistence(timeout: 3), "Auge schaltet nicht um")
        app.buttons["Etappe auf der Karte einblenden"].firstMatch.tap()
        XCTAssertTrue(auge.waitForExistence(timeout: 3), "Auge schaltet nicht zurück")
        let zu = app.buttons["Plan schließen"].firstMatch
        if zu.exists { zu.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.45)).tap() }
        XCTAssertTrue(stopp.waitForExistence(timeout: 3), "Tageslinie kommt nach dem Schließen nicht zurück")
        bild("plan-2-zu")
    }

    /// Suche öffnen, Wegwischen schließt sie, die Karte ist danach bedienbar (Web WEG, BEWEGUNG Nr. 9)
    @MainActor func testSucheOeffnenWegwischen() {
        starten()
        let suche = app.buttons["Suchen"].firstMatch
        XCTAssertTrue(suche.waitForExistence(timeout: 5), "Suchleiste fehlt")
        suche.tap()
        let feld = app.textFields.firstMatch
        XCTAssertTrue(feld.waitForExistence(timeout: 5), "Suche öffnet nicht")
        bild("suche-offen")
        // Tastatur zuerst weg, dann am Griff nach unten
        if app.keyboards.count > 0 { app.swipeDown() }
        bereichWegwischen(ab: 0.45)
        sleep(1)
        // mit Tastatur steht der Bereich höher: dann ein zweites Mal vom oberen Rand
        if feld.exists && feld.isHittable { bild("suche-nach-erstem-wischen"); bereichWegwischen(ab: 0.12); sleep(1) }
        XCTAssertFalse(feld.exists && feld.isHittable, "Suche bleibt nach dem Wegwischen offen")
        XCTAssertTrue(app.buttons["Kartenebenen"].isHittable, "Karte nach dem Schließen nicht bedienbar")
    }
}
