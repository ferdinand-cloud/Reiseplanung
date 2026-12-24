import XCTest

/// Rundgang „Was kann Yovamo?“ (24.12.2026): Karten, Auswahl, „Selbst ausprobieren“ auf echten Seiten und zurück an dieselbe Karte.
/// Start ohne Firebase: `-vorschau rundgang` bzw. `rundgang-probe-<ziel>`. Die Bilder `probe-…` sind die Vorlage für die Karten.
final class RundgangAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws { continueAfterFailure = true }

    @MainActor private func starten(_ name: String) {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", name]
        app.launch()
    }

    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    @MainActor private func text(_ t: String) -> XCUIElement { app.staticTexts[t].firstMatch }

    @MainActor private func erwarte(_ t: String, _ was: String) {
        XCTAssertTrue(text(t).waitForExistence(timeout: 8), "\(was): „\(t)“ fehlt")
        usleep(600_000)   // Übergang zu Ende
    }

    @MainActor private func tippe(_ x: CGFloat) { app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: 0.3)).tap() }

    @MainActor private func bisZurErstenKarte() {
        starten("rundgang")
        erwarte("Reisen mit den Tipps deiner Freunde", "Start")
        app.buttons["Zeig mir, wie es geht"].tap()
        erwarte("Was hast du als Nächstes vor?", "Auswahl")
    }

    /// Willkommen, Auswahl, Tipp rechts und links, „Mehr dazu“, nach unten wischen schließt
    @MainActor func testKartenAblauf() {
        starten("rundgang")
        erwarte("Reisen mit den Tipps deiner Freunde", "Start")
        sleep(1)
        bild("rundgang-willkommen")
        app.buttons["Zeig mir, wie es geht"].tap()
        erwarte("Was hast du als Nächstes vor?", "Auswahl")
        bild("rundgang-auswahl")
        tippe(0.9)
        XCTAssertTrue(text("Was hast du als Nächstes vor?").exists, "Auswahl lässt sich ohne Antwort überspringen")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Eine Reise planen'")).firstMatch.tap()
        erwarte("Eine Reise in Sekunden", "Weg Planen")
        bild("rundgang-karte")
        app.buttons["Mehr dazu"].tap()
        erwarte("Der Planer", "Mehr dazu")
        tippe(0.1)
        erwarte("Eine Reise in Sekunden", "Tipp links")
        tippe(0.9)
        erwarte("Der Planer", "Tipp rechts")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.85)), withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(text("Rundgang geschlossen").waitForExistence(timeout: 5), "Wischen nach unten schließt nicht")
        XCTAssertFalse(text("Der Planer").exists)
    }

    /// Echte Seite öffnen und zurück: gleiche Karte
    @MainActor func testAusprobierenUndZurueck() {
        bisZurErstenKarte()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Ich bin gerade unterwegs'")).firstMatch.tap()
        erwarte("Heute auf einen Blick", "Weg Unterwegs")
        app.buttons["Selbst ausprobieren"].tap()
        let zurueck = app.buttons["rundgangZurueck"]
        XCTAssertTrue(zurueck.waitForExistence(timeout: 10), "Band der Beispielreise fehlt")
        sleep(3)
        bild("rundgang-heute")
        zurueck.tap()
        erwarte("Heute auf einen Blick", "Zurück zum Rundgang")
    }

    /// Bereich von unten schließen führt zurück in den Rundgang
    @MainActor func testBereichSchliessenFuehrtZurueck() {
        bisZurErstenKarte()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Eine Reise planen'")).firstMatch.tap()
        erwarte("Eine Reise in Sekunden", "Weg Planen")
        app.buttons["Selbst ausprobieren"].tap()
        let zu = app.buttons["Schließen"].firstMatch
        XCTAssertTrue(zu.waitForExistence(timeout: 10), "Neue Reise öffnet nicht")
        sleep(1)
        zu.tap()
        erwarte("Eine Reise in Sekunden", "Bereich geschlossen")
    }

    /// Ende: Beispielreise frei ansehen, „Beenden“ schließt
    @MainActor func testSchlussUndFreiAnsehen() {
        starten("rundgang-schluss")
        erwarte("Bereit für deine Reise?", "Schluss")
        sleep(1)
        bild("rundgang-schluss")
        app.buttons["Beispielreise weiter ansehen"].tap()
        let ende = app.buttons["rundgangZurueck"]
        XCTAssertTrue(ende.waitForExistence(timeout: 10), "Beispielreise öffnet nicht")
        sleep(3)
        bild("rundgang-frei")
        for t in ["Reise", "Entdecken", "Chats"] {
            app.tabBars.buttons[t].firstMatch.tap()
            sleep(1)
            bild("rundgang-frei-\(t)")
        }
        ende.tap()
        XCTAssertTrue(text("Rundgang geschlossen").waitForExistence(timeout: 5), "Beenden schließt nicht")
    }

    // MARK: jede Stelle „Selbst ausprobieren“ (vier Tests, damit ein Fehler nicht alle Bilder kostet)

    /// `sichtbar`: Text, an dem man die richtige Seite erkennt (Anfang der Beschriftung)
    @MainActor private func proben(_ l: [(ziel: String, sichtbar: String)]) {
        for p in l {
            starten("rundgang-probe-" + p.ziel)
            let e = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS[c] %@", p.sichtbar)).firstMatch
            XCTAssertTrue(e.waitForExistence(timeout: 12), "\(p.ziel): „\(p.sichtbar)“ fehlt")
            sleep(p.ziel.hasPrefix("karte") || p.ziel == "heute" || p.ziel == "ortskarte" ? 4 : 2)
            bild("probe-" + p.ziel)
            if p.ziel == "sichtbarkeit" {   // Auswahl Privat, Reise, Freunde, Alle für die Karte im Rundgang
                app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Sichtbarkeit'")).firstMatch.tap()
                sleep(1)
                bild("probe-sichtbarkeit-menue")
            }
        }
    }

    @MainActor func testProbenPlanen() {
        proben([("neuereise", "Neue Reise"), ("planer", "Boston"), ("unterkuenfte", "Hotel am Washington Square"), ("flug", "Frankfurt"),
                ("kartetag", "New York"), ("kartesuche", "Suche"), ("tagesplan", "High Line"), ("etappe", "Zu Fuß"), ("platzhalter", "Katz")])
    }

    @MainActor func testProbenUnterwegs() {
        proben([("heute", "Als Nächstes"), ("ortskarte", "High Line"), ("ortfotos", "Brooklyn Bridge"), ("offline", "Offline verfügbar"),
                ("einladen", "Einladen"), ("reisechat", "Joe"), ("abrechnung", "Unterkunft New York"), ("freundekarte", "New York")])
    }

    @MainActor func testProbenTeilen() {
        proben([("rueckblick", "Brooklyn Bridge"), ("sichtbarkeit", "Brooklyn Bridge"), ("story", "Teilen"), ("bewerten", "Central Park"),
                ("entdecken", "Hannah"), ("ziele", "Lissabon"), ("ankuendigen", "Freunde"), ("freunde", "Jonas")])
    }

    @MainActor func testProbenBeobachter() {
        proben([("beobachterstart", "Hannah"), ("beobachtertag", "High Line"), ("beobachterfoto", "Brooklyn Bridge"),
                ("beobachtermitteilungen", "Gefällt mir"), ("beobachtermerken", "Für meine Reisen merken")])
    }
}
