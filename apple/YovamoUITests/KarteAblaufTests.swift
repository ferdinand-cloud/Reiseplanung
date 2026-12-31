import XCTest

/// Oberflächentests Karte (Thread „iPhone-Karte und Grundgerüst angleichen“, 16.12.2026): Abläufe, die Bilder allein nicht
/// zeigen – Bereich über Bereich öffnen und wieder schließen, ohne dass etwas hängen bleibt.
/// Start mit Beispielreise ohne Firebase: `-vorschau karte` (Vorschau/Vorschau.swift › KartenVorschau).
final class KarteAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    @MainActor private func starten(extra: [String] = []) {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "karte"] + extra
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

    /// Bereich von unten nach unten wegwischen: Start knapp über dem × des obersten Bereichs (dort liegt der Griff),
    /// ohne × an der Stelle `y` (Anteil der Höhe)
    @MainActor private func bereichWegwischen(ab y: CGFloat) {
        let fenster = app.windows.firstMatch.frame
        let x = app.buttons.matching(NSPredicate(format: "label == 'Schließen'")).allElementsBoundByIndex
            .filter { $0.exists && $0.isHittable }
            .max { $0.frame.minY < $1.frame.minY }
        let startY = x.map { max(0, $0.frame.minY - 6) } ?? fenster.height * y
        let von = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: fenster.width / 2, dy: startY))
        let bis = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: fenster.width / 2, dy: fenster.height - 8))
        von.press(forDuration: 0.1, thenDragTo: bis, withVelocity: .default, thenHoldForDuration: 0)
    }

    /// Antippen; kommt der Tipp nicht an (Glas-Knopf, Karte lädt noch), nach kurzer Pause ein längerer Druck
    /// Farbe eines Bildpunkts der Aufnahme (Lage in Punkten), auf 8 Stufen je Kanal gerundet
    private func farbe(_ bild: UIImage, x: CGFloat, y: CGFloat) -> [Int] {
        guard let cg = bild.cgImage else { return [] }
        var p = [UInt8](repeating: 0, count: 4)
        guard let k = CGContext(data: &p, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return [] }
        let m = bild.scale
        k.draw(cg, in: CGRect(x: -x * m, y: -(CGFloat(cg.height) - y * m - 1), width: CGFloat(cg.width), height: CGFloat(cg.height)))
        return p.prefix(3).map { Int($0) / 8 }
    }

    @MainActor private func tippen(_ e: XCUIElement, bis ziel: XCUIElement, name: String) -> Bool {
        e.tap()
        if ziel.waitForExistence(timeout: 4) { return true }
        bild("\(name)-erster-tipp")
        e.press(forDuration: 0.2)
        return ziel.waitForExistence(timeout: 6)
    }

    /// Karten-Menü › ÖPNV ⌄ öffnet den zweiten Bereich (Web lfOpen), Alle/Keine wirken, Wegwischen führt zurück ins Karten-Menü
    @MainActor func testKartenMenueFilterBereich() {
        starten()
        let ebenen = app.buttons["Kartenebenen"].firstMatch
        let kopf = app.staticTexts.matching(NSPredicate(format: "label == 'Auf der Karte' OR label == '3D-Ansicht'")).firstMatch
        let ok = tippen(ebenen, bis: kopf, name: "karten-menue")
        bild("karten-menue-offen")
        XCTAssertTrue(ok, "Karten-Menü öffnet nicht")
        let knopf = app.buttons["Verkehrsmittel auswählen"].firstMatch
        XCTAssertTrue(knopf.waitForExistence(timeout: 3), "⌄ am ÖPNV-Knopf fehlt")
        knopf.tap()
        XCTAssertTrue(app.staticTexts["Verkehrsmittel"].waitForExistence(timeout: 5), "Filter-Bereich ÖPNV öffnet nicht")
        XCTAssertTrue(app.buttons["Keine"].exists, "„Keine“ fehlt")
        bild("oepnv-filter")
        // Ein Grund ohne harte Kante (Ferdinand 20.12.2026, IMG_3583): der Rand links neben dem weißen Block hat dieselbe
        // Farbe wie der Kopf (vorher Kopf grau, Scrollfläche weiß); „Alle · Keine“ stehen in der Zeile der Überschrift
        let ueberschrift = app.staticTexts["Verkehrsmittel"].firstMatch.frame, keine = app.buttons["Keine"].firstMatch.frame
        let zeile = app.staticTexts["U-Bahn"].firstMatch
        if zeile.exists {
            let aufnahme = XCUIScreen.main.screenshot().image
            // Kopf: knapp über der Überschrift; Rand: links neben dem Block auf Höhe der ersten Zeile (Block beginnt 16 pt im Blatt)
            let kopfFarbe = farbe(aufnahme, x: 18, y: ueberschrift.minY - 24), randFarbe = farbe(aufnahme, x: 18, y: zeile.frame.midY)
            XCTAssertEqual(kopfFarbe, randFarbe, "Kopf und Inhalt des ÖPNV-Bereichs haben verschiedene Gründe (harte Kante)")
        }
        XCTAssertLessThan(abs(ueberschrift.midY - keine.midY), 8, "„Alle · Keine“ stehen nicht neben der Überschrift")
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
        // Entwurf B (Ferdinand 20.12.2026): „Alle · n ›“ steht rechts im Kopf der Karte „Wechseln“, nicht als Kapsel darunter
        let alle = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Alle Reisen'")).firstMatch
        if alle.exists {
            XCTAssertLessThan(abs(alle.frame.midY - app.staticTexts["Wechseln"].frame.midY), 12, "„Alle · n“ nicht im Kopf von „Wechseln“")
            XCTAssertGreaterThan(alle.frame.minX, app.staticTexts["Wechseln"].frame.maxX, "„Alle · n“ nicht rechts neben „Wechseln“")
        }
        bild("reise-menue")
        bereichWegwischen(ab: 0.49)
        sleep(1)
        if app.staticTexts["Wechseln"].exists { bild("reise-menue-nach-wischen"); bereichWegwischen(ab: 0.49); sleep(1) }
        XCTAssertFalse(app.staticTexts["Wechseln"].exists, "Reise-Menü bleibt nach dem Wegwischen offen")
        XCTAssertTrue(app.buttons["Kartenebenen"].isHittable, "Karte nach dem Schließen nicht bedienbar")
    }

    /// Ferdinand 20.12.2026 (IMG_3586): Planer/Übersicht aus dem Reise-Menü fahren von rechts ÜBER das Menü; Zurück
    /// (‹ und Wischen vom linken Rand) zeigt das Menü sofort wieder, es fährt nicht erst neu von unten hoch
    @MainActor func testReiseMenueSeiteZurueckMenueSofortDa() {
        starten()
        let reise = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Reise:'")).firstMatch
        XCTAssertTrue(reise.waitForExistence(timeout: 5), "Reise-Kapsel fehlt")
        reise.tap()
        let wechseln = app.staticTexts["Wechseln"]
        XCTAssertTrue(wechseln.waitForExistence(timeout: 5), "Reise-Menü öffnet nicht")
        // Ferdinand 20.12.2026 (IMG_3597): nur noch drei Kreise Planer · Übersicht · Reisechat
        XCTAssertTrue(app.buttons["Übersicht"].exists, "Kreis „Übersicht“ fehlt im Reise-Menü")
        for weg in ["Einstellungen", "Erlebt", "Ankündigen"] {
            XCTAssertFalse(app.buttons[weg].exists, "Kreis „\(weg)“ ist noch im Reise-Menü")
        }
        // 1) Planer, zurück per ‹
        app.buttons["Planer"].firstMatch.tap()
        let zurueck = app.buttons["Zurück"].firstMatch
        XCTAssertTrue(app.buttons["Reiseziel"].firstMatch.waitForExistence(timeout: 5), "Planer öffnet nicht")
        bild("menue-planer-offen")
        XCTAssertTrue(zurueck.waitForExistence(timeout: 3), "‹ im Planer fehlt")
        zurueck.tap()
        XCTAssertTrue(wechseln.waitForExistence(timeout: 1.5), "nach ‹ ist das Reise-Menü nicht sofort da")
        bild("menue-nach-planer")
        // 2) Übersicht (Reiseseite), zurück per Wischen vom linken Rand
        app.buttons["Übersicht"].firstMatch.tap()
        XCTAssertTrue(zurueck.waitForExistence(timeout: 5), "Übersicht (Reiseseite) öffnet nicht")
        sleep(1)
        XCTAssertFalse(wechseln.isHittable, "Übersicht liegt nicht über dem Menü")
        bild("menue-uebersicht-offen")
        let fenster = app.windows.firstMatch.frame
        let von = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 6, dy: fenster.height * 0.5))
        let bis = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: fenster.width * 0.9, dy: fenster.height * 0.5))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
        XCTAssertTrue(wechseln.waitForExistence(timeout: 1.5), "nach dem Zurückwischen ist das Reise-Menü nicht da")
        sleep(1)
        XCTAssertTrue(wechseln.isHittable, "Reise-Menü nach dem Zurückwischen nicht bedienbar")
        bild("menue-nach-uebersicht")
    }

    /// Tageslinie antippen → kompakter Plan (Web kvPlan); Etappe aufklappen zeigt Auge (Web legvis);
    /// Auge blendet die Etappe aus und wieder ein; × schließt die Insel, die Tageslinie ist wieder da
    @MainActor func testKompakterPlanEtappeAuge() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        let etappe = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Etappe '")).firstMatch
        XCTAssertTrue(tippen(stopp, bis: etappe, name: "plan"), "Kompakter Plan mit Etappe öffnet nicht")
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

    /// Fehler 19.12.2026 (IMG_3520/3521): offene Tagesleiste ließ sich nicht scrollen, ein Versuch hob eine Zeile blau an
    /// und sie blieb so. Jetzt: schnelles Wischen über die Zeilen hebt nichts an; halten + ziehen setzt den Stopp wie im Web
    /// in die Lücke (schwebende Karte „wird Stopp n“), danach ist nichts mehr angehoben.
    @MainActor func testTagesleisteScrollenUndVerschieben() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        let namen = app.staticTexts.matching(identifier: "kplan-name")
        XCTAssertTrue(tippen(stopp, bis: namen.firstMatch, name: "leiste"), "Tagesleiste öffnet nicht")
        let schwebend = app.descendants(matching: .any)["kplan-schwebend"]
        func reihe() -> [XCUIElement] { namen.allElementsBoundByIndex.filter { $0.exists }.sorted { $0.frame.minY < $1.frame.minY } }
        let z = reihe()
        XCTAssertGreaterThanOrEqual(z.count, 2, "zu wenige Stopps in der Beispielreise")
        // Scrollen: Finger kurz auf, sofort ziehen → darf nichts anheben
        let unten = z.last!.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let oben = z.first!.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        unten.press(forDuration: 0.05, thenDragTo: oben, withVelocity: .fast, thenHoldForDuration: 0)
        sleep(1)
        XCTAssertFalse(schwebend.exists, "Wischen über die Leiste hebt eine Zeile an")
        bild("leiste-0-gescrollt")
        // Verschieben: zweiten Stopp halten und über die Mitte des ersten ziehen (Karte hebt an der Stelle der Zeile ab, Ferdinand 19.12.)
        let r = reihe()
        let erster = r[0].label, zweiter = r[1].label
        let von = r[1].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let bis = r[0].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).withOffset(CGVector(dx: 0, dy: -20))
        // gleich nach dem Anheben: Karte liegt auf der Zeile (nicht darüber)
        von.press(forDuration: 0.6)
        XCTAssertFalse(schwebend.exists, "Ohne Ziehen bleibt nach dem Loslassen etwas angehoben")
        XCTAssertEqual(reihe().first?.label, erster, "Halten ohne Bewegung hat die Reihenfolge geändert")
        von.press(forDuration: 0.6, thenDragTo: bis, withVelocity: .slow, thenHoldForDuration: 0.3)
        sleep(1)
        XCTAssertFalse(schwebend.exists, "Nach dem Loslassen schwebt noch eine Zeile")
        let n = reihe()
        bild("leiste-1-verschoben")
        XCTAssertEqual(n.first?.label, zweiter, "Stopp wurde nicht an die erste Stelle gesetzt")
        XCTAssertEqual(n.dropFirst().first?.label, erster, "Früherer erster Stopp steht nicht an zweiter Stelle")
    }

    /// Tagesleiste ohne Menü (Ferdinand 20.12.2026, IMG_3571): Wischen wie im Tagesplan. Rechts → links löscht sofort,
    /// links → rechts legt zurück in Gemerkt, Herausziehen ebenso; immer ohne Nachfrage, mit „Rückgängig“ in der Meldung.
    /// Platzhalter: nach rechts passiert nichts, nach links wird er gelöscht. Beispielreise heute: zwei Stopps + „Abendessen“.
    @MainActor func testTagesleisteWischenOhneMenue() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        let namen = app.staticTexts.matching(identifier: "kplan-name")
        XCTAssertTrue(tippen(stopp, bis: namen.firstMatch, name: "wischen-leiste"), "Tagesleiste öffnet nicht")
        func reihe() -> [String] { namen.allElementsBoundByIndex.filter { $0.exists }.sorted { $0.frame.minY < $1.frame.minY }.map(\.label) }
        func zeile(_ n: String) -> XCUIElement { namen.matching(NSPredicate(format: "label == %@", n)).firstMatch }
        let anfang = reihe()
        XCTAssertGreaterThanOrEqual(anfang.count, 3, "Beispielreise: zwei Stopps und ein Platzhalter erwartet")
        let erster = anfang[0], zweiter = anfang[1], platzhalter = "Abendessen"
        XCTAssertTrue(anfang.contains(platzhalter), "Platzhalter „Abendessen“ fehlt in der Leiste")
        let rueck = app.buttons["Rückgängig"].firstMatch
        // seitlich über die Zeile: nach links von rechts innen (190 pt neben dem Namensanfang), nach rechts vom Namensanfang aus
        func wischen(_ n: String, links: Bool) {
            let a = zeile(n).coordinate(withNormalizedOffset: CGVector(dx: 0, dy: 0.5)).withOffset(CGVector(dx: links ? 190 : 4, dy: 0))
            a.press(forDuration: 0.05, thenDragTo: a.withOffset(CGVector(dx: links ? -185 : 185, dy: 0)),
                    withVelocity: .default, thenHoldForDuration: 0.15)
        }
        func zurueck(_ n: String, _ was: String) {
            XCTAssertTrue(zeile(n).waitForNonExistence(timeout: 4), "\(was): „\(n)“ steht noch in der Leiste")
            // erst „Rückgängig“ suchen und antippen, dann die langsamen Abfragen: im GitHub-Simulator dauerten die Abfragen so lange,
            // dass die Meldung (7 s) schon weg war (20.12.2026: „Meldung ohne Rückgängig“ bzw. Tipp ins Leere)
            XCTAssertTrue(rueck.waitForExistence(timeout: 4), "\(was): Meldung ohne „Rückgängig“")
            XCTAssertFalse(app.staticTexts["Ort löschen?"].exists, "\(was): es erscheint noch eine Rückfrage")
            bild("wischen-\(was)")
            rueck.tap()
            XCTAssertFalse(app.buttons["entfernen-loeschen"].exists, "\(was): das Menü von unten erscheint noch")
            XCTAssertTrue(zeile(n).waitForExistence(timeout: 5), "\(was): „Rückgängig“ holt „\(n)“ nicht zurück")
            sleep(1)
            XCTAssertEqual(reihe(), anfang, "\(was): nach „Rückgängig“ stimmt die Reihenfolge nicht")
            // Meldung ist weg, bevor der nächste Schritt wieder auf „Rückgängig“ wartet
            _ = rueck.waitForNonExistence(timeout: 8)
        }
        // 1. rechts → links: sofort gelöscht
        wischen(zweiter, links: true)
        zurueck(zweiter, "loeschen")
        // 2. links → rechts: zurück in Gemerkt
        wischen(zweiter, links: false)
        zurueck(zweiter, "gemerkt")
        // 3. Platzhalter: nach rechts passiert nichts, nach links gelöscht
        wischen(platzhalter, links: false)
        sleep(1)
        XCTAssertEqual(reihe(), anfang, "Platzhalter lässt sich nach rechts wegwischen")
        XCTAssertFalse(rueck.exists, "Wischen nach rechts auf dem Platzhalter löst etwas aus")
        wischen(platzhalter, links: true)
        zurueck(platzhalter, "platzhalter")
        // 4. halten und aus der Leiste herausziehen: zurück in Gemerkt
        let von = zeile(erster).coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let fenster = app.windows.firstMatch.frame
        let draussen = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: fenster.width - 24, dy: zeile(erster).frame.midY))
        von.press(forDuration: 0.6, thenDragTo: draussen, withVelocity: .slow, thenHoldForDuration: 0.3)
        zurueck(erster, "herausziehen")
    }

    /// Weg lenken (Ferdinand 20.12.2026): erneuter Tipp auf einen gesetzten Wegpunkt löscht ihn nicht sofort, sondern zeigt
    /// zwei Kreise um den Punkt: Mülleimer (rot) links vom Punkt, × rechts davon (Web viaAskOpen, IMG_3570)
    @MainActor func testWegpunktLoeschenMitKreisen() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "karte-wegpunkte"]
        app.launch()
        let fertig = app.buttons["Fertig"].firstMatch
        XCTAssertTrue(fertig.waitForExistence(timeout: 15), "Wählmodus „Weg lenken“ startet nicht")
        sleep(3)   // Karte zoomt auf die Etappe
        let stelle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.62))
        let wenige = app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'um ihn zu löschen'")).firstMatch
        let marke = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Wegpunkt'")).firstMatch
        if !marke.exists {
            stelle.tap()
            XCTAssertTrue(wenige.waitForExistence(timeout: 5), "Tipp auf die Karte setzt keinen Wegpunkt")
        }
        sleep(1)
        func antippen() { if marke.exists && marke.isHittable { marke.tap() } else { stelle.tap() } }
        let muell = app.buttons["wegpunkt-loeschen"], kreuz = app.buttons["wegpunkt-abbrechen"]
        antippen()
        XCTAssertTrue(muell.waitForExistence(timeout: 5), "Tipp auf den Wegpunkt zeigt keinen Mülleimer")
        XCTAssertTrue(kreuz.exists, "× fehlt")
        XCTAssertLessThan(muell.frame.midX, kreuz.frame.midX, "Mülleimer steht nicht links vom ×")
        if marke.exists {
            // Punkt mittig zwischen den Kreisen (IMG_3570): Mülleimer links vom Punkt, × rechts davon
            XCTAssertLessThan(muell.frame.maxX, marke.frame.midX, "Mülleimer steht nicht links vom Wegpunkt")
            XCTAssertGreaterThan(kreuz.frame.minX, marke.frame.midX, "× steht nicht rechts vom Wegpunkt")
        }
        bild("wegpunkt-0-kreise")
        kreuz.tap()
        XCTAssertTrue(muell.waitForNonExistence(timeout: 4), "× schließt die Kreise nicht")
        XCTAssertTrue(wenige.exists, "× hat den Wegpunkt gelöscht")
        XCTAssertTrue(fertig.exists, "× beendet den Wählmodus")
        antippen()
        XCTAssertTrue(muell.waitForExistence(timeout: 5), "Kreise kommen beim zweiten Tipp nicht")
        muell.tap()
        XCTAssertTrue(muell.waitForNonExistence(timeout: 4), "Mülleimer schließt die Kreise nicht")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS 'Wegpunkt gelöscht'")).firstMatch.waitForExistence(timeout: 4),
                      "Meldung „Wegpunkt gelöscht“ fehlt")
        XCTAssertTrue(fertig.exists, "Löschen beendet den Wählmodus")
        bild("wegpunkt-1-geloescht")
    }

    /// Analyse 31.12.2026: Karte hinter einem offenen Bereich gedrückt halten tat nichts, „Markierter Punkt“ kam erst nach dem Schließen.
    /// Jetzt macht der Bereich Platz und kommt danach zurück
    @MainActor func testMarkierenBeiOffenemBereich() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "karte-gemerkt"]
        app.launch()
        let gemerkt = app.buttons["Gemerkt"].firstMatch
        XCTAssertTrue(gemerkt.waitForExistence(timeout: 15), "Bereich „Gemerkt“ öffnet nicht")
        sleep(3)
        // freie Kartenstellen oben; trifft das Halten einen eigenen Punkt, die nächste nehmen
        let titel = app.staticTexts["Markierter Punkt"].firstMatch
        for (x, y) in [(0.62, 0.22), (0.8, 0.3), (0.45, 0.17)] where !titel.exists {
            app.coordinate(withNormalizedOffset: CGVector(dx: x, dy: y)).press(forDuration: 1.1)
            _ = titel.waitForExistence(timeout: 4)
        }
        bild("markieren-bei-bereich")
        XCTAssertTrue(titel.exists, "Halten auf der Karte zeigt bei offenem Bereich keinen markierten Punkt")
    }

    /// Ferdinand 20.12.2026: Ort in der Tagesleiste antippen öffnet die Ortskarte, die Karte zoomt aber nicht hin.
    /// Jetzt: mindestens Zoom 16 und der Punkt liegt frei über der Ortskarte (Mac-Prüfung: vorher y 437 unter Oberkante 415, Zoom 15,64)
    @MainActor func testOrtAusTagesleisteZoomtUndBleibtSichtbar() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        let namen = app.staticTexts.matching(identifier: "kplan-name")
        XCTAssertTrue(tippen(stopp, bis: namen.firstMatch, name: "ort-zoom"), "Tagesleiste öffnet nicht")
        namen.element(boundBy: min(1, namen.count - 1)).tap()
        let lage = app.descendants(matching: .any)["karte-ort-lage"]
        XCTAssertTrue(lage.waitForExistence(timeout: 5), "Messpunkt fehlt")
        let ende = Date().addingTimeInterval(8)
        var wert = ""
        while Date() < ende {
            wert = (lage.value as? String) ?? ""
            if !wert.isEmpty { break }
            usleep(300_000)
        }
        bild("ort-aus-tagesleiste")
        let t = wert.split(separator: ";").compactMap { Double($0) }
        XCTAssertEqual(t.count, 3, "Keine Lage gemessen: \(wert)")
        guard t.count == 3 else { return }
        XCTAssertGreaterThan(t[1], 0, "Ortskarte nicht offen: \(wert)")
        XCTAssertLessThan(t[0], t[1] - 16, "Punkt liegt unter der Ortskarte: \(wert)")
        XCTAssertGreaterThan(t[0], 100, "Punkt liegt unter der Kopfleiste: \(wert)")
        XCTAssertGreaterThanOrEqual(t[2], 15.9, "Karte zoomt nicht hinein: \(wert)")
    }

    /// Erledigte Stopps als blasser Stapel oben in der Tagesleiste (Ferdinand 20.12.2026, Entwurf A): Antippen öffnet den Plan
    /// (kein Fächer, IMG_3574), der Stapel rollt mit der Linie weg (nicht oben fest)
    @MainActor func testErledigteGestapeltRolltMit() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "karte-erledigt"]
        app.launch()
        XCTAssertTrue(app.buttons["Kartenebenen"].waitForExistence(timeout: 15), "Kartenseite erscheint nicht")
        sleep(2)
        let stapel = app.buttons["tageslinie-erledigt"]
        XCTAssertTrue(stapel.waitForExistence(timeout: 5), "Kein Stapel der erledigten Stopps")
        XCTAssertEqual(stapel.label, "2 erledigte Stopps")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch.exists, "Erledigter Stopp steht noch einzeln in der Linie")
        XCTAssertFalse(app.buttons["Erledigte zuklappen"].exists, "Fächer gibt es nicht mehr")
        // Rollen mit festen Wegen über die Linie (kurzes Wischen auf einem Kreis zählte als Tipp, Mac-Prüfung 20.12.2026).
        // Die Leiste darf beim Öffnen schon zum nächsten Stopp gerollt sein: der Stapel ist der Anfang der Liste.
        let x = stapel.frame.midX
        func ziehen(_ dy: CGFloat) {
            // in der Mitte der Linie (Bildschirmmitte), weg von Kopfleiste und Plus
            let mitte = app.frame.height * 0.5
            let a = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: dy > 0 ? mitte - 90 : mitte + 90))
            a.press(forDuration: 0.05, thenDragTo: a.withOffset(CGVector(dx: 0, dy: dy)))
            sleep(1)
        }
        ziehen(160)
        XCTAssertTrue(stapel.isHittable, "Stapel nach dem Zurückrollen nicht da")
        let y0 = stapel.frame.midY
        ziehen(-160)
        XCTAssertTrue(!stapel.isHittable || stapel.frame.midY < y0 - 20, "Stapel bleibt oben fest: \(y0) → \(stapel.frame.midY)")
        bild("erledigt-gerollt")
        ziehen(160)
        XCTAssertTrue(stapel.isHittable, "Stapel nach dem Zurückrollen nicht da")
        stapel.tap()
        XCTAssertTrue(app.staticTexts.matching(identifier: "kplan-name").firstMatch.waitForExistence(timeout: 3), "Stapel öffnet den Plan nicht")
    }

    /// Rollen in der Tagesleiste auf der Karte lässt die Leiste unten groß – klein wird sie nur beim Scrollen ganzer Seiten
    /// (Ferdinand 20.12.2026, Web BEWEGUNG 6 Nr. 7)
    @MainActor func testTagesleisteRollenLaesstLeisteGross() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "leiste-erledigt"]
        app.launch()
        XCTAssertTrue(app.buttons["Kartenebenen"].waitForExistence(timeout: 15), "Kartenseite erscheint nicht")
        sleep(2)
        let stapel = app.buttons["tageslinie-erledigt"]
        XCTAssertTrue(stapel.waitForExistence(timeout: 5), "Tagesleiste fehlt")
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 3), "Leiste unten fehlt")
        let x = stapel.frame.midX, mitte = app.frame.height * 0.5
        let a = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: mitte + 90))
        // Finger nach oben = Inhalt nach unten (würde auf einer Seite klein machen), zweimal
        for _ in 0..<2 { a.press(forDuration: 0.05, thenDragTo: a.withOffset(CGVector(dx: 0, dy: -160))); usleep(400_000) }
        sleep(1)
        bild("tagesleiste-rollen-leiste")
        XCTAssertNotEqual(leiste.value as? String, "klein", "Rollen in der Tagesleiste verkleinert die Leiste unten")
    }

    /// Tagesleiste nach links wischen klappt sie zur Punktlinie ein, Antippen klappt wieder aus (Ferdinand 20.12.2026, Entwurf C)
    @MainActor func testTagesleisteEinklappenUndAusklappen() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        let mitte = stopp.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        mitte.press(forDuration: 0.05, thenDragTo: mitte.withOffset(CGVector(dx: -70, dy: 0)))
        let punkte = app.buttons["tagesleiste-punktlinie"]
        XCTAssertFalse(app.descendants(matching: .any)["kplan-name"].waitForExistence(timeout: 1), "Wischen nach links öffnet den kompakten Plan")
        XCTAssertTrue(punkte.waitForExistence(timeout: 3), "Wischen nach links klappt die Tagesleiste nicht ein")
        XCTAssertTrue(stopp.waitForNonExistence(timeout: 3), "Kreise stehen noch neben der Punktlinie")
        XCTAssertLessThan(punkte.frame.minX, 12, "Punktlinie sitzt nicht am linken Rand")
        bild("tagesleiste-eingeklappt")
        punkte.tap()
        XCTAssertTrue(stopp.waitForExistence(timeout: 3), "Antippen der Punktlinie klappt nicht aus")
        XCTAssertFalse(punkte.exists, "Punktlinie bleibt nach dem Ausklappen stehen")
        XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Etappe '")).firstMatch.exists, "Ausklappen öffnet den kompakten Plan")
    }

    /// Etappe aufklappen › Stern öffnet „Vorschläge auf dem Weg“ mit den Reitern wie Web (Gemerkt · Ziele · Freunde · Öffentlich)
    @MainActor func testVorschlaegeAufDemWegReiter() {
        starten()
        let stopp = app.buttons.matching(NSPredicate(format: "label BEGINSWITH '1. '")).firstMatch
        XCTAssertTrue(stopp.waitForExistence(timeout: 5), "Tageslinie fehlt")
        let etappe = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Etappe '")).firstMatch
        XCTAssertTrue(tippen(stopp, bis: etappe, name: "vorschlaege-plan"), "Kompakter Plan mit Etappe öffnet nicht")
        etappe.tap()
        let stern = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Vorschläge auf diesem Weg'")).firstMatch
        XCTAssertTrue(stern.waitForExistence(timeout: 3), "Stern an der Fuß-Etappe fehlt")
        bild("vorschlaege-0-etappe")
        stern.tap()
        XCTAssertTrue(app.staticTexts["Vorschläge auf dem Weg"].waitForExistence(timeout: 5), "Bereich „Vorschläge auf dem Weg“ öffnet nicht")
        for r in ["Gemerkt", "Ziele", "Freunde", "Öffentlich"] {
            XCTAssertTrue(app.buttons[r].exists, "Reiter „\(r)“ fehlt")
        }
        bild("vorschlaege-1-offen")
    }

    /// Suche öffnen, Wegwischen schließt sie, die Karte ist danach bedienbar (Web WEG, BEWEGUNG Nr. 9)
    @MainActor func testSucheOeffnenWegwischen() {
        starten()
        let suche = app.buttons["Suchen"].firstMatch
        XCTAssertTrue(suche.waitForExistence(timeout: 5), "Suchleiste fehlt")
        let feld = app.textFields.firstMatch
        XCTAssertTrue(tippen(suche, bis: feld, name: "suche"), "Suche öffnet nicht")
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

    /// Ohne Internet (Ferdinand 17.12.2026, Haupt/Netz.swift): Startargument -offline → Hinweis statt Karte,
    /// Kopfleiste darüber bleibt bedienbar; mit Netz kein Hinweis
    @MainActor func testOhneNetzHinweisStattKarte() {
        starten(extra: ["-offline"])
        let hinweis = app.descendants(matching: .any)["karteOhneNetz"]
        XCTAssertTrue(hinweis.waitForExistence(timeout: 5), "Hinweis „Keine Internetverbindung“ fehlt")
        bild("karte-ohne-netz")
        XCTAssertTrue(app.buttons["Kartenebenen"].isHittable, "Kartenknöpfe ohne Netz nicht bedienbar")
        app.terminate()
        starten()
        XCTAssertFalse(app.descendants(matching: .any)["karteOhneNetz"].exists, "Hinweis erscheint trotz Netz")
    }

    /// Ferdinand 19.12.2026: Nach Öffnen und Schließen von Suchen, Gemerkt oder Tagebuch kam die Leiste unten
    /// „sehr verspätet und unflüssig“. Mit Apples Leiste (`-vorschau leiste`): je Bereich öffnen, nach unten wegwischen,
    /// dann muss die Leiste spätestens nach 0,7 s an ihrer alten Stelle stehen und antippbar sein. Wichtigste Prüfung: die
    /// Leiste bleibt hinter dem offenen Bereich stehen (die Zeitmessung wartet wie jede XCUITest-Abfrage auf Ruhe).
    /// Schreibt den Zeitverlauf (Leiste da/antippbar/Lage) in die Ausgabe, damit der Fehler am Mac nachvollziehbar ist.
    @MainActor func testLeisteNachKartenBereichSofortDa() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "leiste"]
        app.launch()
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 15), "Leiste fehlt")
        sleep(3)
        let rahmen = leiste.frame
        bild("leiste-0-start")
        // Knöpfe der Kartenleiste (nicht die gleichnamigen Reiter der Leiste)
        func ueberLeiste(_ label: String) -> XCUIElement? {
            app.buttons.matching(NSPredicate(format: "label == %@", label)).allElementsBoundByIndex
                .first { $0.exists && $0.frame.maxY < rahmen.minY - 2 }
        }
        func verlauf(_ name: String, sekunden: Double) -> Double? {
            let start = Date()
            var bereit: Double?
            var zeilen: [String] = []
            while Date().timeIntervalSince(start) < sekunden {
                let t = Date().timeIntervalSince(start)
                let da = leiste.exists, tippbar = da && leiste.isHittable
                let f = da ? leiste.frame : .zero
                zeilen.append(String(format: "%.2f s: da=%d tippbar=%d y=%.0f h=%.0f", t, da ? 1 : 0, tippbar ? 1 : 0, f.minY, f.height))
                if bereit == nil, tippbar, abs(f.minY - rahmen.minY) < 2 { bereit = t }
                if bereit != nil, t > (bereit ?? 0) + 0.6 { break }
            }
            print("LEISTE-VERLAUF \(name):\n" + zeilen.joined(separator: "\n"))
            return bereit
        }
        for (knopf, name) in [("Suchen", "suche"), ("Gemerkt", "gemerkt"), ("Tagebuch öffnen", "plan")] {
            guard let k = ueberLeiste(knopf) else { XCTFail("Knopf „\(knopf)“ fehlt"); continue }
            k.tap()
            sleep(2)
            bild("leiste-\(name)-1-offen")
            _ = verlauf("\(name) offen", sekunden: 0.5)
            // Ursache 19.12.: `ohneLeiste()` im Tagesplan blendete die Leiste unter dem Bereich aus (Messung am Mac:
            // fehlte bei offenem Plan, kam nach dem Wegwischen erst nach ~0,35 s ruckartig). Die Leiste bleibt darunter stehen.
            XCTAssertTrue(leiste.exists && abs(leiste.frame.minY - rahmen.minY) < 2,
                          "\(name): Leiste verschwindet, solange der Bereich offen ist (y \(leiste.frame.minY) statt \(rahmen.minY))")
            if app.keyboards.count > 0 { app.swipeDown(); sleep(1) }
            bereichWegwischen(ab: 0.45)
            let bereit = verlauf("\(name) nach dem Schließen", sekunden: 3)
            bild("leiste-\(name)-2-zu")
            XCTAssertNotNil(bereit, "\(name): Leiste kommt nach dem Schließen nicht zurück")
            if let b = bereit { XCTAssertLessThan(b, 0.7, "\(name): Leiste erst nach \(b) s wieder da") }
            sleep(1)
        }
    }
    /// Ferdinand 20.12.2026: Tag auf der Karte wählen, über die Leiste aufs Profil und zurück – der Tag sprang auf den Starttag.
    /// Ursache: `.task(id: kopf?.id)` der Kartenseite läuft bei jedem Erscheinen neu und setzte den Tag zurück (`reiseStarten`).
    @MainActor func testGewaehlterTagBleibtNachReiterwechsel() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "leiste"]
        app.launch()
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 15), "Leiste fehlt")
        sleep(3)
        let kapsel = app.buttons["Tag wählen"]
        XCTAssertTrue(kapsel.waitForExistence(timeout: 10), "Tageskapsel fehlt")
        let start = kapsel.value as? String
        XCTAssertNotEqual(start, "Alle", "Beispielreise sollte mit dem heutigen Tag starten")
        kapsel.tap()
        let alle = app.buttons["Alle Tage"]
        XCTAssertTrue(alle.waitForExistence(timeout: 5), "Tage-Menü öffnet nicht")
        alle.tap()
        sleep(1)
        XCTAssertEqual(kapsel.value as? String, "Alle", "Wahl „Alle Tage“ wirkt nicht")
        bild("tag-1-gewaehlt")
        for reiter in ["Profil", "Chats", "Entdecken"] {
            leiste.buttons[reiter].tap()
            sleep(1)
            leiste.buttons["Karte"].tap()
            XCTAssertTrue(kapsel.waitForExistence(timeout: 5), "Tageskapsel nach Rückkehr von \(reiter) fehlt")
            sleep(1)
            bild("tag-2-zurueck-von-\(reiter)")
            XCTAssertEqual(kapsel.value as? String, "Alle", "Nach Rückkehr von \(reiter) springt der Tag auf \(kapsel.value ?? "?")")
        }
    }

    /// Ferdinand 20.12.2026: Suche, Gemerkt und Plan rasten „hakelig“ ein. Die Höhe steht jetzt in einer festen Klasse
    /// (`BereichStufe`, nur `.bereich(stufe:)` liest sie) statt im Zustand der Kartenseite. Prüft, dass Hochziehen und
    /// Herunterziehen damit weiter einrasten (groß, dann halbhoch) und der Bereich offen bleibt.
    @MainActor func testKartenBereichRastetGrossUndHalbhochEin() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "leiste"]
        app.launch()
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 15), "Leiste fehlt")
        sleep(3)
        let rahmen = leiste.frame
        let fenster = app.windows.firstMatch.frame
        for (knopf, name) in [("Gemerkt", "gemerkt"), ("Tagebuch öffnen", "plan")] {
            guard let k = app.buttons.matching(NSPredicate(format: "label == %@", knopf)).allElementsBoundByIndex
                .first(where: { $0.exists && $0.frame.maxY < rahmen.minY - 2 }) else { XCTFail("Knopf „\(knopf)“ fehlt"); continue }
            k.tap()
            // Auswahl Suche · Gemerkt · Plan im Bereich (über der Leiste, nicht die Knöpfe der Kartenleiste)
            let plan = app.buttons.matching(NSPredicate(format: "label == 'Plan'")).firstMatch
            XCTAssertTrue(plan.waitForExistence(timeout: 5), "\(name): Bereich öffnet nicht")
            sleep(1)
            let halb0 = plan.frame.minY
            let griff = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: fenster.width / 2, dy: halb0 - 12))
            griff.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.05)), withVelocity: .default, thenHoldForDuration: 0)
            sleep(2)
            let gross = plan.frame.minY
            bild("einrasten-\(name)-gross")
            XCTAssertLessThan(gross, halb0 - 150, "\(name): rastet nicht in der hohen Stufe ein (\(halb0) → \(gross))")
            let oben = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: fenster.width / 2, dy: gross - 12))
            oben.press(forDuration: 0.1, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)), withVelocity: .slow, thenHoldForDuration: 0)
            sleep(2)
            bild("einrasten-\(name)-halb")
            XCTAssertTrue(plan.exists, "\(name): Bereich schließt statt halbhoch einzurasten")
            XCTAssertEqual(plan.frame.minY, halb0, accuracy: 30, "\(name): rastet nicht wieder halbhoch ein (\(plan.frame.minY) statt \(halb0))")
            bereichWegwischen(ab: 0.5)
            sleep(2)
        }
    }
    /// Ferdinand 20.12.2026 (IMG_3556): × für Suche, Gemerkt und Plan oben rechts neben dem Umschalter, nur eins je Bereich,
    /// Tippen schließt
    @MainActor func testKartenBereichXObenRechts() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "leiste"]
        app.launch()
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 15), "Leiste fehlt")
        sleep(3)
        let rahmen = leiste.frame
        let fenster = app.windows.firstMatch.frame
        for (knopf, name) in [("Suchen", "suche"), ("Gemerkt", "gemerkt"), ("Tagebuch öffnen", "plan")] {
            guard let k = app.buttons.matching(NSPredicate(format: "label == %@", knopf)).allElementsBoundByIndex
                .first(where: { $0.exists && $0.frame.maxY < rahmen.minY - 2 }) else { XCTFail("Knopf „\(knopf)“ fehlt"); continue }
            k.tap()
            let plan = app.buttons.matching(NSPredicate(format: "label == 'Plan'")).firstMatch
            XCTAssertTrue(plan.waitForExistence(timeout: 5), "\(name): Bereich öffnet nicht")
            sleep(1)
            if app.keyboards.count > 0 { app.swipeDown(); sleep(1) }
            let xe = app.buttons.matching(NSPredicate(format: "label == 'Schließen'")).allElementsBoundByIndex.filter { $0.exists && $0.isHittable }
            bild("x-\(name)")
            XCTAssertEqual(xe.count, 1, "\(name): \(xe.count) ×-Knöpfe statt einem")
            guard let x = xe.first else { continue }
            XCTAssertEqual(x.frame.midY, plan.frame.midY, accuracy: 8, "\(name): × steht nicht auf Höhe des Umschalters")
            XCTAssertGreaterThan(x.frame.minX, fenster.width * 0.75, "\(name): × steht nicht rechts")
            x.tap()
            sleep(1)
            XCTAssertFalse(plan.exists && plan.isHittable, "\(name): × schließt den Bereich nicht")
        }
    }

    /// Ferdinand 21.12.2026 (IMG_3611, Entwurf C „Weißer Umschalter“): Offen · Eingeplant · Zurückgestellt als eigene Kapsel
    /// (keine Apple-Segmente mehr), Tippen wählt; direkt darunter die Zeile „Sortiert … nach …“ über die volle Breite.
    @MainActor func testGemerktUmschalterWeisseKapsel() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "leiste"]
        app.launch()
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 15), "Leiste fehlt")
        sleep(3)
        let rahmen = leiste.frame
        guard let k = app.buttons.matching(NSPredicate(format: "label == 'Gemerkt'")).allElementsBoundByIndex
            .first(where: { $0.exists && $0.frame.maxY < rahmen.minY - 2 }) else { XCTFail("Knopf „Gemerkt“ fehlt"); return }
        k.tap()
        let offen = app.buttons["gemerktStand-offen"]
        let geplant = app.buttons["gemerktStand-eingeplant"]
        let zurueck = app.buttons["gemerktStand-zurueckgestellt"]
        XCTAssertTrue(offen.waitForExistence(timeout: 8), "Umschalter fehlt")
        if app.keyboards.count > 0 { app.swipeDown(); sleep(1) }
        // Gemerkt öffnet halbhoch: hochziehen, damit Umschalter und Sortier-Zeile frei stehen
        if !geplant.isHittable { app.swipeUp(); sleep(1) }
        bild("gemerkt-umschalter")
        XCTAssertTrue(geplant.exists && zurueck.exists, "Felder Eingeplant/Zurückgestellt fehlen")
        XCTAssertTrue(offen.isSelected, "„Offen“ ist beim Öffnen nicht gewählt")
        XCTAssertEqual(offen.frame.midY, zurueck.frame.midY, accuracy: 2, "Felder stehen nicht in einer Zeile")
        XCTAssertLessThan(offen.frame.maxX, geplant.frame.minX + 2, "Felder überlappen")
        geplant.tap()
        sleep(1)
        XCTAssertTrue(app.buttons["gemerktStand-eingeplant"].isSelected, "Tippen auf „Eingeplant“ wählt nicht")
        XCTAssertFalse(app.buttons["gemerktStand-offen"].isSelected, "„Offen“ bleibt gewählt")
        let sortiert = app.staticTexts["Sortiert"].firstMatch
        let ordnen = app.buttons["gemerktOrdnen"].firstMatch
        XCTAssertTrue(sortiert.exists && ordnen.exists, "Zeile „Sortiert … nach …“ fehlt")
        if sortiert.exists && ordnen.exists {
            let feld = app.buttons["gemerktStand-eingeplant"].frame
            XCTAssertLessThan(sortiert.frame.minY - feld.maxY, 24, "Leerraum zwischen Umschalter und Sortier-Zeile")
            XCTAssertEqual(sortiert.frame.midY, ordnen.frame.midY, accuracy: 6, "„Sortiert“ und Ordnen-Menü nicht in einer Zeile")
            XCTAssertLessThan(sortiert.frame.maxX, ordnen.frame.minX, "„Sortiert“ steht nicht links vom Ordnen-Menü")
        }
        bild("gemerkt-umschalter-eingeplant")
        app.buttons["gemerktStand-offen"].tap()
    }
}
