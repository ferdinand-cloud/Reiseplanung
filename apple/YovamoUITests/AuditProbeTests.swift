import XCTest

/// NUR Prüfzweig (Gesamtanalyse 31.12.2026), nie nach main: jede Vorschau-Seite auf dem kleinsten iPhone,
/// normal, dunkel und mit sehr großer Schrift aufnehmen; dazu Apples Prüfung der Bedienungshilfen, nur protokolliert.
final class AuditProbeTests: XCTestCase {
    static let seiten = ["anmelden", "konto-erstellen", "karte", "planer", "planer-reise", "tag", "platzhalter-neu", "einplanen", "unterkuenfte", "alletage",
                         "gemerkt-liste", "ziele-seite", "ziel-seite", "suche", "entdecken", "profil", "profil-fremd", "profil-freunde", "profil-mitteilungen",
                         "profil-einstellungen", "einst-priv", "einst-mitt", "chat-liste", "chat-verlauf", "chat-info-gruppe", "chat-neu", "chat-plus",
                         "teilen-story-neu", "teilen-ankuendigen", "teilen-tipps", "rueckblick-reise", "rueckblick-tag", "nachgetragen-seite", "besucht"]

    override func setUpWithError() throws { continueAfterFailure = true }

    @MainActor private func durchgang(_ kuerzel: String, extra: [String], pruefen: Bool) {
        var zeilen: [String] = []
        for s in Self.seiten {
            let app = XCUIApplication()
            app.launchArguments = ["-vorschau", s] + extra
            app.launch()
            _ = app.staticTexts.firstMatch.waitForExistence(timeout: 10)
            sleep(3)
            let a = XCTAttachment(screenshot: app.screenshot())
            a.name = "\(kuerzel)-\(s)"; a.lifetime = .keepAlways; add(a)
            zeilen.append("## \(s) \(app.state == .runningForeground ? "" : "NICHT IM VORDERGRUND")")
            if pruefen {
                do {
                    try app.performAccessibilityAudit(for: [.elementDetection, .hitRegion, .sufficientElementDescription, .textClipped, .trait, .contrast]) { i in
                        let e = i.element
                        zeilen.append("- \(i.compactDescription) | \(e.map { "„\($0.label.prefix(60))“ \(Int($0.frame.width))x\(Int($0.frame.height)) @\(Int($0.frame.minX)),\(Int($0.frame.minY))" } ?? "ohne Element")")
                        return true
                    }
                } catch { zeilen.append("- Prüfung abgebrochen: \(error.localizedDescription)") }
            }
            app.terminate()
        }
        let t = XCTAttachment(string: zeilen.joined(separator: "\n"))
        t.name = "audit-\(kuerzel)"; t.lifetime = .keepAlways; add(t)
    }

    @MainActor func test1Normal() { XCUIDevice.shared.appearance = .light; durchgang("hell", extra: [], pruefen: true) }
    @MainActor func test2GrosseSchrift() {
        XCUIDevice.shared.appearance = .light
        durchgang("gross", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"], pruefen: false)
    }
    @MainActor func test3Dunkel() {
        XCUIDevice.shared.appearance = .dark
        durchgang("dunkel", extra: [], pruefen: true)
        XCUIDevice.shared.appearance = .light
    }
}
// Stand 18:07
// Lauf 2
