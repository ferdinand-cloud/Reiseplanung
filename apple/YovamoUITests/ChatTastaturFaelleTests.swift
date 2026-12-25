import XCTest

/// Tastatur auf im Chat: Wann liegt die neueste Nachricht hinter Feld/Tastatur? (Ferdinand 25.12.2026: „teilweise, wenn man
/// auf die Tastatur geht, sieht man nicht die neusten Nachrichten, sondern ist etwas weiter oben“.) Ein Test je Verdachtsfall,
/// damit der Mac alle in einem Lauf vor und nach der Lösung prüfen kann. Gemeinsame Prüfung: Was vor dem Tipp direkt über
/// der Eingabe stand (bzw. die neueste Nachricht), steht danach sichtbar über dem Feld. Start ohne Firebase (`-vorschau …`).
final class ChatTastaturFaelleTests: XCTestCase {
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

    @MainActor private func oeffne(_ name: String) {
        XCTAssertTrue(app.navigationBars["Chats"].waitForExistence(timeout: 10), "Chat-Übersicht erscheint nicht")
        var z = app.staticTexts[name].firstMatch
        if !z.waitForExistence(timeout: 3) { z = app.buttons[name].firstMatch }
        XCTAssertTrue(z.waitForExistence(timeout: 5), "Zeile „\(name)“ fehlt")
        z.tap()
        if !eingabe.waitForExistence(timeout: 6), z.exists, z.isHittable { z.tap() }
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat „\(name)“ öffnet nicht")
        sleep(1)
    }

    /// Unterste sichtbare dieser Nachrichten über der Eingabe (vor dem Tipp gemerkt)
    @MainActor private func untersteSichtbare(_ texte: [String]) -> XCUIElement? {
        let feld = eingabe.frame.minY
        return texte.map { app.staticTexts[$0].firstMatch }
            .filter { $0.exists && $0.isHittable && $0.frame.maxY <= feld + 1 }
            .max { $0.frame.maxY < $1.frame.maxY }
    }

