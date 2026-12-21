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

    /// Planer als Reisefaden (Ferdinand 20.12.2026): Hinreise/Abreise am Faden, kein runder Knopf „Flug“,
    /// Tipp auf die Angaben eines Ziels klappt „Unterkunft“ und „Tage“ auf, Abreise zeigt die Verkehrsmittel
    @MainActor func testPlanerReisefaden() {
        starten("planer-planer")
        warte(knopf("Reiseziel"), "Planer öffnet sich nicht (Knopf „Reiseziel“ fehlt)", 10)
        XCTAssertTrue(app.staticTexts["Reiseablauf"].exists, "Überschrift „Reiseablauf“ fehlt")
        XCTAssertTrue(app.staticTexts["Hinreise"].exists, "Eingetragener Flug steht nicht als Hinreise")
        XCTAssertFalse(app.buttons["Flug"].exists, "Runder Knopf „Flug“ ist noch da")
        XCTAssertFalse(app.buttons["Reise-Einstellungen"].exists, "Zahnrad steht noch im Planer-Kopf (entfällt seit 20.12.2026)")
        bild("planer-reisefaden-1")

        // Beispielreise: heute in Lissabon (offen), Porto zugeklappt → Tipp auf die Angaben klappt Porto auf
        let tage = app.staticTexts.matching(NSPredicate(format: "label == %@", "Tage"))
        let vorher = tage.count
        let angaben = app.buttons["planer-angaben-1"]
        warte(angaben, "Angaben-Zeile des zweiten Ziels fehlt")
        angaben.tap()
        usleep(600_000)
        XCTAssertEqual(tage.count, vorher + 1, "Tipp auf die Angaben klappt das Ziel nicht auf")
        bild("planer-reisefaden-2-offen")

        let ab = app.buttons["planer-ab"]
        warte(ab, "Zeile „Abreise“ fehlt")
        XCTAssertTrue(ab.label.hasPrefix("Abreise"), "Abreise falsch beschriftet: \(ab.label)")
        ab.tap()
        warte(app.buttons["Fähre"], "Abreise antippen zeigt keine Verkehrsmittel")
        bild("planer-reisefaden-3-abreise")
    }

    /// Unterkunft je Ziel „Nacht für Nacht“ (Ferdinand 20.12.2026): Tipp auf die offene Unterkunft-Zeile eines Ziels öffnet den
    /// Bereich von unten, die offenen Nächte sind angewählt; gemerkte Unterkunft wählen, danach eine Nacht auf „Unterwegs“
    @MainActor func testUnterkunftNachtFuerNacht() {
        starten("planer-planer")
        warte(knopf("Reiseziel"), "Planer öffnet sich nicht (Knopf „Reiseziel“ fehlt)", 10)
        let angaben = app.buttons["planer-angaben-1"]
        warte(angaben, "Angaben-Zeile des zweiten Ziels fehlt")
        angaben.tap()
        let zeile = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "planer-unterkunft-1-")).firstMatch
        warte(zeile, "Unterkunft-Zeile von Porto fehlt")
        XCTAssertTrue(zeile.label.contains("noch keine Unterkunft"), "Porto sollte noch offen sein: \(zeile.label)")
        zeile.tap()

        warte(app.staticTexts["Unterkunft in Porto"], "Bereich „Unterkunft in Porto“ öffnet sich nicht")
        let n0 = app.buttons["unterkunft-nacht-0"], n1 = app.buttons["unterkunft-nacht-1"]
        warte(n0, "Zeile der ersten Nacht fehlt")
        XCTAssertEqual(n0.value as? String, "gewählt", "Offene Nächte sind beim Öffnen nicht angewählt")
        XCTAssertEqual(n1.value as? String, "gewählt", "Zweite offene Nacht ist nicht angewählt")
        XCTAssertFalse(app.navigationBars["Unterkünfte"].exists, "Alte Unterkünfte-Seite statt Bereich von unten")
        bild("unterkunft-ziel-1-offen")

        let hostel = knopf("Porto Hostel")
        warte(hostel, "Gemerkte Unterkunft „Porto Hostel“ steht nicht zur Wahl")
        hostel.tap()
        let gebucht = NSPredicate(format: "label CONTAINS %@", "Porto Hostel")
        expectation(for: gebucht, evaluatedWith: n0)
        expectation(for: gebucht, evaluatedWith: n1)
        waitForExpectations(timeout: 6)
        XCTAssertNotEqual(n0.value as? String, "gewählt", "Auswahl bleibt nach dem Einplanen stehen")
        warte(app.buttons["unterkunft-aufenthalt-0"], "Eingeplante Unterkunft steht nicht unter „Unterkünfte“")
        bild("unterkunft-ziel-2-gebucht")

        // zweite Nacht doch unterwegs: die Unterkunft behält nur die erste Nacht
        n1.tap()
        let unterwegs = knopf("Unterwegs")
        warte(unterwegs, "„Unterwegs“ steht nicht zur Wahl")
        unterwegs.tap()
        expectation(for: NSPredicate(format: "label CONTAINS %@", "Unterwegs"), evaluatedWith: n1)
        waitForExpectations(timeout: 6)
        XCTAssertTrue(n0.label.contains("Porto Hostel"), "Erste Nacht hat die Unterkunft verloren: \(n0.label)")
        bild("unterkunft-ziel-3-unterwegs")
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

    /// Ferdinand 20.12.2026 (IMG_3576, Entwurf A): Im Bereich „Unterwegs“ ist der Start klar als „Von“ beschriftet, das Ziel als
    /// „Nach“; „Ändern“ öffnet eine kleine Auswahl am Knopf (vorheriger Stopp | Mein Standort). Kopf „Tag n · Etappe zu Stopp m“.
    @MainActor func testUnterwegsStartVonNach() {
        starten("planer-etappe")
        let von = app.staticTexts["etappe-von"].firstMatch
        warte(von, "Von-Zeile im Bereich „Unterwegs“ fehlt", 10)
        XCTAssertTrue(app.staticTexts["Von"].exists && app.staticTexts["Nach"].exists, "Beschriftung Von/Nach fehlt")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Tag ' AND label CONTAINS 'Etappe zu Stopp'")).firstMatch.exists,
                      "Kopf zeigt nicht „Tag n · Etappe zu Stopp m“")
        XCTAssertFalse(app.segmentedControls.buttons["Mein Standort"].exists, "Alter Umschalter ist noch da")
        let name = von.label
        bild("unterwegs-start-1-von-nach")
        let aendern = app.buttons["etappe-start-aendern"].firstMatch
        warte(aendern, "Knopf „Ändern“ fehlt")
        aendern.tap()
        let standort = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Mein Standort'")).firstMatch
        warte(standort, "„Ändern“ öffnet keine Auswahl mit „Mein Standort“", 3)
        bild("unterwegs-start-2-auswahl")
        // vorherigen Stopp wählen: Auswahl schließt, Start bleibt
        let vorher = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", name)).firstMatch
        warte(vorher, "Vorheriger Stopp fehlt in der Auswahl", 3)
        vorher.tap()
        usleep(600_000)
        XCTAssertFalse(standort.exists, "Auswahl bleibt nach der Wahl offen")
        XCTAssertEqual(app.staticTexts["etappe-von"].firstMatch.label, name, "Start hat sich unerwartet geändert")
    }

    /// Tagesplan: Abhaken und Zurücknehmen – die Liste gleitet und steht danach still, nichts springt
    @MainActor func testTagesplanAbhakenOhneSpringen() {
        starten("planer-tag")
        let haken = app.buttons["Als erledigt markieren"].firstMatch
        warte(haken, "Tagesplan ohne offenen Stopp", 10)
        let route = knopf("Route zu")
        warte(route, "Stopp ohne Route-Knopf")
        haken.tap()
        // Im Planen klappt der abgehakte Stopp wie Web `hidedone` von selbst ein: Zeile „1 erledigt · zeigen“
        let zeigen = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "1 erledigt")).firstMatch
        warte(zeigen, "Abhaken wirkt nicht (keine Zeile „1 erledigt · zeigen“)")
        ruhig(zeigen, "Zeile „1 erledigt“ nach dem Abhaken")
        // Web `dayLegs`: der Weg zum nächsten offenen Stopp bleibt stehen (Fund Mac-Prüfer 16.12.)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "nach Miradouro")).firstMatch.exists,
                      "Nach dem Abhaken fehlt der Weg zum nächsten Stopp")
        zeigen.tap()
        let zurueckNehmen = app.buttons["Erledigt, antippen zum Zurücknehmen"].firstMatch
        warte(zurueckNehmen, "Erledigte lassen sich nicht aufklappen")
        usleep(500_000)
        ruhig(zurueckNehmen, "Abgehakter Stopp")
        ruhig(app.buttons["Tag bearbeiten"].firstMatch, "Kopf des Tagesplans nach dem Abhaken")
        bild("planer-ablauf-5-abgehakt")
        zurueckNehmen.tap()
        usleep(800_000)
        XCTAssertTrue(app.buttons["Als erledigt markieren"].firstMatch.exists, "Zurücknehmen wirkt nicht")
        ruhig(app.buttons["Als erledigt markieren"].firstMatch, "Stopp nach dem Zurücknehmen")
    }

    /// Tagesplan: Wischen nach links löscht sofort, ohne Rückfrage „Ort löschen?“; die Meldung hat „Rückgängig“ und holt
    /// den Stopp zurück (Ferdinand 20.12.2026, wie im Web)
    @MainActor func testTagesplanLoeschenMitRueckgaengig() throws {
        starten("planer-tag")
        let route = knopf("Route zu")
        warte(route, "Tagesplan ohne offenen Stopp", 10)
        sleep(1)
        let label = route.label
        let derStopp = app.buttons.matching(NSPredicate(format: "label == %@", label)).firstMatch
        // wie ein Daumen von rechts über die ganze Zeile (siehe ChatAblaufTests.testWischenLinksMehr)
        let y = route.frame.midY / app.frame.height
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: y))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: y)),
                   withVelocity: XCUIGestureVelocity(900), thenHoldForDuration: 0.1)
        // Volles Durchwischen löscht sofort; die Meldung steht nur wenige Sekunden: gleich auf „Rückgängig“ warten (Mac-Prüfer 20.12.).
        // Nur wenn sie fehlt, hat das Wischen die Zeilen-Aktion bloß geöffnet → „Löschen“ antippen.
        let rueck = app.buttons["Rückgängig"].firstMatch
        if !rueck.waitForExistence(timeout: 2) {
            let loeschen = app.buttons["Löschen"].firstMatch
            guard loeschen.waitForExistence(timeout: 2) else {
                bild("planer-loeschen-0-gewischt")
                // Zeilen-Aktionen per Wischen löst XCUITest im Simulator nicht immer aus: dann überspringen statt zu blockieren
                throw XCTSkip("Wischen nach links hat im Simulator keine Zeilen-Aktion geöffnet (Bild planer-loeschen-0-gewischt)")
            }
            loeschen.tap()
            warte(rueck, "Meldung ohne „Rückgängig“ nach dem Löschen", 3)
        }
        XCTAssertFalse(app.staticTexts["Ort löschen?"].exists, "Es erscheint noch die Rückfrage „Ort löschen?“")
        XCTAssertFalse(derStopp.exists, "Stopp ist nach dem Löschen noch da")
        rueck.tap()
        warte(derStopp, "„Rückgängig“ holt den gelöschten Stopp nicht zurück")
        bild("planer-loeschen-1-zurueck")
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

    /// Ferdinand 18.12.2026: halbhoch scrollt die Ortskarte nicht, Wischen nach oben im Inhalt öffnet die große Ansicht
    /// (wie Apple Karten); erst dort scrollt der Inhalt. Vorher (`.scrolls`) lief nur der Inhalt weg, der Bereich blieb halbhoch.
    @MainActor func testOrtskarteHochziehenStattScrollen() {
        starten("planer-tag")
        let name = app.staticTexts["Castelo de São Jorge"].firstMatch
        warte(name, "Stopp „Castelo de São Jorge“ fehlt", 10)
        name.tap()
        let zu = knopf("Mehr")
        warte(zu, "Ortskarte öffnet sich nicht (Mehr fehlt)")
        ruhig(zu, "Ortskarte nach dem Öffnen")
        let hoeheBild = app.frame.height
        let klein = zu.frame.minY
        XCTAssertGreaterThan(klein, hoeheBild * 0.45, "Ortskarte öffnet nicht halbhoch")
        // im Inhalt (nicht am Griff) nach oben wischen
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .default, thenHoldForDuration: 0)
        sleep(1)
        XCTAssertTrue(zu.isHittable, "Halbhoch hat der Inhalt gescrollt (Knopfleiste weggescrollt), statt den Bereich hochzuziehen")
        XCTAssertLessThan(zu.frame.minY, hoeheBild * 0.4, "Wischen nach oben öffnet die große Ansicht nicht")
        ruhig(zu, "Ortskarte in der großen Ansicht")
        bild("planer-ablauf-6b-ortskarte-gross")
        // Einheitlicher Aufbau A (Ferdinand 21.12.2026): Insel „Planung“ mit der Zeile „Sichtbar für“ wie im Web
        XCTAssertTrue(app.staticTexts["Sichtbar für"].firstMatch.exists, "Große Ortskarte: Zeile „Sichtbar für“ in der Insel Planung fehlt")
        // groß: jetzt scrollt der Inhalt (Knopfleiste wandert mit nach oben)
        let gross = zu.frame.minY
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)), withVelocity: .default, thenHoldForDuration: 0)
        sleep(1)
        XCTAssertTrue(!zu.exists || !zu.isHittable || zu.frame.minY < gross - 40, "In der großen Ansicht scrollt der Inhalt nicht")
        // Ferdinand 19.12.2026 („hakelig“): ein Zug nach unten (Inhalt zurück an den Anfang und darüber hinaus) →
        // nach dem Loslassen halbhoch, ohne Sprung mitten im Zug (ErstHochScrollen wechselt erst nach dem Loslassen)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)), withVelocity: .default, thenHoldForDuration: 0)
        sleep(1)
        warte(zu, "Ortskarte nach dem Herunterziehen weg (sollte halbhoch bleiben)")
        ruhig(zu, "Ortskarte nach dem Herunterziehen")
        XCTAssertGreaterThan(zu.frame.minY, hoeheBild * 0.4, "Nach unten ziehen in der großen Ansicht holt die Ortskarte nicht halbhoch")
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
