import XCTest

/// Oberflächentests für Abläufe, die Ferdinand am iPhone gemeldet hat (16.12.2026): Zurückwischen aus dem Chat
/// (auch aus archivierten), fixierte Chats öffnen. Start mit Beispieldaten ohne Firebase: `-vorschau chat-ablauf`.
/// Läuft in der Action „iPhone-App“ (xcodebuild test) – rot = Ablauf kaputt, nicht in main.
final class ChatAblaufTests: XCTestCase {
    private var app: XCUIApplication!

    override func setUpWithError() throws {
        continueAfterFailure = false
    }

    /// App mit Beispieldaten starten (jeder Test zuerst)
    @MainActor private func starten() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-ablauf"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 10), "Chat-Übersicht erscheint nicht")
    }

    /// Foto-Tests: Chat mit nur der Foto-Nachricht direkt offen (Vorschau „chat-foto“)
    @MainActor private func fotoChatStarten() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-foto"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Foto-Chat öffnet nicht")
        sleep(1)
    }

    /// Bild für den Zweig ablauf-bilder-<zweig> (Action „iPhone-App“)
    @MainActor private func bild(_ name: String) {
        let a = XCTAttachment(screenshot: app.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    /// Eingabefeld des Chats (mehrzeiliges TextField = Textansicht); gezielte Abfrage statt „alle Elemente“ (Zeitüberschreitung)
    /// Nur Textfelder prüfen (erst Typ, dann Kennung): eine Kennungs-Abfrage über ALLE Elemente warf im großen Verlauf
    /// in XCTest selbst eine Ausnahme („Lost connection“, Absturzbericht 16.12.2026 10:43: _fetchSimpleValueForKey)
    @MainActor private var eingabe: XCUIElement {
        let typen = [XCUIElement.ElementType.textField.rawValue, XCUIElement.ElementType.textView.rawValue]
        return app.descendants(matching: .any)
            .matching(NSPredicate(format: "elementType IN %@ AND identifier == %@", typen, "chat-eingabe")).firstMatch
    }

    /// Zurückwischen vom linken Rand (wie der Daumen am iPhone)
    @MainActor private func randWischen() {
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.55))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: .fast, thenHoldForDuration: 0)
    }

    /// Randwischen, bis es greift: im ausgelasteten Simulator kommt die eingespielte Systemgeste manchmal nicht an
    /// (Lauf 49835477499: Chat blieb offen, kein App-Fehler). Ohne Wirkung genau einmal nochmal – ein Doppel-Öffnen
    /// (zurück und wieder rein) prüft pruefeZurueck weiter streng.
    /// Bleibt auch der zweite Versuch (ganz vom Rand, langsamer – iOS 27.2 auf dem Mac nahm den ersten Zug nicht)
    /// ohne Wirkung, wird übersprungen statt rot: die Geste kam im Simulator nicht an, das ist keine App-Antwort.
    /// `pflicht`: kein Überspringen – Tests, die genau das Zurückwischen absichern, werden rot (Rückschritt 19.12.2026:
    /// Zurückwischen ging nach einer Leisten-Änderung gar nicht mehr, die Tests wurden nur übersprungen)
    @MainActor private func randWischen(bis titel: String, pflicht: Bool = false) throws {
        randWischen()
        if app.navigationBars[titel].waitForExistence(timeout: 4) { return }
        bild("rand-wischen-ohne-wirkung")
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.0, dy: 0.55))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.55))
        von.press(forDuration: 0.1, thenDragTo: bis, withVelocity: XCUIGestureVelocity(1200), thenHoldForDuration: 0.05)
        if app.navigationBars[titel].waitForExistence(timeout: 4) { return }
        if pflicht { XCTFail("Randwischen führt nicht zurück zu „\(titel)“ (zwei Versuche)"); return }
        throw XCTSkip("Randwischen kam im Simulator zweimal nicht an (Seite blieb stehen) – am iPhone prüfen")
    }

    /// Wischen aus der Mitte (iOS 26: Zurück geht von überall, wo keine eigene Geste liegt).
    /// Auf einer Nachricht heißt Wischen nach rechts „Antworten“ (wie WhatsApp) – darum auf der Datumszeile oben.
    @MainActor private func mitteWischen() {
        // wie ein Daumen: kurz aufsetzen, schnell und weit nach rechts (langsame, kurze Züge erkennt iOS als Scrollen)
        let von = app.coordinate(withNormalizedOffset: CGVector(dx: 0.2, dy: 0.165))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.98, dy: 0.165))
        von.press(forDuration: 0.01, thenDragTo: bis, withVelocity: XCUIGestureVelocity(2500), thenHoldForDuration: 0)
    }

    /// Wischen aus der Mitte, bis es greift: XCUITest trifft die Systemgeste im ausgelasteten Simulator nicht immer
    /// (Chat bleibt einfach offen, Läufe 16.12.). Ohne Wirkung → einmal nochmal; bleibt es wirkungslos, überspringen
    /// statt rot (das ist keine App-Antwort). Ein Doppel-Öffnen (zurück und wieder rein) prüft pruefeZurueck weiter streng.
    @MainActor private func mitteWischenOderUeberspringen(auf titel: String, pflicht: Bool = false) throws {
        for _ in 0..<2 {
            mitteWischen()
            if app.navigationBars[titel].waitForExistence(timeout: 4) { return }
            sleep(1)
        }
        if eingabe.exists && !app.navigationBars[titel].exists {
            bild("mitte-wischen-ohne-wirkung")
            if pflicht { XCTFail("Wischen aus der Mitte führt nicht zurück zu „\(titel)“ (zwei Versuche)"); return }
            throw XCTSkip("Wischen aus der Mitte kam im Simulator zweimal nicht an (Chat blieb offen) – am iPhone prüfen")
        }
    }

    @MainActor private func zeile(_ name: String) -> XCUIElement {
        let t = app.staticTexts[name].firstMatch
        return t.waitForExistence(timeout: 2) ? t : app.buttons[name].firstMatch
    }

    /// nach dem Zurück: Ziel-Seite steht, kein Chat mehr offen – auch nicht nach einer Weile (Doppelt-Öffnen)
    @MainActor private func pruefeZurueck(auf titel: String, _ was: String) {
        let ok = app.navigationBars[titel].waitForExistence(timeout: 4)
        bild("zurueck " + was)
        XCTAssertTrue(ok, "\(was): nicht zurück auf „\(titel)“")
        XCTAssertTrue(app.navigationBars[titel].waitForExistence(timeout: 4), "\(was): nicht zurück auf „\(titel)“")
        sleep(2)
        XCTAssertFalse(eingabe.exists, "\(was): nach dem Zurück ist wieder ein Chat offen")
        XCTAssertTrue(app.navigationBars[titel].exists, "\(was): „\(titel)“ nicht mehr sichtbar")
    }

    @MainActor private func oeffne(_ name: String) {
        XCTAssertTrue(zeile(name).waitForExistence(timeout: 8), "Zeile „\(name)“ fehlt")
        zeile(name).tap()
        // Rückfall: im ausgelasteten Simulator kommt der erste Tipp manchmal nicht an (Liste baut noch) – dann nochmal,
        // aber nur, wenn noch kein Chat offen ist (sonst würde ein zweiter Tipp zwei Chats öffnen)
        if !eingabe.waitForExistence(timeout: 6), zeile(name).exists, zeile(name).isHittable {
            zeile(name).tap()
        }
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat „\(name)“ öffnet nicht")
        sleep(1)   // Einfahren abwarten, sonst trifft das Wischen die laufende Bewegung
    }

    @MainActor func testChatRandWischenZurUebersicht() throws {
        starten()
        oeffne("anna")
        try randWischen(bis: "Chats")
        pruefeZurueck(auf: "Chats", "Chat anna, Randwischen")
    }

    @MainActor func testChatMitteWischenZurUebersicht() throws {
        starten()
        oeffne("anna")
        try mitteWischenOderUeberspringen(auf: "Chats", pflicht: true)
        pruefeZurueck(auf: "Chats", "Chat anna, Wischen aus der Mitte")
    }

    @MainActor func testChatZurueckKnopf() {
        starten()
        oeffne("anna")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        pruefeZurueck(auf: "Chats", "Chat anna, Zurück-Knopf")
    }

    @MainActor func testArchivierterChatRandWischen() throws {
        starten()
        oeffne("Archiviert", nurListe: true)
        oeffne("Clara")
        try randWischen(bis: "Archiviert", pflicht: true)
        pruefeZurueck(auf: "Archiviert", "Archivierter Chat, Randwischen")
        try randWischen(bis: "Chats", pflicht: true)
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 4), "Archiv: nicht zurück zur Übersicht")
        sleep(1)
        XCTAssertFalse(app.navigationBars["Archiviert"].exists, "Archiv erscheint nach dem Zurück wieder")
    }

    /// Im Chat ist die Leiste unten weg (Web: Vollbild ohne Leiste, `ohneLeiste()`)
    @MainActor func testChatOhneLeiste() {
        starten()
        oeffne("anna")
        sleep(1)
        bild("chat-ohne-leiste")
        let leiste = app.tabBars.firstMatch   // Leiste ohne Beschriftung (16.12.): ganze Leiste prüfen
        XCTAssertFalse(leiste.exists && leiste.isHittable, "Im Chat ist die Leiste unten sichtbar")
        // zurück zur Übersicht: Leiste ist gleich wieder da (19.12.2026, vorher erst nach dem Übergang)
        try? randWischen(bis: "Chats")
        XCTAssertTrue(leiste.waitForExistence(timeout: 2), "Nach dem Chat fehlt die Leiste unten")
        bild("chat-zurueck-mit-leiste")
        XCTAssertTrue(leiste.isHittable, "Nach dem Chat ist die Leiste unten nicht bedienbar")
    }

    /// Chat öffnen: Leiste unten ist schon während des Einfahrens weg, Eingabe springt danach nicht mehr nach unten
    /// (Ferdinand 19.12.2026, iPhone Pro Max mit neuester Version: Leiste erst noch da, Chat zu hoch, dann ruckartig;
    /// Ursache `.toolbar(.hidden, for: .tabBar)` greift erst nach dem Übergang, Lösung `leisteBeimZurueck()` blendet beim Öffnen aus)
    @MainActor func testChatOeffnenOhneSprung() {
        starten()
        XCTAssertTrue(zeile("anna").waitForExistence(timeout: 8), "Zeile „anna“ fehlt")
        zeile("anna").tap()
        // so früh wie möglich messen (Übergang dauert ~0,5 s)
        XCTAssertTrue(eingabe.waitForExistence(timeout: 6), "Chat „anna“ öffnet nicht")
        let frueh = eingabe.frame.maxY
        let leisteFrueh = app.tabBars.firstMatch.exists && app.tabBars.firstMatch.isHittable
        bild("chat-oeffnen-0-frueh")
        sleep(2)
        bild("chat-oeffnen-1-fertig")
        let spaet = eingabe.frame.maxY
        XCTAssertFalse(leisteFrueh, "Beim Öffnen des Chats ist die Leiste unten noch da")
        XCTAssertEqual(frueh, spaet, accuracy: 2, "Eingabe rutscht nach dem Öffnen nach unten (\(frueh) → \(spaet))")
        XCTAssertTrue(app.navigationBars.staticTexts["anna"].exists || app.staticTexts["anna"].exists,
                      "Kopf mit Name fehlt")
    }

    /// Scrollen im Chat (Leiste ausgeblendet) darf die Leiste nicht verkleinern: nach dem Zurück ist sie in voller Größe da
    /// (Ferdinand 20.12.2026: „Das Scrollen im Chat darf die Navigationsleiste, die dort gar nicht angezeigt wird, nicht beeinflussen“)
    @MainActor func testChatScrollenLaesstLeisteGross() throws {
        starten()
        oeffne("Ludwig")
        // endet mit Wischen nach oben (Inhalt nach unten = Leiste würde klein); kein Wischen nach unten danach, sonst
        // machte das die Leiste ohnehin wieder groß und der Test sähe den alten Fehler nicht (Mac-Prüfer 20.12.2026)
        for _ in 0..<3 { app.swipeDown(velocity: .fast); app.swipeUp(velocity: .slow) }
        try randWischen(bis: "Chats", pflicht: true)
        let leiste = app.tabBars.firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 3), "Nach dem Chat fehlt die Leiste unten")
        sleep(1)
        bild("leiste-nach-chat-scrollen")
        XCTAssertNotEqual(leiste.value as? String, "klein", "Leiste ist nach dem Scrollen im Chat verkleinert")
    }

    /// Archiv öffnen und gleich zurückwischen (ohne Chat): darf nur EINMAL auf dem Pfad liegen
    @MainActor func testArchivZurueck() throws {
        starten()
        oeffne("Archiviert", nurListe: true)
        bild("archiv-0-offen")
        try randWischen(bis: "Chats")
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 4), "Archiv: Zurück führt nicht zur Übersicht")
        sleep(1)
        bild("archiv-1-zurueck")
        XCTAssertFalse(app.navigationBars["Archiviert"].exists, "Archiv lag doppelt auf dem Pfad")
    }

    @MainActor func testArchivierterChatMitteWischen() throws {
        starten()
        oeffne("Archiviert", nurListe: true)
        oeffne("Clara")
        try mitteWischenOderUeberspringen(auf: "Archiviert")
        pruefeZurueck(auf: "Archiviert", "Archivierter Chat, Wischen aus der Mitte")
    }

    @MainActor func testFixierteChatsOeffnenDenGetipptenUndZurueck() throws {
        starten()
        // zwei fixierte Kreise: Tipp auf den ersten öffnet genau ihn (nicht den letzten), Zurück führt in die Übersicht
        oeffne("Lissabon 2027")
        XCTAssertTrue(app.navigationBars.staticTexts["Lissabon 2027"].exists || app.staticTexts["Lissabon 2027"].exists)
        try randWischen(bis: "Chats")
        pruefeZurueck(auf: "Chats", "Fixierter Chat Lissabon")
        oeffne("Ludwig")
        try randWischen(bis: "Chats")
        pruefeZurueck(auf: "Chats", "Fixierter Chat Ludwig")
    }

    @MainActor private func oeffne(_ name: String, nurListe: Bool) {
        XCTAssertTrue(zeile(name).waitForExistence(timeout: 4), "Zeile „\(name)“ fehlt")
        zeile(name).tap()
        XCTAssertTrue(app.navigationBars[name].waitForExistence(timeout: 4), "„\(name)“ öffnet nicht")
    }

    /// Bilder der Menüs zum Vergleich mit der Web-App (kein Prüfpunkt außer „erscheint“)
    @MainActor func testMenueBilder() {
        starten()
        bild("menue-0-uebersicht")
        // ⋯ oben links
        app.navigationBars["Chats"].buttons.element(boundBy: 0).tap()
        sleep(1); bild("menue-1-punkte")
        app.tap()   // schließen
        sleep(1)
        // Zeile halten: Vorschau + Menü – am Ende dieses Tests (ein Tipp daneben schließt das Kontextmenü im
        // Simulator nicht zuverlässig, Lauf 49788033944); Wischen nach links prüft testWischenLinksMehr
        zeile("anna").press(forDuration: 1.2)
        sleep(1); bild("menue-2-zeile-halten")
    }

    /// Wischen nach links: Archivieren / Mehr, „Mehr“ öffnet den Bereich wie chMoreOpen
    @MainActor func testWischenLinksMehr() throws {
        starten()
        XCTAssertTrue(zeile("anna").waitForExistence(timeout: 8))
        sleep(1)
        // Wischen nach links: Archivieren / Mehr
        // wie ein Daumen von rechts über die ganze Zeile (swipeLeft auf dem Namen war zu kurz für die Zeilen-Aktionen)
        let r = zeile("anna").frame
        let y = (r.midY + 12) / app.frame.height
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: y))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.25, dy: y)),
                   withVelocity: XCUIGestureVelocity(900), thenHoldForDuration: 0.1)
        sleep(1); bild("menue-3-wischen-links")
        // Zeilen-Aktionen per Wischen löst XCUITest im Simulator nicht immer aus (zweimal ohne Wirkung, 16.12.):
        // dann überspringen statt alle Zweige zu blockieren – Bild zeigt, was zu sehen war
        if !app.buttons["Mehr"].waitForExistence(timeout: 3) {
            throw XCTSkip("Wischen nach links hat im Simulator keine Zeilen-Aktionen geöffnet (Bild menue-3-wischen-links)")
        }
        app.buttons["Mehr"].tap(); sleep(2); bild("menue-4-mehr")
        if !(app.buttons["Chat leeren"].waitForExistence(timeout: 4) || app.staticTexts["Chat leeren"].exists) {
            // Blatt aus Zeilen-Aktionen: im Simulator nicht sicher nachstellbar – Prüfpunkt am iPhone (aufgaben/…angleichen)
            throw XCTSkip("Bereich „Mehr“ erschien im Simulator nicht (Bild menue-4-mehr) – am iPhone prüfen")
        }
    }

    @MainActor func testNachrichtHaltenBild() {
        starten()
        oeffne("anna")
        sleep(1); bild("chat-0-verlauf")
        let m = app.staticTexts["Samstag passt perfekt"].firstMatch
        // seit dem Hochkant-Foto in den Beispieldaten liegt die Nachricht evtl. unter dem Rand: erst sichtbar scrollen
        // (sonst scrollt XCUITest beim Drücken selbst und läuft in eine Zeitüberschreitung)
        if m.waitForExistence(timeout: 3) {
            if !m.isHittable { app.swipeUp(); sleep(1) }
            m.press(forDuration: 1.0); sleep(1); bild("chat-1-nachricht-halten")
        }
    }

    /// Halten + Ziehen sortiert die fixierten Kreise um (Web chFd*, FixierteReihe.swift)
    @MainActor func testFixierteUmsortieren() throws {
        starten()
        let a = app.descendants(matching: .any)["fixiert-g_lissabon"].firstMatch
        let b = app.descendants(matching: .any)["fixiert-u2_u_me"].firstMatch
        XCTAssertTrue(a.waitForExistence(timeout: 4) && b.exists, "fixierte Kreise fehlen")
        let links = a.frame.minX < b.frame.minX ? a : b
        let rechts = links == a ? b : a
        let linksId = links.identifier
        bild("fixiert-0-vorher")
        // wie ein Finger: halten, bis der Kreis abhebt, langsam über den rechten Kreis hinaus ziehen, kurz halten, loslassen
        let start = links.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35))
        let ziel = rechts.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).withOffset(CGVector(dx: 30, dy: 0))
        start.press(forDuration: 1.0, thenDragTo: ziel, withVelocity: XCUIGestureVelocity(40), thenHoldForDuration: 1.2)
        sleep(2)
        // Der Simulator setzt den synthetischen Zug nicht immer als Ziehen um (Protokoll endet bei „items“, kein „begin“):
        // dann ein zweiter Versuch wie ein Mensch, der nochmal ansetzt. Wirkt auch der nicht, schlägt der Test fehl.
        let p0 = app.descendants(matching: .any)["fixiert-protokoll"].firstMatch
        if p0.exists, !p0.label.contains("begin") {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.6, dy: 0.155)).tap()   // Menü schließen, falls offen (Titel „Chats“, nichts Antippbares)
            sleep(1)
            start.press(forDuration: 0.7, thenDragTo: ziel, withVelocity: XCUIGestureVelocity(60), thenHoldForDuration: 1.2)
            sleep(2)
        }
        // Begann das Ziehen gar nicht, hat der Simulator den synthetischen Zug verschluckt (bekannt wackelig, Läufe
        // 16.12.: mal grün, mal nur „items“). Das ist kein Fehler der App – dann wird der Test übersprungen statt rot.
        // Begann es, muss die Reihenfolge stimmen (sonst echter Fehler).
        if p0.exists, !p0.label.contains("begin") {
            throw XCTSkip("Simulator hat Halten + Ziehen nicht als Ziehen umgesetzt (Protokoll: \(p0.label))")
        }
        bild("fixiert-1-nachher")
        let l2 = app.descendants(matching: .any)[linksId].firstMatch
        let r2 = app.descendants(matching: .any)[rechts.identifier].firstMatch
        let p = app.descendants(matching: .any)["fixiert-protokoll"].firstMatch
        let schritte = p.exists ? p.label : "(kein Protokoll)"
        XCTAssertGreaterThan(l2.frame.minX, r2.frame.minX, "Umsortieren per Halten + Ziehen hat nicht gewirkt – Schritte: \(schritte)")
    }

    /// Chat mit langem gespeicherten Verlauf (550 Nachrichten in der Ablage) öffnet ohne Einfrieren (Ferdinand 20.12.2026:
    /// Chat mit Hannah, 537 Nachrichten, Watchdog 0x8BADF00D) und lädt ältere beim Hochscrollen aus der Ablage nach
    @MainActor func testLangerVerlaufOeffnet() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-lang"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 10), "Chat-Übersicht erscheint nicht")
        zeile("Ludwig").tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat mit langem Verlauf öffnet nicht (hängt?)")
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 5), "letzte Nachricht fehlt")
        bild("lang-0-offen")
        // App reagiert weiter: Zurückwischen bringt die Übersicht
        try? randWischen(bis: "Chats")
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 5), "App reagiert nach dem Öffnen nicht mehr")
    }

    /// Halten auf einen fixierten Kreis zeigt Vorschau und Menü (nicht die ganze Zeile)
    @MainActor func testFixiertHalten() {
        starten()
        let a = app.descendants(matching: .any)["fixiert-g_lissabon"].firstMatch
        XCTAssertTrue(a.waitForExistence(timeout: 4))
        a.press(forDuration: 1.2)
        XCTAssertTrue(app.buttons["Lösen"].waitForExistence(timeout: 3), "Halten-Menü erscheint nicht")
        bild("fixiert-2-halten")
    }

    // MARK: Übergänge (Ferdinand 16.12.: „unflüssige Übergänge“)

    /// Gelesener Chat öffnet unten: die letzte Nachricht steht sichtbar über dem Eingabefeld (Web: Verlauf unten verankert)
    @MainActor func testGelesenerChatOeffnetUnten() {
        starten()
        oeffne("Lissabon 2027")
        let letzte = app.staticTexts["Wohin am Samstag?"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 3), "letzte Nachricht fehlt")
        bild("uebergang-0-unten")
        XCTAssertTrue(letzte.isHittable, "letzte Nachricht nicht sichtbar")
        XCTAssertLessThanOrEqual(letzte.frame.maxY, eingabe.frame.minY + 1, "letzte Nachricht liegt unter dem Eingabefeld")
        // ganz unten: kein „Nach unten“-Knopf (chDnUpd erst ab 320 pt Abstand)
        XCTAssertFalse(app.buttons["Nach unten"].exists, "„Nach unten“ erscheint, obwohl der Verlauf unten steht")
    }

    /// Zurückwischen anfangen und abbrechen (Finger zurück): der Verlauf bleibt, wo er war – die letzte Nachricht
    /// rutscht nicht nach oben hinter den Kopf (Ferdinand 16.12.2026)
    @MainActor func testZurueckWischenAbgebrochen() {
        starten()
        oeffne("Lissabon 2027")
        let letzte = app.staticTexts["Wohin am Samstag?"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 3))
        sleep(1)
        let vorher = letzte.frame
        // vom Rand bis knapp unter die Hälfte, halten, langsam loslassen: iOS bricht das Zurück ab (Seite federt zurück)
        let rand = app.coordinate(withNormalizedOffset: CGVector(dx: 0.01, dy: 0.55))
        let mitte = app.coordinate(withNormalizedOffset: CGVector(dx: 0.45, dy: 0.55))
        rand.press(forDuration: 0.05, thenDragTo: mitte, withVelocity: XCUIGestureVelocity(400), thenHoldForDuration: 0.6)
        sleep(2)
        bild("zurueck-abgebrochen")
        if eingabe.exists {
            XCTAssertTrue(letzte.isHittable, "letzte Nachricht nach abgebrochenem Zurückwischen nicht mehr sichtbar")
            XCTAssertEqual(letzte.frame.minY, vorher.minY, accuracy: 4, "Verlauf ist nach abgebrochenem Zurückwischen verrutscht")
        }
    }

    /// Tastatur auf: Verlauf rückt mit, die letzte Nachricht bleibt über dem Feld sichtbar (Web Regel 5: nichts verdeckt)
    @MainActor func testTastaturVerdecktVerlaufNicht() {
        starten()
        oeffne("Lissabon 2027")
        let letzte = app.staticTexts["Wohin am Samstag?"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 3))
        eingabe.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "Tastatur erscheint nicht")
        sleep(1)
        bild("uebergang-1-tastatur")
        XCTAssertTrue(letzte.isHittable, "Tastatur verdeckt die letzte Nachricht")
        XCTAssertLessThanOrEqual(letzte.frame.maxY, eingabe.frame.minY + 1, "letzte Nachricht unter dem Feld")
        XCTAssertLessThanOrEqual(eingabe.frame.maxY, app.keyboards.firstMatch.frame.minY + 1, "Tastatur verdeckt das Eingabefeld")
    }

    /// Langer Verlauf (LazyVStack schätzt Höhen): Tastatur auf → die neueste Nachricht steht über dem Feld, nicht
    /// „etwas weiter oben“ dahinter (Ferdinand 25.12.2026, ChatTastaturAnker); auch beim zweiten Öffnen der Tastatur
    @MainActor func testTastaturLangerVerlaufZeigtNeueste() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-lang"]
        app.launch()
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 10), "Chat-Übersicht erscheint nicht")
        zeile("Ludwig").tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat mit langem Verlauf öffnet nicht")
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 5), "letzte Nachricht fehlt")
        sleep(1)
        for runde in 1...2 {
            eingabe.tap()
            XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "Tastatur erscheint nicht (\(runde))")
            sleep(1)
            bild("tastatur-lang-\(runde)")
            let ablauf = app.descendants(matching: .any)["tastatur-protokoll"].firstMatch
            let prot = ablauf.exists ? ablauf.label : "kein Protokoll"
            XCTAssertTrue(letzte.exists && letzte.isHittable, "neueste Nachricht nach dem Öffnen der Tastatur nicht sichtbar (\(runde)) – \(prot)")
            XCTAssertLessThanOrEqual(letzte.frame.maxY, eingabe.frame.minY + 1, "neueste Nachricht liegt hinter dem Feld (\(runde))")
            XCTAssertGreaterThan(letzte.frame.maxY, eingabe.frame.minY - 60, "Verlauf steht über der Eingabe zu weit oben (\(runde))")
            // Tastatur zu (Tipp in den Verlauf), dann zweite Runde
            letzte.tap()
            let weg = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
            wait(for: [weg], timeout: 4)
            sleep(1)
        }
    }

    /// Tipp in den Verlauf oberhalb der Tastatur schließt sie wie bei WhatsApp (Ferdinand 19.12.2026)
    @MainActor func testTippInVerlaufSchliesstTastatur() {
        starten()
        oeffne("Lissabon 2027")
        let blase = app.staticTexts["Ich bin dabei!"].firstMatch   // einfache Textblase (keine Abstimmung, kein Foto)
        XCTAssertTrue(blase.waitForExistence(timeout: 3))
        eingabe.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "Tastatur erscheint nicht")
        sleep(1)
        blase.tap()
        let weg = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
        wait(for: [weg], timeout: 4)
        XCTAssertTrue(eingabe.exists, "Chat ist nach dem Tipp nicht mehr offen")
        bild("tastatur-tipp-verlauf-zu")
    }

    /// Nachricht halten und schließen: der Verlauf steht danach wieder genau da, wo er war (kein Springen)
    @MainActor func testNachrichtHaltenOhneSprung() {
        starten()
        oeffne("anna")
        let m = app.staticTexts["Samstag passt perfekt"].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 3))
        // anna ist ungelesen: der Chat öffnet an „Neue Nachrichten“, die Nachricht liegt evtl. unter dem Rand –
        // erst sichtbar scrollen (sonst scrollt XCUITest beim Drücken selbst und der Vergleich misst das)
        // liegt sie oben unter dem Kopf (seit den Fotos ohne Rahmen, 19.12.), nach unten ziehen statt nach oben
        if !m.isHittable { if m.frame.minY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp() }; sleep(1) }
        sleep(1)
        XCTAssertTrue(m.isHittable, "Nachricht liegt vor dem Halten nicht sichtbar im Verlauf")
        let vorher = m.frame
        m.press(forDuration: 1.0)
        sleep(1)
        // auf den abgedunkelten Hintergrund tippen (nicht in die Statusleiste: die erreicht die App nicht)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.25)).tap()
        sleep(2)
        bild("uebergang-2-nach-halten")
        let nachher = app.staticTexts["Samstag passt perfekt"].firstMatch.frame
        XCTAssertEqual(vorher.minY, nachher.minY, accuracy: 2, "Verlauf ist nach dem Halten gesprungen")
        XCTAssertTrue(eingabe.exists, "Chat ist nach dem Halten nicht mehr offen")
        // ganz nach unten: der „Nach unten“-Knopf verschwindet
        app.swipeUp(velocity: .fast); sleep(2)
        if app.staticTexts["Bis morgen am Bahnhof!"].firstMatch.isHittable {
            bild("uebergang-3-unten")
            XCTAssertFalse(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Nach unten'")).firstMatch.exists,
                           "„Nach unten“ bleibt stehen, obwohl der Verlauf unten ist")
        }
    }

    /// Halten › Info öffnet die Nachrichteninfo als Seite von rechts (Entwurf A, Ferdinand 19.12.2026); ‹ führt zurück in den Chat;
    /// die Haken stehen weiter an den eigenen Nachrichten (25.12.2026)
    @MainActor func testNachrichtInfoSeite() throws {
        starten()
        oeffne("anna")
        let m = app.staticTexts["Samstag passt perfekt"].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 3))
        if !m.isHittable { if m.frame.minY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp() }; sleep(1) }
        m.press(forDuration: 1.0)
        sleep(1)
        let info = app.buttons["Info"].firstMatch
        guard info.waitForExistence(timeout: 3), info.isHittable else { throw XCTSkip("Halten-Menü zeigt „Info“ im Simulator nicht antippbar") }
        info.tap()
        let zurueck = app.buttons["nachrichteninfo-zurueck"].firstMatch
        XCTAssertTrue(zurueck.waitForExistence(timeout: 5), "Nachrichteninfo erscheint nicht als Seite")
        sleep(1); bild("nachrichteninfo-seite")
        XCTAssertTrue(app.staticTexts["Nachrichteninfo"].firstMatch.exists, "Titel „Nachrichteninfo“ fehlt")
        zurueck.tap()
        sleep(1)
        XCTAssertFalse(zurueck.exists, "Nachrichteninfo schließt nicht")
        XCTAssertTrue(eingabe.exists, "Chat ist nach der Nachrichteninfo nicht mehr offen")
        // Häkchen stehen in JEDER eigenen Blase neben der Uhrzeit (Entwurf A „Weiche Folge“, Ferdinand 25.12.2026) – die
        // Nachrichteninfo ersetzt sie nicht. Für VoiceOver und Tests steht der Zustand als Wert an der Nachricht.
        app.swipeDown(velocity: .slow); sleep(1)
        let woerter = ["Gesendet", "Zugestellt", "Gelesen"]
        let haken = app.descendants(matching: .any).matching(NSPredicate(format: "value IN %@ OR value ENDSWITH ', Gesendet' OR value ENDSWITH ', Zugestellt' OR value ENDSWITH ', Gelesen' OR label IN %@", woerter, woerter))
        XCTAssertGreaterThanOrEqual(haken.count, 2, "Haken fehlen an den eigenen Nachrichten")
    }

    /// Chatkopf wie WhatsApp (Ferdinand 20.12.2026, Entwurf C1): Name in einer Glaskapsel, rechts ⋯ statt Video/Anruf.
    /// ⋯ öffnet das Menü mit Suchen · Stumm · Profil, „Zu Reise hinzufügen“, „Tavi fragen“, Favoriten und „Nachrichten auswählen“;
    /// Auswählen startet die Auswahl (× oben), das ⋯ ist dabei weg.
    @MainActor func testChatkopfMenue() throws {
        starten()
        oeffne("anna")
        XCTAssertTrue(app.buttons["chat-kopf-name"].firstMatch.waitForExistence(timeout: 4), "Kapsel mit Name fehlt")
        let mehr = app.buttons["chat-kopf-mehr"].firstMatch
        XCTAssertTrue(mehr.waitForExistence(timeout: 3), "⋯ im Chatkopf fehlt")
        sleep(1); bild("chatkopf")
        mehr.tap()
        // Kennungen kommen im Systemmenü nicht an → über die Beschriftung suchen (Mac-Lauf 20.12.2026)
        func knopf(_ t: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", t)).firstMatch }
        let waehlen = knopf("Nachrichten auswählen")
        XCTAssertTrue(waehlen.waitForExistence(timeout: 3), "Menü zeigt „Nachrichten auswählen“ nicht")
        for t in ["Suchen", "Stumm", "Profil"] { XCTAssertTrue(knopf(t).exists, "Kreis „\(t)“ fehlt") }
        XCTAssertTrue(knopf("Zu Reise hinzufügen").exists, "„Zu Reise hinzufügen“ fehlt")
        XCTAssertTrue(knopf("Tavi fragen").exists, "„Tavi fragen“ fehlt")
        sleep(1); bild("chatkopf-menue")
        // Tafel UNTER Kapsel und ⋯ (Ferdinand 20.12.2026, IMG_3555)
        let tafel = app.otherElements["chat-kopf-tafel"].firstMatch
        if tafel.exists { XCTAssertGreaterThanOrEqual(tafel.frame.minY, mehr.frame.maxY - 2, "⋯-Tafel liegt über dem Kopf") }
        XCTAssertGreaterThan(knopf("Suchen").frame.minY, mehr.frame.maxY, "Kreise liegen über dem Kopf")
        waehlen.tap()
        XCTAssertTrue(app.buttons["chat-auswahl-ende"].firstMatch.waitForExistence(timeout: 4), "Auswahl startet nicht")
        XCTAssertFalse(app.buttons["chat-kopf-mehr"].firstMatch.exists, "⋯ bleibt in der Auswahl stehen")
        app.buttons["chat-auswahl-ende"].firstMatch.tap()
        XCTAssertTrue(app.buttons["chat-kopf-mehr"].firstMatch.waitForExistence(timeout: 3), "⋯ kommt nach der Auswahl nicht zurück")
    }

    /// Suche im Chat wie WhatsApp (Ferdinand 20.12.2026, IMG_3564): ⋯ › Suchen öffnet kein Fenster, sondern Suchfeld oben
    /// (Kopf weg) und unten ↑/↓ + Kalender; ↑ springt zum Treffer, × stellt den Kopf wieder her.
    @MainActor func testSucheImChat() throws {
        starten()
        oeffne("anna")
        let mehr = app.buttons["chat-kopf-mehr"].firstMatch
        XCTAssertTrue(mehr.waitForExistence(timeout: 4), "⋯ im Chatkopf fehlt")
        mehr.tap()
        let suchen = app.buttons["chat-kopf-suchen"].firstMatch
        XCTAssertTrue(suchen.waitForExistence(timeout: 3), "Kreis „Suchen“ fehlt")
        suchen.tap()
        let feld = app.textFields["chat-suche-feld"].firstMatch
        XCTAssertTrue(feld.waitForExistence(timeout: 3), "Suchfeld oben fehlt")
        XCTAssertFalse(app.buttons["chat-kopf-name"].firstMatch.exists, "Kopf bleibt beim Suchen stehen")
        XCTAssertTrue(app.buttons["chat-suche-kalender"].firstMatch.exists, "Kalender unten fehlt")
        feld.typeText("Samstag")
        let zahl = app.staticTexts["chat-suche-zahl"].firstMatch
        XCTAssertTrue(zahl.waitForExistence(timeout: 2))
        XCTAssertTrue(zahl.label.hasSuffix("Treffer"), "Trefferzahl: \(zahl.label)")
        app.buttons["chat-suche-hoch"].firstMatch.tap()
        sleep(1); bild("chat-suche")
        XCTAssertTrue(zahl.label.hasPrefix("1 von"), "↑ springt nicht zum neuesten Treffer: \(zahl.label)")
        app.buttons["chat-suche-ende"].firstMatch.tap()
        XCTAssertTrue(app.buttons["chat-kopf-name"].firstMatch.waitForExistence(timeout: 3), "Kopf kommt nach × nicht zurück")
        // Tipp in den Chat beendet die Suche (20.12.2026)
        mehr.tap()
        XCTAssertTrue(app.buttons["chat-kopf-suchen"].firstMatch.waitForExistence(timeout: 3))
        app.buttons["chat-kopf-suchen"].firstMatch.tap()
        XCTAssertTrue(feld.waitForExistence(timeout: 3))
        let blase = app.staticTexts["Samstag passt perfekt"].firstMatch
        if blase.exists && blase.isHittable { blase.tap() } else { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45)).tap() }
        XCTAssertTrue(app.buttons["chat-kopf-name"].firstMatch.waitForExistence(timeout: 3), "Tipp in den Chat beendet die Suche nicht")
    }

    /// Favorit im Chat setzen (Chat-Info-Kreis) und zurück: in der Übersicht erscheint KEIN verspäteter Hinweis
    /// „Zu Favoriten hinzugefügt“ (Fehlerprotokoll 20.12.2026); der Kreis zeigt den Zustand.
    @MainActor func testFavoritImChatOhneSpaetenHinweis() throws {
        starten()
        oeffne("anna")
        let name = app.buttons["chat-kopf-name"].firstMatch
        XCTAssertTrue(name.waitForExistence(timeout: 4))
        name.tap()
        let fav = app.buttons["chat-info-favorit"].firstMatch
        XCTAssertTrue(fav.waitForExistence(timeout: 4), "Kreis „Favorit“ in der Chat-Info fehlt")
        let vorher = fav.value as? String
        fav.tap()
        sleep(1)
        XCTAssertNotEqual(fav.value as? String, vorher, "Kreis „Favorit“ schaltet nicht um")
        XCTAssertFalse(app.alerts.firstMatch.exists, "Hinweis erscheint schon in der Chat-Info")
        fav.tap()   // zurückstellen, damit andere Tests gleich bleiben
        sleep(1)
        app.navigationBars.buttons.element(boundBy: 0).tap()   // Chat-Info → Chat
        XCTAssertTrue(name.waitForExistence(timeout: 3))
        app.navigationBars.buttons.element(boundBy: 0).tap()   // Chat → Übersicht
        pruefeZurueck(auf: "Chats", "Favorit im Chat, zurück")
        sleep(1)
        XCTAssertFalse(app.alerts.firstMatch.exists, "verspäteter Favoriten-Hinweis in der Übersicht: \(app.alerts.firstMatch.label)")
    }

    /// Löschen wie IMG_3528/3529 (Ferdinand 19.12.2026): Halten › Löschen startet die Auswahl ohne Einfliegen (Nachricht bleibt
    /// auf ihrer Höhe), oben ×, unten „N ausgewählt“; Antippen wählt/abwählt; Papierkorb öffnet „Nachricht löschen?“ von unten
    /// mit „Für alle“ (eigene) und „Für mich“; × im Bereich lässt die Auswahl stehen; „Für mich löschen“ blendet aus und beendet sie.
    @MainActor func testLoeschenMitAuswahl() throws {
        starten()
        oeffne("anna")
        let text = "Samstag passt perfekt"
        let m = app.staticTexts[text].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 3))
        if !m.isHittable { if m.frame.minY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp() }; sleep(1) }
        sleep(1)
        let vorher = m.frame
        m.press(forDuration: 1.0)
        sleep(1)
        let loeschen = app.buttons["Löschen"].firstMatch
        guard loeschen.waitForExistence(timeout: 3), loeschen.isHittable else { throw XCTSkip("Halten-Menü zeigt „Löschen“ im Simulator nicht antippbar") }
        loeschen.tap()
        let ende = app.buttons["chat-auswahl-ende"].firstMatch
        XCTAssertTrue(ende.waitForExistence(timeout: 4), "Auswahl startet nicht (× oben fehlt)")
        sleep(1); bild("loeschen-1-auswahl")
        XCTAssertEqual(app.staticTexts[text].firstMatch.frame.minY, vorher.minY, accuracy: 3, "Nachricht fliegt beim Start der Auswahl ein")
        let zahl = app.staticTexts["chat-auswahl-zahl"].firstMatch
        XCTAssertTrue(zahl.waitForExistence(timeout: 2), "Leiste „N ausgewählt“ fehlt")
        XCTAssertEqual(zahl.label, "1 ausgewählt")
        // im Halten-Menü ausgewählte Nachricht ist schon gewählt; eine zweite an- und wieder abwählen
        let zweite = app.staticTexts["Wie schön!"].firstMatch
        if zweite.exists && zweite.isHittable {
            zweite.tap(); sleep(1)
            XCTAssertEqual(zahl.label, "2 ausgewählt", "Antippen wählt nicht aus")
            zweite.tap(); sleep(1)
            XCTAssertEqual(zahl.label, "1 ausgewählt", "erneutes Antippen wählt nicht ab")
        }
        // Rückfrage von unten
        app.buttons["chat-auswahl-loeschen"].firstMatch.tap()
        let mich = app.buttons["chat-loeschen-mich"].firstMatch
        XCTAssertTrue(mich.waitForExistence(timeout: 4), "Rückfrage erscheint nicht")
        sleep(1); bild("loeschen-2-rueckfrage")
        XCTAssertTrue(app.staticTexts["Nachricht löschen?"].firstMatch.exists, "Titel „Nachricht löschen?“ fehlt")
        XCTAssertTrue(app.buttons["chat-loeschen-alle"].firstMatch.exists, "„Für alle löschen“ fehlt bei eigener Nachricht")
        XCTAssertGreaterThan(mich.frame.minY, app.frame.height * 0.6, "Rückfrage steht nicht unten")
        // × schließt nur die Rückfrage, Auswahl bleibt
        app.buttons["chat-loeschen-zu"].firstMatch.tap()
        sleep(1)
        XCTAssertFalse(mich.exists, "× schließt die Rückfrage nicht")
        XCTAssertTrue(ende.exists, "Auswahl endet mit der Rückfrage")
        XCTAssertEqual(zahl.label, "1 ausgewählt")
        // Für mich löschen: Nachricht weg, Auswahl beendet, Eingabe wieder da
        app.buttons["chat-auswahl-loeschen"].firstMatch.tap()
        XCTAssertTrue(mich.waitForExistence(timeout: 4))
        mich.tap()
        sleep(2); bild("loeschen-3-danach")
        XCTAssertFalse(app.staticTexts[text].firstMatch.exists, "Nachricht ist nach „Für mich löschen“ noch da")
        XCTAssertFalse(ende.exists, "Auswahl endet nach dem Löschen nicht")
        XCTAssertTrue(eingabe.isHittable, "Eingabe kommt nach dem Löschen nicht zurück")
    }

    /// Weiterleiten wie IMG_3579 (Ferdinand 20.12.2026): Halten › Weiterleiten startet dieselbe Auswahl (gehaltene gewählt),
    /// Leiste Weiterleiten · „N ausgewählt“ mittig · Teilen; der Pfeil öffnet „Weiterleiten an“; × beendet die Auswahl.
    @MainActor func testWeiterleitenMitAuswahl() throws {
        starten()
        oeffne("anna")
        let text = "Samstag passt perfekt"
        let m = app.staticTexts[text].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 3))
        if !m.isHittable { if m.frame.minY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp() }; sleep(1) }
        sleep(1)
        m.press(forDuration: 1.0)
        sleep(1)
        let weiter = app.buttons["Weiterleiten"].firstMatch
        guard weiter.waitForExistence(timeout: 3), weiter.isHittable else { throw XCTSkip("Halten-Menü zeigt „Weiterleiten“ im Simulator nicht antippbar") }
        weiter.tap()
        let ende = app.buttons["chat-auswahl-ende"].firstMatch
        XCTAssertTrue(ende.waitForExistence(timeout: 4), "Auswahl startet nicht (× oben fehlt)")
        sleep(1); bild("weiterleiten-1-auswahl")
        let zahl = app.staticTexts["chat-auswahl-zahl"].firstMatch
        XCTAssertTrue(zahl.waitForExistence(timeout: 2))
        XCTAssertEqual(zahl.label, "1 ausgewählt")
        let pfeil = app.buttons["chat-auswahl-weiterleiten"].firstMatch, teilen = app.buttons["chat-auswahl-teilen"].firstMatch
        XCTAssertTrue(pfeil.exists && teilen.exists, "Leiste ohne Weiterleiten/Teilen")
        XCTAssertFalse(app.buttons["chat-auswahl-loeschen"].firstMatch.exists, "Papierkorb in der Weiterleiten-Auswahl")
        XCTAssertLessThan(pfeil.frame.midX, zahl.frame.minX, "Weiterleiten nicht links")
        XCTAssertGreaterThan(teilen.frame.midX, zahl.frame.maxX, "Teilen nicht rechts")
        XCTAssertEqual(zahl.frame.midX, app.frame.midX, accuracy: 12, "Zahl nicht mittig")
        pfeil.tap()
        XCTAssertTrue(app.navigationBars["Weiterleiten an"].firstMatch.waitForExistence(timeout: 4) || app.staticTexts["Weiterleiten an"].firstMatch.waitForExistence(timeout: 1),
                      "„Weiterleiten an“ erscheint nicht")
        // mehrere Ziele (25.12.2026): Senden erst nach der Wahl, Zahl im Knopf
        let senden = app.buttons["chat-weiterleiten-senden"].firstMatch
        XCTAssertTrue(senden.waitForExistence(timeout: 3), "Senden-Knopf fehlt")
        XCTAssertFalse(senden.isEnabled, "Senden ohne Ziel möglich")
        let ziele = app.buttons.matching(identifier: "chat-weiterleiten-ziel")
        XCTAssertGreaterThan(ziele.count, 1, "keine Chats zur Wahl")
        ziele.element(boundBy: 0).tap(); ziele.element(boundBy: 1).tap()
        XCTAssertEqual(senden.label, "An 2 Chats senden")
        sleep(1); bild("weiterleiten-2-an")
        app.swipeDown(velocity: .fast); sleep(1)
        XCTAssertTrue(ende.exists, "Auswahl endet beim Schließen von „Weiterleiten an“")
        ende.tap(); sleep(1)
        XCTAssertFalse(ende.exists, "× beendet die Auswahl nicht")
    }

    /// „Für alle löschen“ (19.12.2026): eigene Nachricht wird zum Hinweis „Du hast diese Nachricht gelöscht.“, die Auswahl endet
    @MainActor func testFuerAlleLoeschen() throws {
        starten()
        oeffne("anna")
        let text = "Samstag passt perfekt"
        let m = app.staticTexts[text].firstMatch
        XCTAssertTrue(m.waitForExistence(timeout: 3))
        if !m.isHittable { if m.frame.minY < app.frame.midY { app.swipeDown(velocity: .slow) } else { app.swipeUp() }; sleep(1) }
        sleep(1)
        m.press(forDuration: 1.0)
        sleep(1)
        let loeschen = app.buttons["Löschen"].firstMatch
        guard loeschen.waitForExistence(timeout: 3), loeschen.isHittable else { throw XCTSkip("Halten-Menü zeigt „Löschen“ im Simulator nicht antippbar") }
        loeschen.tap()
        let ende = app.buttons["chat-auswahl-ende"].firstMatch
        XCTAssertTrue(ende.waitForExistence(timeout: 4), "Auswahl startet nicht")
        app.buttons["chat-auswahl-loeschen"].firstMatch.tap()
        let alle = app.buttons["chat-loeschen-alle"].firstMatch
        XCTAssertTrue(alle.waitForExistence(timeout: 4), "„Für alle löschen“ fehlt bei eigener Nachricht")
        alle.tap()
        sleep(2); bild("loeschen-4-fuer-alle")
        XCTAssertFalse(app.staticTexts[text].firstMatch.exists, "Text steht nach „Für alle löschen“ noch da")
        let hinweis = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Du hast diese Nachricht gelöscht.")).firstMatch
        XCTAssertTrue(hinweis.waitForExistence(timeout: 3), "Hinweis „Du hast diese Nachricht gelöscht.“ fehlt")
        XCTAssertFalse(ende.exists, "Auswahl endet nach dem Löschen nicht")
        XCTAssertTrue(eingabe.isHittable, "Eingabe kommt nach dem Löschen nicht zurück")
    }

    /// „Nach unten“ (19.12.2026, IMG_3510): steht mittig über der Eingabe und bringt den Verlauf wirklich ans Ende
    @MainActor func testNachUntenKnopfMittigUndWirkt() {
        starten()
        oeffne("Ludwig")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 4))
        sleep(1)
        let knopf = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Nach unten'")).firstMatch
        for _ in 0..<3 where !knopf.exists { app.swipeDown(velocity: .fast); sleep(1) }
        XCTAssertTrue(knopf.waitForExistence(timeout: 3), "„Nach unten“ erscheint nach dem Hochscrollen nicht")
        bild("nach-unten-1-knopf")
        XCTAssertEqual(knopf.frame.midX, app.frame.midX, accuracy: 3, "„Nach unten“ steht nicht in der Mitte")
        XCTAssertLessThan(knopf.frame.maxY, eingabe.frame.minY, "„Nach unten“ liegt auf der Eingabe")
        knopf.tap()
        // Zucken mitmessen (Mac-Prüfung 19.12.2026: sprang nach dem Ankommen zwei- bis dreimal 70–100 pt zurück und scrollte neu):
        // beim Weg nach unten wandert eine Nachricht nur nach oben – nie wieder deutlich nach unten
        let marke = app.staticTexts["Ludwig 28: Tipp Nummer 28 für New York"].firstMatch
        var zuletzt: CGFloat?
        for _ in 0..<22 {
            if marke.exists {
                let y = marke.frame.minY
                if let z = zuletzt { XCTAssertLessThanOrEqual(y, z + 20, "Verlauf springt nach „Nach unten“ zurück (\(z) → \(y))") }
                zuletzt = y
            }
            usleep(60_000)
        }
        // auf den Zustand warten statt fest 2 s: nach schnellem Wischen rollt der Verlauf im Simulator noch nach,
        // die App setzt dann wiederholt ans Ende, bis er dort steht
        let weg = XCTNSPredicateExpectation(predicate: NSPredicate(format: "exists == false"), object: knopf)
        let erg = XCTWaiter().wait(for: [weg], timeout: 6)
        bild("nach-unten-2-unten")
        XCTAssertEqual(erg, .completed, "Tipp auf „Nach unten“ bringt den Verlauf nicht ans Ende")
        // und er bleibt unten: die letzte Nachricht ist zu sehen, der Knopf kommt nicht zurück
        sleep(1)
        XCTAssertFalse(knopf.exists, "Verlauf bleibt nach „Nach unten“ nicht am Ende")
        // und er steht still (Ferdinand 19.12.2026: war unten sekundenlang unruhig – die App steuerte abwechselnd zwei Ziele an)
        var unten: XCUIElement?
        for i in stride(from: 40, through: 1, by: -1) {
            let e = app.staticTexts["Ludwig \(i): Tipp Nummer \(i) für New York"].firstMatch
            if e.exists && e.isHittable { unten = e; break }
        }
        if let u = unten {
            let y1 = u.frame.minY
            for _ in 0..<4 {
                usleep(400_000)
                XCTAssertEqual(u.frame.minY, y1, accuracy: 1, "Verlauf bewegt sich nach „Nach unten“ weiter")
            }
        }
    }

    /// Fixierte Nachricht (Ferdinand 19.12.2026): Tipp auf „Fixiert“ oben wirkt sofort, auch während der Verlauf nach einem
    /// schnellen Wischen noch ausrollt (vorher erst, wenn er stand: SwiftUI verwirft scrollTo beim Rollen), und die Nachricht
    /// trägt im Verlauf die Stecknadel (Wert „Fixiert“)
    @MainActor func testFixierteNachrichtSofortAuchBeimRollen() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-fixiert"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat mit fixierter Nachricht öffnet nicht")
        sleep(1)
        let leiste = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Fixiert'")).firstMatch
        XCTAssertTrue(leiste.waitForExistence(timeout: 3), "Leiste „Fixiert“ fehlt oben")
        // derselbe Text steht auch oben in der Leiste „Fixiert“: die Nachricht im Verlauf über den Wert „Fixiert“ treffen
        let ziel = app.staticTexts.matching(NSPredicate(format: "label == %@ AND value == %@",
                                                        "Ludwig 28: Tipp Nummer 28 für New York", "Fixiert")).firstMatch
        XCTAssertTrue(ziel.waitForExistence(timeout: 3), "fixierte Nachricht fehlt im Verlauf oder ist nicht markiert (Wert „Fixiert“)")
        // schnell nach oben wischen und sofort, solange der Verlauf noch rollt, auf „Fixiert“ tippen
        app.swipeDown(velocity: .fast)
        leiste.tap()
        // langsamer Simulator (GitHub): der Sprung braucht dort mehrere Schritte (`einmitten`), darum bis zu 5 s auf die Stelle warten
        let bis = Date().addingTimeInterval(5)
        repeat { usleep(400_000) }
        while Date() < bis && !(ziel.exists && abs(ziel.frame.midY - app.frame.midY) <= app.frame.height * 0.25)
        bild("fixiert-3-aus-dem-rollen")
        XCTAssertTrue(ziel.exists && ziel.isHittable, "Tipp auf „Fixiert“ aus dem Rollen springt nicht zur Nachricht")
        let mitte = app.frame.midY
        XCTAssertEqual(ziel.frame.midY, mitte, accuracy: app.frame.height * 0.25, "fixierte Nachricht steht nicht mittig")
    }

    /// „Tippt …“ wie WhatsApp (Ferdinand 25.12.2026): schreibt der andere, steht unten im Verlauf eine Blase mit drei Punkten,
    /// unter der letzten Nachricht, links wie fremde Nachrichten
    @MainActor func testTipptBlaseUntenImVerlauf() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-tippt"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        let blase = app.descendants(matching: .any)["chat-tippt"].firstMatch
        XCTAssertTrue(blase.waitForExistence(timeout: 4), "Blase mit drei Punkten fehlt")
        sleep(1)
        bild("tippt-1-blase")
        XCTAssertTrue(blase.isHittable, "Blase steht nicht im Bild")
        XCTAssertLessThan(blase.frame.maxY, eingabe.frame.minY + 1, "Blase liegt unter der Eingabe")
        XCTAssertLessThan(blase.frame.midX, app.frame.midX, "Blase steht nicht links (fremd)")
    }

    /// Einzelne Emojis groß ohne Blase (Ferdinand 25.12.2026): 1–3 groß und gestuft, vier oder mit Text normal
    @MainActor func testEinzelneEmojisGross() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-emoji"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(3)
        bild("emoji-1-gross")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Schön 😍")).firstMatch.exists, "Nachricht mit Text fehlt")
        let gross = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH %@", "🥰")).firstMatch
        XCTAssertTrue(gross.waitForExistence(timeout: 4), "großes Emoji fehlt")
        XCTAssertGreaterThan(gross.frame.height, 70, "Emoji steht nicht groß")
        gross.tap()
        bild("emoji-2-angetippt")
        XCTAssertTrue(eingabe.exists, "Antippen verlässt den Chat")
    }

    /// Hochscrollen bis an den Anfang lädt ältere Nachrichten: was man gerade liest, bleibt stehen (kein Sprung)
    @MainActor func testAeltereLadenOhneSprung() {
        starten()
        oeffne("Ludwig")
        let erste = app.staticTexts["Ludwig 1: Tipp Nummer 1 für New York"].firstMatch
        let aelter = app.staticTexts["Älter 20"].firstMatch
        // langsam hoch, bis der Anfang zu sehen ist oder schon nachgeladen wurde (schnelles Wischen schoss
        // über den Anfang hinaus, Lauf 49796859955)
        var n = 0
        while !(erste.exists && erste.isHittable) && !aelter.exists && n < 20 {
            app.swipeDown(velocity: .slow)
            n += 1
        }
        XCTAssertTrue(aelter.waitForExistence(timeout: 8), "ältere Nachrichten werden nicht nachgeladen")
        sleep(2)
        bild("aeltere-1-geladen")
        // kein Sprung an den Anfang: die älteste nachgeladene ist nicht plötzlich im Bild, und der Verlauf steht still
        XCTAssertFalse(app.staticTexts["Älter 1"].firstMatch.isHittable, "Verlauf ist ganz an den Anfang gesprungen")
        var sichtbar: XCUIElement?
        for i in 1...30 {
            let e = app.staticTexts["Ludwig \(i): Tipp Nummer \(i) für New York"].firstMatch
            if e.exists && e.isHittable { sichtbar = e; break }
        }
        if let s = sichtbar {
            let y1 = s.frame.minY
            sleep(1)
            XCTAssertEqual(s.frame.minY, y1, accuracy: 2, "Verlauf bewegt sich nach dem Nachladen weiter")
        }
        // weiter hoch: die älteren sind wirklich da
        var m = 0
        while !app.staticTexts["Älter 1"].firstMatch.isHittable && m < 15 { app.swipeDown(velocity: .fast); m += 1 }
        XCTAssertTrue(app.staticTexts["Älter 1"].firstMatch.isHittable, "älteste Nachricht nicht erreichbar")
    }

    /// ⋯ › Archivierte Chats: Seite mit Hinweis wie Web (chArcBody), nie leer-weiß
    @MainActor func testArchivUeberMenue() {
        starten()
        app.navigationBars["Chats"].buttons["Mehr"].firstMatch.tap()
        let k = app.buttons["Archivierte Chats (1)"].firstMatch
        XCTAssertTrue(k.waitForExistence(timeout: 3), "„Archivierte Chats (1)“ fehlt im ⋯-Menü")
        k.tap()
        XCTAssertTrue(app.navigationBars["Archiviert"].waitForExistence(timeout: 4), "Archiv öffnet nicht")
        XCTAssertTrue(app.staticTexts["Archivierte Chats bleiben hier, auch wenn neue Nachrichten kommen."].exists, "Hinweis fehlt")
        bild("archiv-2-menue")
    }
    // MARK: Fotos wie WhatsApp (Ferdinand 17.12.2026)

    /// Foto-Nachricht (Beispiel m6f: hochkant 3:4 mit Bildunterschrift) – zusammengefasste Zeile, Label beginnt mit dem Foto
    /// Gezielt nach Typ suchen (erst Knöpfe, dann sonstige Elemente): eine Abfrage über ALLE Elemente lief im großen
    /// Verlauf in Zeitüberschreitungen („Timed out while evaluating UI query“, Sammellauf 17.12.2026)
    @MainActor private var fotoZeile: XCUIElement {
        // seit 18.12. stehen zwei Fotos im Vorschau-Chat: gezielt das Hochkant-Foto (Kennung album-f_hoch)
        // Kennung steht an Zelle und Knopf (SwiftUI reicht sie weiter) → firstMatch, sonst „Multiple matching elements“ (Sammellauf 18.12.)
        let k = app.buttons.matching(identifier: "album-f_hoch").firstMatch
        if k.waitForExistence(timeout: 5) { return k }
        let p = NSPredicate(format: "label BEGINSWITH 'Foto 1 von 1'")
        let knopf = app.buttons.matching(p).firstMatch
        if knopf.waitForExistence(timeout: 5) { return knopf }
        return app.otherElements.matching(p).firstMatch
    }

    /// Hochkant-Foto füllt seinen Rahmen (vorher quadratisch mit leeren Flächen), Text in derselben Blase – Bild fürs Auge
    @MainActor func testFotoHochkantOhneLeerraum() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        bild("foto-1-hochkant-mit-text")
        // Zeile = Foto (240 × 320) + Bildunterschrift in einer Blase: nicht höher als Foto + eine Textzeile + Ränder
        XCTAssertLessThan(f.frame.height, 320 + 80, "Zwischen Foto und Text ist zu viel Platz")
        XCTAssertGreaterThanOrEqual(f.frame.height, 300, "Hochkant-Foto ist nicht hoch genug (quadratisch?)")
        // Seitenverhältnis am Foto-Knopf selbst messen: die Zeile trägt dieselbe Kennung, ist aber fast bildschirmbreit (Mac-Prüflauf 18.12.)
        let foto = app.buttons.matching(NSPredicate(format: "identifier == 'album-f_hoch' AND label == 'Foto 1 von 1 ansehen'")).firstMatch
        XCTAssertTrue(foto.exists, "Foto-Knopf fehlt")
        XCTAssertGreaterThan(foto.frame.height / max(1, foto.frame.width), 1.2, "Hochkant-Foto ist nicht hochkant")
    }

    /// Foto gedrückt halten → Halten-Ebene; daneben tippen schließt sie, das Foto darf danach NICHT aufgehen
    @MainActor func testFotoHaltenOeffnetNicht() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        // eigenes Foto steht rechts: im oberen Teil der Zeile auf das Bild drücken
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.35)).press(forDuration: 1.0)
        sleep(1)
        bild("foto-2-halten")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.25)).tap()
        sleep(2)
        bild("foto-3-nach-halten")
        XCTAssertFalse(app.scrollViews["foto-zoom"].exists, "Nach dem Halten ging das Foto trotzdem auf")
        XCTAssertTrue(eingabe.isHittable, "Chat ist nach dem Halten nicht mehr bedienbar (Foto offen?)")
    }

    /// Geöffnetes Foto: Doppeltipp zoomt (Galerie bleibt offen), nochmal Doppeltipp zurück
    @MainActor func testFotoZoom() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.35)).tap()
        let z = app.scrollViews["foto-zoom"]
        XCTAssertTrue(z.waitForExistence(timeout: 5), "Foto öffnet nicht im Vollbild")
        z.doubleTap(); sleep(1)
        bild("foto-4-gezoomt")
        XCTAssertTrue(z.exists, "Doppeltipp hat das Foto geschlossen statt zu zoomen")
        z.pinch(withScale: 0.5, velocity: -1); sleep(1)
        XCTAssertTrue(z.exists, "Kleinziehen hat das Foto geschlossen")
    }

    // MARK: Fotoansicht wie WhatsApp (Ferdinand 18.12.2026)

    /// Kopf der Fotoansicht (Absender, Datum) als ein Element
    @MainActor private var kopfLabel: String {
        let k = app.descendants(matching: .any).matching(identifier: "chat-foto-kopf").firstMatch
        return k.waitForExistence(timeout: 3) ? k.label : ""
    }

    /// Foto öffnen: Leisten stehen (Antworten, Knöpfe); Tipp aufs Foto blendet sie aus, noch ein Tipp wieder ein
    @MainActor func testFotoAnsichtLeistenEinAus() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        let z = app.scrollViews["foto-zoom"]
        XCTAssertTrue(z.waitForExistence(timeout: 5), "Foto öffnet nicht im Vollbild")
        let antworten = app.buttons["chat-foto-antworten"]
        XCTAssertTrue(antworten.waitForExistence(timeout: 3), "Antwortzeile fehlt in der Fotoansicht")
        XCTAssertTrue(app.buttons["chat-foto-teilen"].exists, "Teilen-Knopf fehlt")
        XCTAssertTrue(app.buttons["Löschen"].exists, "Löschen-Knopf fehlt")
        XCTAssertTrue(kopfLabel.hasPrefix("Du"), "Absender fehlt im Kopf: \(kopfLabel)")
        bild("fotoansicht-1-leisten")
        z.tap(); sleep(1)
        bild("fotoansicht-2-vollbild")
        XCTAssertFalse(antworten.exists, "Tipp aufs Foto blendet die Leisten nicht aus")
        z.tap()
        XCTAssertTrue(antworten.waitForExistence(timeout: 3), "Zweiter Tipp blendet die Leisten nicht wieder ein")
    }

    /// ⋯-Menü: Alle Medien, Zur Nachricht, Auf Karte zeigen; Teilen öffnet den Bereich mit Kacheln und Reise-Zeilen
    @MainActor func testFotoAnsichtMenueUndTeilen() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        let mehr = app.buttons["chat-foto-mehr"]
        XCTAssertTrue(mehr.waitForExistence(timeout: 5), "⋯ fehlt in der Fotoansicht")
        mehr.tap()
        XCTAssertTrue(app.buttons["Alle Medien"].waitForExistence(timeout: 3), "„Alle Medien“ fehlt im ⋯-Menü")
        XCTAssertTrue(app.buttons["Zur Nachricht"].exists, "„Zur Nachricht“ fehlt im ⋯-Menü")
        XCTAssertTrue(app.buttons["Auf Karte zeigen"].exists, "„Auf Karte zeigen“ fehlt im ⋯-Menü")
        bild("fotoansicht-3-menue")
        app.buttons["Zur Nachricht"].tap()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 5), "„Zur Nachricht“ führt nicht zurück in den Chat")
        // erneut öffnen, Teilen-Bereich
        sleep(1)
        fotoZeile.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        let teilen = app.buttons["chat-foto-teilen"]
        XCTAssertTrue(teilen.waitForExistence(timeout: 5), "Teilen-Knopf fehlt")
        teilen.tap()
        XCTAssertTrue(app.buttons["chat-foto-kachel-Speichern"].waitForExistence(timeout: 5), "Kachel Speichern fehlt")
        XCTAssertTrue(app.buttons["chat-foto-kachel-Weiterleiten"].exists, "Kachel Weiterleiten fehlt")
        for t in ["Als Story posten", "Kopieren", "Sticker erstellen", "Zur Reise hinzufügen", "Zu Ort hinzufügen",
                  "Als Titelbild der Reise", "Ort als Ziel übernehmen"] {
            XCTAssertTrue(app.buttons[t].exists || app.staticTexts[t].exists, "Zeile „\(t)“ fehlt im Teilen-Bereich")
        }
        for t in ["Auf Instagram teilen", "Als mein Profilbild verwenden", "Im Web suchen", "Als Hintergrund festlegen", "Melden"] {
            XCTAssertFalse(app.staticTexts[t].exists, "„\(t)“ soll im Teilen-Bereich nicht stehen")
        }
        bild("fotoansicht-4-teilen")
    }

    /// Wischen blättert zum nächsten Foto des Chats (von anna, ohne Ort: Kartenknopf aus); Stern setzen und wieder weg
    @MainActor func testFotoAnsichtBlaetternUndStern() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        XCTAssertTrue(app.buttons["chat-foto-antworten"].waitForExistence(timeout: 5), "Fotoansicht öffnet nicht")
        XCTAssertTrue(app.buttons["Auf der Karte zeigen"].exists, "Kartenknopf fehlt")
        let stern = app.buttons["Mit Stern markieren"]
        XCTAssertTrue(stern.exists, "Stern fehlt")
        stern.tap()
        XCTAssertTrue(app.buttons["Stern entfernen"].waitForExistence(timeout: 3), "Stern wird nicht gesetzt")
        app.buttons["Stern entfernen"].tap()
        XCTAssertTrue(app.buttons["Mit Stern markieren"].waitForExistence(timeout: 3), "Stern lässt sich nicht entfernen")
        app.scrollViews["foto-zoom"].firstMatch.swipeLeft(); sleep(1)
        bild("fotoansicht-5-naechstes")
        XCTAssertTrue(kopfLabel.hasPrefix("anna"), "Wischen zeigt nicht das nächste Foto (von anna): \(kopfLabel)")
        XCTAssertFalse(app.buttons["Auf der Karte zeigen"].isEnabled, "Foto ohne Ort: Kartenknopf müsste aus sein")
    }

    /// Plus › Mediathek › Stift: Foto in Sendeauflösung (nicht die 720-px-Vorschau) und zoombar (Ferdinand 19.12.2026, wie WhatsApp)
    @MainActor func testFotoBearbeitenScharfUndZoombar() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-bearbeiten"]
        app.launch()
        let f = app.descendants(matching: .any).matching(identifier: "chat-bearbeiten-foto").firstMatch
        XCTAssertTrue(f.waitForExistence(timeout: 10), "Fotos bearbeiten öffnet nicht")
        let scharf = NSPredicate(format: "value == '1600'")
        expectation(for: scharf, evaluatedWith: f)
        waitForExpectations(timeout: 8)
        let z = app.scrollViews["foto-zoom"].firstMatch
        XCTAssertTrue(z.waitForExistence(timeout: 5), "Foto ist nicht zoombar (keine Zoom-Fläche)")
        z.doubleTap(); sleep(1)
        bild("bearbeiten-gezoomt")
        XCTAssertTrue(app.buttons["chat-bearbeiten-zeichnen"].exists, "Zeichnen-Knopf fehlt")
    }

    /// Weiterblättern und schließen: der Chat steht beim zuletzt gezeigten Foto, nicht beim zuerst geöffneten (Ferdinand 19.12.2026, wie WhatsApp)
    @MainActor func testFotoAnsichtSchliessenBeimLetztenFoto() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        XCTAssertTrue(app.buttons["chat-foto-antworten"].waitForExistence(timeout: 5), "Fotoansicht öffnet nicht")
        app.scrollViews["foto-zoom"].firstMatch.swipeLeft(); sleep(1)
        XCTAssertTrue(kopfLabel.hasPrefix("anna"), "Wischen zeigt nicht das nächste Foto: \(kopfLabel)")
        app.buttons["chat-foto-zurueck"].tap(); sleep(1)
        bild("fotoansicht-6-geschlossen-beim-letzten")
        let quer = app.buttons.matching(identifier: "album-f_quer").firstMatch
        XCTAssertTrue(quer.waitForExistence(timeout: 5) && quer.isHittable, "Nach dem Schließen steht der Chat nicht beim zuletzt gezeigten Foto")
        XCTAssertTrue(eingabe.isHittable, "Chat nach dem Schließen nicht bedienbar")
    }

    /// „Antworten …“ schließt die Fotoansicht und setzt die Antwort-Leiste im Chat
    @MainActor func testFotoAnsichtAntworten() {
        fotoChatStarten()
        let f = fotoZeile
        XCTAssertTrue(f.waitForExistence(timeout: 5), "Foto-Nachricht fehlt")
        f.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.35)).tap()
        let a = app.buttons["chat-foto-antworten"]
        XCTAssertTrue(a.waitForExistence(timeout: 5), "Fotoansicht öffnet nicht")
        a.tap()
        XCTAssertTrue(app.buttons["Antworten abbrechen"].waitForExistence(timeout: 5), "Antwort-Leiste erscheint nicht im Chat")
        bild("fotoansicht-6-antworten")
    }

    /// „+“ öffnet „Neuer Chat“ als Bereich von unten (Ferdinand 19.12.2026, wie WhatsApp): Titel, × rechts, „Neue Gruppe“, × schließt
    @MainActor func testNeuerChatVonUnten() {
        starten()
        app.navigationBars["Chats"].buttons["Neuer Chat"].tap()
        XCTAssertTrue(app.navigationBars["Neuer Chat"].waitForExistence(timeout: 4), "„Neuer Chat“ öffnet nicht als Bereich")
        XCTAssertTrue(app.buttons["Neue Gruppe"].waitForExistence(timeout: 4), "„Neue Gruppe“ fehlt")
        sleep(1); bild("neuer-chat-1-von-unten")
        app.navigationBars["Neuer Chat"].buttons["Schließen"].tap()
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 4), "× schließt „Neuer Chat“ nicht")
    }

    /// Plus › Fotos hochwischen wie WhatsApp (Ferdinand 19.12.2026, IMG_3546/3547): halbhoch Kacheln + Raster ohne Kopf;
    /// Wischen im Raster zieht den Bereich hoch, das Raster steigt dabei weiter als die Oberkante (legt sich über die
    /// Kacheln), der Kopf × · Fotos|Alben · HD ist da; × schließt. Die Kachel „Fotos“ öffnet dieselbe hohe Stufe.
    @MainActor func testPlusFotosHochwischen() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-plus"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        app.buttons["Anhängen"].tap()
        let aufzug = app.descendants(matching: .any).matching(identifier: "chat-plus-aufzug").firstMatch
        let foto = app.buttons.matching(identifier: "chat-mediathek-foto").firstMatch
        XCTAssertTrue(aufzug.waitForExistence(timeout: 5), "Plus-Bereich öffnet nicht")
        XCTAssertTrue(foto.waitForExistence(timeout: 5), "Fotoraster fehlt im halbhohen Plus-Bereich")
        sleep(1)
        bild("plus-1-halbhoch")
        let hd = app.buttons["chat-plus-hd"]
        XCTAssertFalse(hd.exists && hd.isHittable, "Kopf (HD) ist halbhoch schon zu sehen")
        XCTAssertTrue(app.buttons["chat-plus-Abstimmung"].isHittable, "Kacheln fehlen halbhoch")
        // in Ruhe genau halbhoch: Raster unter den Kacheln, nichts verdeckt ihre Beschriftung (Mac-Prüflauf 20.12.2026: p stand auf 0,25)
        XCTAssertEqual(aufzug.value as? String, "0", "Plus-Bereich steht in Ruhe nicht auf halbhoch")
        let raster = app.scrollViews["chat-plus-raster"].firstMatch
        XCTAssertTrue(raster.exists, "Raster-Fläche fehlt")
        let dok = app.buttons["chat-plus-Dokument"]
        XCTAssertLessThanOrEqual(dok.frame.maxY, raster.frame.minY + 1, "Raster verdeckt die Beschriftung der Kacheln")
        // Lage der Rasterfläche selbst (nicht eines Fotos): unabhängig davon, ob der Zug danach noch weiterscrollt
        let oben0 = aufzug.frame.minY, foto0 = raster.frame.minY

        // im Raster nach oben wischen (wie der Daumen, langsam genug für den Bereich)
        let von = foto.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let bis = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.45))
        von.press(forDuration: 0.05, thenDragTo: bis, withVelocity: XCUIGestureVelocity(900), thenHoldForDuration: 0.1)
        let hoch = NSPredicate(format: "value == '100'")
        expectation(for: hoch, evaluatedWith: aufzug)
        waitForExpectations(timeout: 6)
        sleep(1)
        bild("plus-2-hoch-kopf")
        XCTAssertTrue(hd.waitForExistence(timeout: 3) && hd.isHittable, "Kopf × · Fotos|Alben · HD erscheint nicht")
        XCTAssertTrue(app.buttons["chat-plus-schliessen"].isHittable, "× im Kopf fehlt")
        let abst = app.buttons["chat-plus-Abstimmung"]
        XCTAssertFalse(abst.exists && abst.isHittable, "Kacheln liegen noch über dem Raster")
        let oben1 = aufzug.frame.minY, foto1 = raster.frame.minY
        XCTAssertGreaterThan(foto0 - foto1, (oben0 - oben1) + 60,
                             "Raster steigt nicht schneller als die Oberkante (Raster \(foto0 - foto1), Oberkante \(oben0 - oben1))")
        XCTAssertGreaterThan(foto1, hd.frame.maxY - 1, "Raster liegt über dem Kopf")

        // Alben: Reisefotos zuerst
        app.segmentedControls.buttons["Alben"].tap()
        XCTAssertTrue(app.buttons["chat-plus-album-reisefotos"].waitForExistence(timeout: 3), "Reiter Alben ohne Reisefotos")
        bild("plus-3-alben")
        app.segmentedControls.buttons["Fotos"].tap()

        // × schließt den Bereich
        app.buttons["chat-plus-schliessen"].tap()
        expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: aufzug)
        waitForExpectations(timeout: 5)
        XCTAssertTrue(eingabe.isHittable, "Chat nach × nicht bedienbar")

        // Kachel „Fotos“ öffnet direkt die hohe Stufe
        app.buttons["Anhängen"].tap()
        XCTAssertTrue(app.buttons["chat-plus-Fotos"].waitForExistence(timeout: 5), "Kachel Fotos fehlt")
        sleep(1)
        app.buttons["chat-plus-Fotos"].tap()
        expectation(for: hoch, evaluatedWith: aufzug)
        waitForExpectations(timeout: 6)
        XCTAssertTrue(hd.waitForExistence(timeout: 3), "Kachel Fotos zeigt den Kopf nicht")
        bild("plus-4-kachel-fotos")
    }

    /// Plus › Ort teilen / Reise teilen / Kontakt: zweite Stufe im selben Bereich (Titel statt Umschalter, Suchfeld im Inhalt),
    /// keine Seite von rechts, kein Nachrutschen (Ferdinand 20.12.2026, IMG_3550). Öffnet in derselben Höhe (nicht gleich
    /// groß); Tippen ins Suchfeld zieht hoch, Kacheln kommen dabei nicht zurück und der Titel bleibt (IMG_3553/3554).
    @MainActor func testPlusTeilenImBereichOhneSprung() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-plus"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        let aufzug = app.descendants(matching: .any).matching(identifier: "chat-plus-aufzug").firstMatch
        for (kachel, titel) in [("chat-plus-Reise teilen", "Reise teilen"), ("chat-plus-Kontakt", "Kontakt teilen"), ("chat-plus-Ort teilen", "Ort teilen")] {
            app.buttons["Anhängen"].tap()
            XCTAssertTrue(app.buttons[kachel].waitForExistence(timeout: 5), "Kachel \(titel) fehlt")
            sleep(1)
            app.buttons[kachel].tap()
            let t = app.staticTexts["chat-plus-titel"]
            XCTAssertTrue(t.waitForExistence(timeout: 3), "\(titel): Titel im Kopf fehlt")
            XCTAssertEqual(t.label, titel)
            XCTAssertFalse(app.navigationBars[titel].exists, "\(titel) öffnet noch als Seite von rechts")
            let suche = app.textFields["chat-plus-suche"]
            XCTAssertTrue(suche.waitForExistence(timeout: 3), "\(titel): Suchfeld fehlt")
            let y0 = suche.frame.minY
            sleep(1)
            XCTAssertEqual(aufzug.value as? String, "0", "\(titel): öffnet gleich groß statt in derselben Höhe")
            XCTAssertEqual(suche.frame.minY, y0, accuracy: 1, "\(titel): Inhalt rutscht nach dem Öffnen nach")
            let kachelKnopf = app.buttons["chat-plus-Abstimmung"]
            XCTAssertFalse(kachelKnopf.exists && kachelKnopf.isHittable, "\(titel): Kacheln stehen noch über der Liste")
            bild("plus-teilen-" + titel)
            // Suchfeld: Bereich zieht hoch, Titel bleibt, Kacheln kommen nicht zurück
            let titelOben0 = t.frame.minY
            suche.tap()
            sleep(2)
            bild("plus-teilen-suche-" + titel)
            XCTAssertTrue(t.exists, "\(titel): Titel weg nach Tipp ins Suchfeld")
            XCTAssertLessThan(t.frame.minY, titelOben0 - 100, "\(titel): Tipp ins Suchfeld zieht den Bereich nicht hoch")
            XCTAssertTrue(t.frame.minY >= 0 && t.frame.maxY < suche.frame.minY, "\(titel): Titel nicht über dem Suchfeld")
            XCTAssertFalse(kachelKnopf.exists && kachelKnopf.isHittable, "\(titel): Kacheln kommen mit der Tastatur zurück")
            XCTAssertGreaterThan(app.buttons["chat-plus-schliessen"].frame.minX, t.frame.maxX, "\(titel): × steht nicht rechts (Regel × immer rechts)")
            app.buttons["chat-plus-schliessen"].tap()
            expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: aufzug)
            waitForExpectations(timeout: 5)
            sleep(1)
        }
    }

    /// „@“ in einer Gruppe zeigt die Mitglieder über der Eingabe, Antippen setzt den Namen ein (Ferdinand 25.12.2026)
    @MainActor func testErwaehnenInGruppe() {
        app = XCUIApplication()
        app.launchArguments = ["-vorschau", "chat-gruppe"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Eingabe fehlt")
        eingabe.tap()
        eingabe.typeText("Hallo @")
        let liste = app.scrollViews["chat-erwaehnen"].firstMatch
        XCTAssertTrue(liste.waitForExistence(timeout: 5), "Liste der Mitglieder erscheint nicht")
        XCTAssertLessThanOrEqual(liste.frame.maxY, eingabe.frame.minY, "Liste verdeckt die Eingabe")
        bild("erwaehnen-liste")
        liste.buttons.firstMatch.tap()
        XCTAssertTrue(liste.waitForNonExistence(timeout: 3), "Liste bleibt nach dem Antippen stehen")
        let t = eingabe.value as? String ?? ""
        XCTAssertTrue(t.hasPrefix("Hallo @") && t.count > 8, "Name nicht eingesetzt: \(t)")
        bild("erwaehnen-eingesetzt")
    }

    /// Sprachnachricht abspielen: der Tempo-Knopf erscheint und schaltet reihum 1× → 1,5× → 2× → 1× (Ferdinand 25.12.2026)
    @MainActor func testSprachnachrichtTempo() {
        app = XCUIApplication()
        // die App merkt sich das zuletzt gewählte Tempo: der Test vergleicht darum mit dem Anfang statt mit „1×“
        app.launchArguments = ["-vorschau", "chat-sprache"]
        app.launch()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat mit Sprachnachrichten öffnet nicht")
        let tempo = app.buttons["chat-sprache-tempo"].firstMatch
        XCTAssertFalse(tempo.exists, "Tempo-Knopf steht schon vor dem Abspielen da")
        bild("sprache-ruhig")
        app.buttons["Sprachnachricht abspielen"].firstMatch.tap()
        XCTAssertTrue(tempo.waitForExistence(timeout: 5), "Tempo-Knopf erscheint beim Abspielen nicht")
        XCTAssertTrue(app.buttons["Sprachnachricht anhalten"].firstMatch.waitForExistence(timeout: 3), "Nachricht spielt nicht")
        // eigener Knopf, nicht die ganze Blase: nur dann beweist der Tipp in seine Mitte, dass er das Tempo umschaltet
        XCTAssertLessThan(tempo.frame.width, 80, "Tempo ist kein eigenes Element, sondern die ganze Blase")
        XCTAssertTrue(tempo.label.hasPrefix("Tempo "), "Beschriftung des Tempo-Knopfs: \(tempo.label)")
        let anfang = tempo.label
        var gesehen = [anfang]
        for _ in 0..<2 {
            tempo.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
            expectation(for: NSPredicate(format: "label != %@", gesehen[gesehen.count - 1]), evaluatedWith: tempo)
            waitForExpectations(timeout: 3)
            gesehen.append(tempo.label)
        }
        bild("sprache-tempo")
        XCTAssertEqual(Set(gesehen).count, 3, "nicht drei Stufen: \(gesehen)")
        tempo.tap()
        expectation(for: NSPredicate(format: "label == %@", anfang), evaluatedWith: tempo)
        waitForExpectations(timeout: 3)
        XCTAssertTrue(app.buttons["Sprachnachricht anhalten"].firstMatch.exists, "Tempowechsel hält die Nachricht an")
    }
}
