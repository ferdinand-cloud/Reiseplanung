import XCTest

/// Messung der Karte (Thread „iPhone-App und Karte schneller machen“, 16.12.2026) – Grundlage der Auswertung, kein
/// Bestehen nach Zeit. Startet die Beispielreise (`-vorschau karte`) mit Messmodus (`-messen`, Leistung/Messen.swift),
/// schwenkt/zoomt und lässt die Karte ruhen. Ergebnis als Text-Anhang „karte-messung.txt“ (Zweig ablauf-bilder-…).
/// A/B: Kartenstil aus dem Gerätespeicher (neu) gegen „jedes Mal aus dem Netz“ (`-kartenStilAus`, wie vorher).
final class KarteLeistungTests: XCTestCase {
    override func setUpWithError() throws { continueAfterFailure = true }

    @MainActor private func werte(_ app: XCUIApplication) -> [String: String] {
        let t = app.staticTexts["messwerte"].firstMatch
        guard t.waitForExistence(timeout: 5) else { return [:] }
        var d: [String: String] = [:]
        for teil in t.label.split(separator: ";") {
            let kv = teil.split(separator: "=", maxSplits: 1).map(String.init)
            if kv.count == 2 { d[kv[0]] = kv[1] }
        }
        return d
    }

    @MainActor private func zahl(_ d: [String: String], _ k: String) -> Double { Double(d[k] ?? "") ?? .nan }

    @MainActor private func lauf(_ name: String, extra: [String]) -> String {
        let app = XCUIApplication()
        app.launchArguments = ["-vorschau", "karte", "-messen"] + extra
        app.launch()
        _ = app.buttons["Kartenebenen"].waitForExistence(timeout: 20)
        // warten, bis der Stil geladen ist (Messpunkt „stil“)
        var d = werte(app)
        let bis = Date().addingTimeInterval(20)
        while !(d["punkte"] ?? "").contains("stil="), Date() < bis { sleep(1); d = werte(app) }
        let stil = (d["punkte"] ?? "").split(separator: ",").first { $0.hasPrefix("stil=") }.map { String($0.dropFirst(5)) } ?? "?"
        sleep(3)   // Kacheln laden
        let a = werte(app)
        // Schwenken und Zoomen auf der Kartenmitte (ca. 12 s)
        let fenster = app.windows.firstMatch
        let mitte = fenster.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.42))
        for (dx, dy) in [(-150.0, 0.0), (150.0, 0.0), (0.0, -150.0), (0.0, 150.0), (-120.0, -120.0), (120.0, 120.0)] {
            mitte.press(forDuration: 0.05, thenDragTo: mitte.withOffset(CGVector(dx: dx, dy: dy)), withVelocity: .fast, thenHoldForDuration: 0)
        }
        fenster.pinch(withScale: 2.5, velocity: 2)
        fenster.pinch(withScale: 0.4, velocity: -2)
        fenster.pinch(withScale: 2.0, velocity: 2)
        fenster.pinch(withScale: 0.5, velocity: -2)
        let b = werte(app)
        sleep(10)   // Ruhe
        let c = werte(app)
        app.terminate()
        func f(_ x: Double) -> String { String(format: "%.2f", x) }
        let gesten = (zahl(a, "zeit"), zahl(b, "zeit"))
        return """
        [\(name)] Stil geladen nach \(stil) ms · Speicher nach Laden \(a["speicherMB"] ?? "?") MB
          Schwenken/Zoomen \(f(gesten.1 - gesten.0)) s: CPU \(f(zahl(b, "cpu") - zahl(a, "cpu"))) s, Kartenbilder \(Int(zahl(b, "kartenBilder") - zahl(a, "kartenBilder"))), Speicher danach \(b["speicherMB"] ?? "?") MB
          Ruhe \(f(zahl(c, "zeit") - zahl(b, "zeit"))) s: CPU \(f(zahl(c, "cpu") - zahl(b, "cpu"))) s, Kartenbilder \(Int(zahl(c, "kartenBilder") - zahl(b, "kartenBilder"))), Speicher \(c["speicherMB"] ?? "?") MB
          Punkte/Wege berechnet (inhalt): \(c["inhalt"] ?? "?")
          roh: \(c)
        """
    }

    @MainActor func testKarteMessen() {
        _ = lauf("Aufwärmen (Stil kommt in den Gerätespeicher)", extra: [])
        let neu = lauf("NEU: Stil aus Gerätespeicher", extra: [])
        let alt = lauf("ALT: Stil jedes Mal aus dem Netz", extra: ["-kartenStilAus"])
        let text = "Messung Karte (Simulator, Mac von GitHub) \(Date())\n\n\(neu)\n\n\(alt)\n"
        let anhang = XCTAttachment(string: text)
        anhang.name = "karte-messung.txt"
        anhang.lifetime = .keepAlways
        add(anhang)
        print(text)
    }
}