    /// Tastatur ist offen: `ziel` steht sichtbar über dem Feld
    @MainActor private func pruefe(_ ziel: XCUIElement, _ fall: String) {
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4), "\(fall): Tastatur erscheint nicht")
        sleep(1)
        bild("tastatur-\(fall)")
        let ablauf = app.descendants(matching: .any)["tastatur-protokoll"].firstMatch
        let prot = ablauf.exists ? ablauf.label : "kein Protokoll"
        XCTAssertTrue(ziel.exists && ziel.isHittable, "\(fall): Nachricht nach dem Öffnen der Tastatur nicht sichtbar – \(prot)")
        XCTAssertLessThanOrEqual(ziel.frame.maxY, eingabe.frame.minY + 1, "\(fall): Nachricht liegt hinter dem Feld")
        XCTAssertLessThanOrEqual(eingabe.frame.maxY, app.keyboards.firstMatch.frame.minY + 1, "\(fall): Tastatur verdeckt das Feld")
    }

    private static let anna = ["Hey, wie war New York?", "Großartig! Die High Line war das Beste.", "Da muss ich auch hin 😍",
                               "Samstag passt perfekt", "Mein Lieblingsfoto", "Wie schön!", "Bis morgen am Bahnhof!"]

    /// Fall 1: ungelesener Chat öffnet an „Neue Nachrichten“ (nicht am Ende)
    @MainActor func testFallNeueNachrichten() throws {
        starten("chat-ablauf")
        oeffne("anna")
        sleep(1)
        let ziel = try XCTUnwrap(untersteSichtbare(Self.anna), "keine Nachricht über der Eingabe sichtbar")
        bild("tastatur-neu-vorher")
        eingabe.tap()
        pruefe(ziel, "neue-nachrichten")
    }

    /// Fall 2: Tipp ins Feld, während der lange Verlauf nach einem Schwung noch ans Ende rollt
    @MainActor func testFallTippBeimAusrollen() {
        starten("chat-lang")
        oeffne("Ludwig")
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 5), "letzte Nachricht fehlt")
        app.swipeDown(velocity: .slow)
        sleep(1)
        app.swipeUp(velocity: .fast)
        eingabe.tap()
        pruefe(letzte, "ausrollen")
    }

    /// Fall 3: Antworten (Halten › Antworten) auf die letzte Nachricht: Zitat-Leiste kommt mit der Tastatur
    @MainActor func testFallAntwortLeiste() {
        starten("chat-ablauf")
        oeffne("Lissabon 2027")
        let blase = app.staticTexts["Ich bin dabei!"].firstMatch
        XCTAssertTrue(blase.waitForExistence(timeout: 3))
        let letzte = app.staticTexts["Wohin am Samstag?"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 3))
        blase.press(forDuration: 1.0)
        let a = app.buttons["Antworten"].firstMatch
        XCTAssertTrue(a.waitForExistence(timeout: 4), "Menü „Antworten“ fehlt")
        a.tap()
        XCTAssertTrue(app.buttons["Antworten abbrechen"].waitForExistence(timeout: 5), "Antwort-Leiste erscheint nicht")
        if !app.keyboards.firstMatch.exists { eingabe.tap() }
        pruefe(letzte, "antwort")
    }

    /// Fall 4: mehrzeilige Eingabe (Feld wächst bis 6 Zeilen)
    @MainActor func testFallMehrzeilig() {
        starten("chat-ablauf")
        oeffne("Lissabon 2027")
        let letzte = app.staticTexts["Wohin am Samstag?"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 3))
        eingabe.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        eingabe.typeText("Zeile 1\nZeile 2\nZeile 3\nZeile 4")
        pruefe(letzte, "mehrzeilig")
    }

    /// Fall 5: Foto als letzte Nachricht (Höhe steht erst nach dem Laden fest)
    @MainActor func testFallFotoAmEnde() {
        starten("chat-foto")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Foto-Chat öffnet nicht")
        sleep(1)
        let foto = app.buttons.matching(NSPredicate(format: "identifier == 'album-f_quer'")).firstMatch
        XCTAssertTrue(foto.waitForExistence(timeout: 5), "letztes Foto fehlt")
        eingabe.tap()
        pruefe(foto, "foto")
    }

    /// Fall 6: App kurz im Hintergrund, zurück in den offenen Chat, dann Tipp ins Feld
    @MainActor func testFallNachHintergrund() {
        starten("chat-ablauf")
        oeffne("Lissabon 2027")
        let letzte = app.staticTexts["Wohin am Samstag?"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 3))
        XCUIDevice.shared.press(.home)
        sleep(2)
        app.activate()
        XCTAssertTrue(eingabe.waitForExistence(timeout: 6), "Chat nach der Rückkehr nicht mehr offen")
        sleep(1)
        eingabe.tap()
        pruefe(letzte, "hintergrund")
    }

    /// Fall 7: Wechsel auf die Emoji-Tastatur (höher) bei offenem Feld
    @MainActor func testFallEmojiWechsel() throws {
        starten("chat-lang")
        oeffne("Ludwig")
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 5), "letzte Nachricht fehlt")
        eingabe.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        sleep(1)
        let tasten = app.keyboards.firstMatch.buttons
        let emoji = [tasten["Emoji"], tasten["Next keyboard"], tasten["Nächste Tastatur"]].first { $0.exists }
        guard let emoji else { throw XCTSkip("Keine Emoji-Taste im Simulator gefunden") }
        emoji.tap()
        pruefe(letzte, "emoji")
    }

    /// Fall 8: Tastatur dreimal auf und zu im langen Verlauf (Tipp in den Verlauf schließt sie)
    @MainActor func testFallZweimalAufZu() {
        starten("chat-lang")
        oeffne("Ludwig")
        let letzte = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Lang 549:'")).firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 5), "letzte Nachricht fehlt")
        for runde in 1...3 {
            eingabe.tap()
            pruefe(letzte, "auf-zu-\(runde)")
            letzte.tap()
            let weg = expectation(for: NSPredicate(format: "exists == false"), evaluatedWith: app.keyboards.firstMatch)
            wait(for: [weg], timeout: 4)
            sleep(1)
        }
    }

    /// Fall 9: neue Nachricht trifft ein, während die Tastatur aufgeht (Vorschau „chat-neu-kommt“: 0,15 s nach dem Antippen)
    @MainActor func testFallNeueNachrichtBeimOeffnen() {
        starten("chat-neu-kommt")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        let neu = app.staticTexts["Gerade angekommen, bis gleich!"].firstMatch
        sleep(1)
        XCTAssertFalse(neu.exists, "Nachricht kam vor dem Antippen")
        eingabe.tap()
        XCTAssertTrue(neu.waitForExistence(timeout: 5), "neue Nachricht trifft nicht ein")
        pruefe(neu, "neu-beim-oeffnen")
    }

    /// Fall 10: Start direkt im Chat wie aus einer Mitteilung (springt zur neuesten Nachricht), dann Tipp ins Feld
    @MainActor func testFallAusMitteilung() {
        starten("chat-mitteilung")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        let letzte = app.staticTexts["Bis morgen am Bahnhof!"].firstMatch
        XCTAssertTrue(letzte.waitForExistence(timeout: 5), "neueste Nachricht fehlt")
        sleep(2)
        bild("tastatur-mitteilung-vorher")
        eingabe.tap()
        pruefe(letzte, "mitteilung")
    }

    /// Fall 11: neue Nachricht trifft ein, während die Tastatur schon offen ist
    @MainActor func testFallNeueNachrichtTastaturOffen() {
        starten("chat-neu-kommt")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        eingabe.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        let neu = app.staticTexts["Gerade angekommen, bis gleich!"].firstMatch
        XCTAssertTrue(neu.waitForExistence(timeout: 5), "neue Nachricht trifft nicht ein")
        sleep(1)
        pruefe(neu, "neu-tastatur-offen")
    }

    /// Fall 13: Inhalt wächst erst nach dem Ende der Tastaturbewegung (lange Nachricht 1,5 s nach dem Antippen, wie ein
    /// nachladendes Bild): stand der Verlauf unten, bleibt das Ende über dem Feld
    @MainActor func testFallSpaeterHoeher() {
        starten("chat-spaet-kommt")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        sleep(1)
        eingabe.tap()
        XCTAssertTrue(app.keyboards.firstMatch.waitForExistence(timeout: 4))
        let neu = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Später Nachzügler'")).firstMatch
        XCTAssertTrue(neu.waitForExistence(timeout: 6), "späte Nachricht trifft nicht ein")
        sleep(1)
        pruefe(neu, "spaet-hoeher")
    }

    /// Fall 12: ungelesener Chat, Verlauf kommt wie vom Server → springt an „Neue Nachrichten“; dann Tipp ins Feld.
    /// Prüft: was vorher direkt über der Eingabe stand, bleibt über ihr (Fall 1 öffnete in der Vorschau unten, ohne Sprung)
    @MainActor func testFallNeueNachrichtenGeladen() throws {
        starten("chat-neu-ungelesen")
        XCTAssertTrue(eingabe.waitForExistence(timeout: 10), "Chat öffnet nicht")
        XCTAssertTrue(app.staticTexts["Bis morgen am Bahnhof!"].firstMatch.waitForExistence(timeout: 6), "Verlauf lädt nicht")
        let trenn = app.staticTexts.matching(NSPredicate(format: "label CONTAINS[c] 'neue nachricht' OR label CONTAINS[c] 'ungelesen'")).firstMatch
        XCTAssertTrue(trenn.waitForExistence(timeout: 3), "Trennlinie „Neue Nachrichten“ fehlt")
        sleep(2)
        bild("tastatur-ungelesen-vorher")
        let ziel = try XCTUnwrap(untersteSichtbare(Self.anna), "keine Nachricht über der Eingabe sichtbar")
        eingabe.tap()
        pruefe(ziel, "ungelesen")
    }
}
