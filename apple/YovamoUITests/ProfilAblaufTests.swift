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
        // Zeile kann unterhalb des sichtbaren Bereichs liegen (Mitteilungen: Ton-Auswahl darüber), dann hinscrollen
        var n = 0
        while !(z.waitForExistence(timeout: n == 0 ? 4 : 1) && z.isHittable) && n < 4 { app.swipeUp(); n += 1 }
        XCTAssertTrue(z.exists, "Zeile „\(titel)“ fehlt")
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

    /// Neue Story (Entwurf story-neu/runde3, Ferdinand 19.12.2026): Unterschrift unter dem Ort, Tastatur schließt mit „Fertig“;
    /// Vollbild-Knopf öffnet die Bearbeitung, „Text“ legt ein Textfeld aufs Bild, „Fertig“ rechnet das Bild und führt zurück.
    @MainActor func testNeueStoryUnterschriftUndVollbild() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "teilen-story-neu"]
        app.launch()
        let feld = app.descendants(matching: .any).matching(NSPredicate(format: "label == 'Unterschrift' AND (elementType == %d OR elementType == %d)", XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue)).firstMatch
        XCTAssertTrue(feld.waitForExistence(timeout: 10), "Neue Story: Feld „Unterschrift“ fehlt")
        feld.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "Tastatur kommt nicht")
        feld.typeText(" am Fluss")
        let fertig = app.buttons["Fertig"].firstMatch
        XCTAssertTrue(fertig.waitForExistence(timeout: 4), "Über der Tastatur fehlt „Fertig“")
        fertig.tap()
        let zu = NSPredicate(format: "exists == false")
        expectation(for: zu, evaluatedWith: app.keyboards.firstMatch)
        waitForExpectations(timeout: 4)
        bild("story-neu-formular")
        let voll = app.buttons["story-vollbild"].firstMatch
        XCTAssertTrue(voll.waitForExistence(timeout: 4), "Vorschau: Vollbild-Knopf fehlt")
        voll.tap()
        let text = app.buttons["story-werkzeug-Text"].firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 6), "Vollbild: Werkzeug „Text“ fehlt")
        bild("story-bearbeiten")
        text.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "Text: Tastatur kommt nicht")
        app.typeText("Wie im Märchen")
        bild("story-bearbeiten-text")
        let ok = app.buttons["story-bearbeiten-fertig"].firstMatch
        ok.tap()
        XCTAssertTrue(app.descendants(matching: .any)["story-ebene"].firstMatch.waitForExistence(timeout: 4), "Textfeld liegt nicht auf dem Bild")
        ok.tap()
        XCTAssertTrue(feld.waitForExistence(timeout: 8), "Zurück: Neue Story fehlt")
        let wert = (feld.value as? String) ?? ""
        XCTAssertTrue(wert.contains("am Fluss"), "Unterschrift nicht übernommen: \(wert)")
    }

    /// Teilen (Ferdinand 25.12.2026): zurück an der Leiste, eigener Kreis „Wird geteilt“, dann klar „geteilt“
    @MainActor private func storyTeilen(_ argumente: [String]) -> XCUIElement {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "teilen-story-ablauf"] + argumente
        app.launch()
        let neu = app.buttons["Deine Story"].firstMatch
        XCTAssertTrue(neu.waitForExistence(timeout: 10), "Leiste: eigener Kreis fehlt")
        neu.tap()
        let teilen = app.buttons["Teilen"].firstMatch
        XCTAssertTrue(teilen.waitForExistence(timeout: 8), "Neue Story: „Teilen“ fehlt")
        teilen.tap()
        let kreis = app.buttons["story-unterwegs"].firstMatch
        XCTAssertTrue(kreis.waitForExistence(timeout: 5), "Nach „Teilen“ steht die Story nicht in der Leiste")
        XCTAssertTrue(app.navigationBars["Entdecken"].waitForExistence(timeout: 4), "Nach „Teilen“ nicht zurück an der Leiste")
        XCTAssertFalse(teilen.exists, "Formular liegt noch darüber")
        return kreis
    }

    @MainActor private func warteAuf(_ e: XCUIElement, _ text: String, _ was: String) {
        expectation(for: NSPredicate(format: "label CONTAINS %@", text), evaluatedWith: e)
        waitForExpectations(timeout: 20) { f in if f != nil { XCTFail(was) } }
    }

    @MainActor func testStoryTeilenZeigtFortschrittUndErfolg() {
        let kreis = storyTeilen(["-story-langsam"])
        XCTAssertTrue(kreis.label.contains("Wird geteilt"), "Kreis zeigt das Hochladen nicht: \(kreis.label)")
        XCTAssertFalse(app.buttons["Ansehen"].exists, "„Story geteilt“ steht schon da, obwohl noch hochgeladen wird")
        bild("story-wird-geteilt")
        // der Ring füllt sich wirklich (Prozent steigt), statt nur zu stehen
        let vorher = kreis.value as? String ?? ""
        expectation(for: NSPredicate { e, _ in
            let k = e as? XCUIElement
            let v = k?.value as? String ?? ""
            return k?.label.contains("Wird geteilt") == true && v.contains("Prozent") && v != vorher
        }, evaluatedWith: kreis)
        waitForExpectations(timeout: 6) { f in if f != nil { XCTFail("Fortschritt bewegt sich nicht (blieb bei \(vorher))") } }
        warteAuf(kreis, "Geteilt", "Kreis zeigt nicht „Geteilt“")
        let ansehen = app.buttons["Ansehen"].firstMatch
        XCTAssertTrue(ansehen.waitForExistence(timeout: 4), "Meldung „Story geteilt“ mit „Ansehen“ fehlt")
        bild("story-geteilt")
        ansehen.tap()
        XCTAssertTrue(app.staticTexts["Abendlicht"].firstMatch.waitForExistence(timeout: 5), "„Ansehen“ öffnet die Story nicht")
        bild("story-geteilt-ansehen")
    }

    @MainActor func testStoryTeilenFehlerUndErneut() {
        let kreis = storyTeilen(["-story-fehler"])
        warteAuf(kreis, "Nicht geteilt", "Fehler steht nicht am Kreis")
        bild("story-nicht-geteilt")
        kreis.tap()
        let erneut = app.buttons["Erneut versuchen"].firstMatch
        XCTAssertTrue(erneut.waitForExistence(timeout: 4), "Auswahl „Erneut versuchen“ fehlt")
        bild("story-nicht-geteilt-auswahl")
        erneut.tap()
        warteAuf(kreis, "Geteilt", "Erneuter Versuch kommt nicht an")
    }

    /// @Sticker auf dem Foto steht auch in „Personen markieren“; dort abwählen nimmt den Sticker weg (Ferdinand 25.12.2026)
    @MainActor func testNeueStoryPersonStickerImMenue() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "teilen-story-neu"]
        app.launch()
        let voll = app.buttons["story-vollbild"].firstMatch
        XCTAssertTrue(voll.waitForExistence(timeout: 10), "Vorschau: Vollbild-Knopf fehlt")
        voll.tap()
        let sticker = app.buttons["story-werkzeug-Sticker"].firstMatch
        XCTAssertTrue(sticker.waitForExistence(timeout: 6), "Vollbild: Werkzeug „Sticker“ fehlt")
        sticker.tap()
        // „Personen markieren“ liegt verdeckt dahinter: über den Untertitel der Sticker-Zeile suchen
        let person = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Freund auf dem Foto erwähnen'")).firstMatch
        XCTAssertTrue(person.waitForExistence(timeout: 4), "Sticker: Zeile „Person“ fehlt")
        person.tap()
        let ludwig = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ludwig'")).firstMatch
        XCTAssertTrue(ludwig.waitForExistence(timeout: 6), "Personen: Ludwig fehlt")
        ludwig.tap()
        app.buttons["Fertig (1)"].firstMatch.tap()
        XCTAssertTrue(app.descendants(matching: .any)["story-ebene"].firstMatch.waitForExistence(timeout: 6), "Sticker liegt nicht auf dem Bild")
        app.buttons["story-bearbeiten-fertig"].firstMatch.tap()
        XCTAssertTrue(sticker.waitForNonExistence(timeout: 8), "Vollbild schließt nicht")
        let zeile = app.buttons["story-personen"].firstMatch
        for _ in 0..<3 where !(zeile.exists && zeile.isHittable) { app.swipeUp() }
        XCTAssertTrue(zeile.waitForExistence(timeout: 6), "Zeile „Personen markieren“ fehlt")
        XCTAssertTrue(zeile.label.contains("@Ludwig"), "Sticker-Person fehlt im Menü: \(zeile.label)")
        bild("story-neu-markiert")
        zeile.tap()
        let an = app.buttons.matching(NSPredicate(format: "label CONTAINS 'Ludwig' AND selected == true")).firstMatch
        XCTAssertTrue(an.waitForExistence(timeout: 6), "Ludwig ist im Menü nicht angehakt")
        an.tap()
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Fertig'")).firstMatch.tap()
        expectation(for: NSPredicate(format: "NOT (label CONTAINS 'Ludwig')"), evaluatedWith: zeile)
        waitForExpectations(timeout: 8)
    }

    /// Neue Story ohne Foto: Raster mit Kamera-Kachel, Sortierung „Zuletzt ⌄“ umschaltbar, Reiter „Aus meinen Reisen“ mit Reise-Auswahl
    @MainActor func testNeueStoryFotoauswahl() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "teilen-story-leer"]
        app.launch()
        XCTAssertTrue(app.buttons["story-kamera"].firstMatch.waitForExistence(timeout: 10), "Raster: Kamera-Kachel fehlt")
        let sort = app.buttons["story-sortierung"].firstMatch
        XCTAssertTrue(sort.waitForExistence(timeout: 4), "Raster: Sortierung fehlt")
        bild("story-neu-raster")
        sort.tap()
        let eintrag = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Nach Tagen und Orten'")).firstMatch
        XCTAssertTrue(eintrag.waitForExistence(timeout: 4), "Sortierung: Eintrag „Nach Tagen und Orten“ fehlt")
        eintrag.tap()
        XCTAssertTrue(app.buttons["Sortierung: Nach Tagen und Orten"].firstMatch.waitForExistence(timeout: 4), "Sortierung nicht übernommen")
        app.buttons["Aus meinen Reisen"].firstMatch.tap()
        XCTAssertTrue(app.buttons["story-reise-wahl"].firstMatch.waitForExistence(timeout: 6), "Reisen: Reise-Auswahl fehlt")
        bild("story-neu-reisen")
    }

    /// Entdecken › Auswahl oben öffnet den Filterbereich wie die Web-App (Suche, Reiter, Kacheln, Darstellung); × schließt
    @MainActor func testEntdeckenFilterBereich() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "entdecken"]
        app.launch()
        let auswahl = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Auswahl'")).firstMatch
        XCTAssertTrue(auswahl.waitForExistence(timeout: 10), "Entdecken: Auswahl oben fehlt")
        auswahl.tap()
        XCTAssertTrue(app.textFields["Reisen und Ziele suchen"].firstMatch.waitForExistence(timeout: 4), "Filterbereich: Suchfeld fehlt")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Aktuell'")).firstMatch.exists, "Filterbereich: Reiter Aktuell fehlt")
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Inspiration'")).firstMatch.exists, "Filterbereich: Kapsel Inspiration fehlt")
        // Entwurf A + Kapsel A1 (17.12.): Inspiration ist die Kapsel oben, „Beiträge von“ drei runde Knöpfe statt Umschalter
        XCTAssertTrue(app.staticTexts["Beiträge von"].exists, "Filterbereich: „Beiträge von“ fehlt")
        for q in ["Alle", "Freunde", "Abos"] {
            XCTAssertTrue(app.buttons["Beiträge von: \(q)"].firstMatch.exists, "Filterbereich: Knopf \(q) fehlt")
        }
        XCTAssertEqual(app.segmentedControls.count, 0, "Filterbereich: alter Umschalter noch da")
        app.buttons["Beiträge von: Freunde"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Beiträge von: Freunde"].firstMatch.isSelected, "Filterbereich: Freunde nicht gewählt")
        app.buttons["Beiträge von: Alle"].firstMatch.tap()
        bild("entdecken-filterbereich")
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Inspiration'")).firstMatch.tap()
        // × ist der gemeinsame `SchliessenKnopf` (Etikett „Schließen“), kein eigener Knopf mit Systemetikett „Close“ (17.12.)
        let x = app.buttons["Schließen"].firstMatch
        XCTAssertTrue(x.exists, "Filterbereich: × ist nicht der gemeinsame Schließen-Knopf")
        XCTAssertFalse(app.buttons["Close"].firstMatch.exists, "Filterbereich: eigener ×-Knopf statt SchliessenKnopf")
        x.tap()
        let weg = NSPredicate(format: "exists == false")
        expectation(for: weg, evaluatedWith: app.textFields["Reisen und Ziele suchen"].firstMatch)
        waitForExpectations(timeout: 4)
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Auswahl: Inspiration'")).firstMatch.exists, "Auswahl zeigt nicht „Inspiration“")
    }

    /// Entdecken-Vollbild (Ferdinand 20.12.2026): Knopf = zwei diagonale Pfeile, ein Tipp aufs Foto öffnet das Vollbild,
    /// darin von oben nach unten weiterscrollen (kein Einzelbeitrag mehr), × oben rechts (44 pt) schließt am selben Beitrag
    @MainActor func testEntdeckenVollbildScrollen() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "entdecken"]
        app.launch()
        let auswahl = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Auswahl'")).firstMatch
        XCTAssertTrue(auswahl.waitForExistence(timeout: 10), "Entdecken: Auswahl oben fehlt")
        XCTAssertTrue(app.buttons["Vollbild"].firstMatch.waitForExistence(timeout: 6), "Entdecken: Vollbild-Knopf fehlt")
        // Tipp aufs Foto (nicht auf einen Knopf) öffnet das Vollbild
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.42)).tap()
        let zu = app.buttons["Vollbild schließen"].firstMatch
        XCTAssertTrue(zu.waitForExistence(timeout: 4), "Tipp aufs Foto öffnet das Vollbild nicht")
        XCTAssertFalse(auswahl.exists, "Vollbild: Auswahl oben noch zu sehen")
        XCTAssertGreaterThanOrEqual(zu.frame.width, 43, "× im Vollbild kleiner als 44 pt")
        XCTAssertGreaterThan(zu.frame.minX, app.frame.width * 0.7, "× nicht oben rechts")
        // seitenfüllend: × sitzt oben unter der Statusleiste, nicht mitten im Bild (IMG_3578, 20.12.2026: Beitrag begann erst
        // in der Mitte, oben schien der vorige durch)
        XCTAssertLessThan(zu.frame.minY, 120, "Vollbild: × nicht oben – Beitrag steht zwischen zwei Seiten (y=\(zu.frame.minY))")
        XCTAssertTrue(app.buttons["Katz Deli"].firstMatch.exists && app.buttons["Katz Deli"].firstMatch.frame.maxY < app.frame.height,
                      "Vollbild: Name des Beitrags unten nicht im Bild")
        bild("entdecken-vollbild")
        let xPunkt = CGVector(dx: zu.frame.midX, dy: zu.frame.midY)
        // weiterscrollen: nächster Beitrag, Vollbild bleibt
        app.swipeUp()
        XCTAssertTrue(app.buttons["Joe's Pizza"].firstMatch.waitForExistence(timeout: 4) || app.staticTexts["Joe's Pizza"].firstMatch.waitForExistence(timeout: 2),
                      "Vollbild: nicht zum nächsten Beitrag gescrollt")
        XCTAssertTrue(app.buttons["Vollbild schließen"].firstMatch.exists, "Vollbild nach dem Scrollen verlassen")
        bild("entdecken-vollbild-2")
        // × an derselben Stelle oben rechts (der vorige Beitrag liegt im Stapel noch außerhalb des Bildes)
        app.coordinate(withNormalizedOffset: .zero).withOffset(xPunkt).tap()
        XCTAssertTrue(auswahl.waitForExistence(timeout: 4), "× schließt das Vollbild nicht")
        // nach dem Schließen sitzt die Karte wieder bündig unter Auswahl/Stories: ihr Knopf steht in der oberen Hälfte,
        // der Beitrag ist nicht verschoben (IMG_3577: Foto oben abgeschnitten, unten schwarz, nächster Beitrag schon im Bild)
        sleep(1)
        let knoepfe = app.buttons.matching(NSPredicate(format: "label == 'Vollbild'")).allElementsBoundByIndex
            .filter { $0.frame.minY > 0 && $0.frame.minY < app.frame.height }
        XCTAssertEqual(knoepfe.count, 1, "Nach dem Schließen sind zwei Beiträge angeschnitten im Bild: \(knoepfe.map { $0.frame.minY })")
        if let k = knoepfe.first {
            XCTAssertGreaterThan(k.frame.minY, auswahl.frame.maxY, "Karte nach dem Schließen unter die Auswahl gerutscht")
            XCTAssertLessThan(k.frame.minY, app.frame.height * 0.5, "Karte nach dem Schließen verschoben (Knopf bei y=\(k.frame.minY))")
        }
        bild("entdecken-vollbild-zu")
    }

    /// Profil › Fotos › Foto: rechts Herz und Kommentare wie Web dcvMeta (Ferdinand 16.12. Variante B), × schließt
    @MainActor func testProfilFotoVollbildKnoepfe() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "profil-fotos"]
        app.launch()
        let foto = app.buttons["Brooklyn Bridge"].firstMatch
        XCTAssertTrue(foto.waitForExistence(timeout: 10), "Reiter Fotos: Foto fehlt")
        foto.tap()
        let herz = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Gefällt mir'")).firstMatch
        XCTAssertTrue(herz.waitForExistence(timeout: 4), "Foto-Vollbild: Herz fehlt")
        let kom = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Bewertungen und Kommentare'")).firstMatch
        XCTAssertTrue(kom.exists, "Foto-Vollbild: Kommentare fehlen")
        XCTAssertTrue(herz.frame.minY < kom.frame.minY, "Herz steht nicht über den Kommentaren")
        bild("profil-foto-vollbild")
        kom.tap()
        XCTAssertTrue(app.staticTexts["Durchschnitt"].firstMatch.waitForExistence(timeout: 4), "Bewertungen-Blatt öffnet nicht")
    }
}
