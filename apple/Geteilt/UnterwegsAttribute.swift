import ActivityKit
import Foundation
import YovamoKern

// Von App UND Widget-Erweiterung übersetzt (project.yml): beide müssen dieselben Typen kennen.

/// Live-Anzeige „Nächster Stopp“: fest je Reise und Tag, der Rest (`UnterwegsAnzeige`) ändert sich beim Abhaken
nonisolated struct UnterwegsAttribute: ActivityAttributes {
    typealias ContentState = UnterwegsAnzeige
    var reise: String
    var name: String
    /// `JJJJ-MM-TT`
    var tag: String
    /// Nummer des Reisetags (Tagesfarbe)
    var nummer: Int
}

/// Ablage im gemeinsamen Ordner von App und Widget (App Group). Ohne Berechtigung (unsignierter Bau) ist `ordner` nil: dann passiert nichts.
nonisolated enum WidgetAblage {
    static let gruppe = "group.com.yovamo.app"
    static let art = "yovamo.countdown"

    static var ordner: URL? { FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: gruppe) }
    private static var liste: URL? { ordner?.appending(path: "reisen.json") }
    static func bild(_ id: String) -> URL? { ordner?.appending(path: "titel-\(id.filter { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" }).jpg") }

    static func lesen() -> [WidgetReise] {
        guard let u = liste, let d = try? Data(contentsOf: u) else { return [] }
        return (try? JSONDecoder().decode([WidgetReise].self, from: d)) ?? []
    }

    static func schreiben(_ l: [WidgetReise]) {
        guard let u = liste, let d = try? JSONEncoder().encode(l) else { return }
        try? d.write(to: u, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
    }

    /// Bilder von Reisen löschen, die nicht mehr gezeigt werden
    static func aufraeumen(behalten: [String]) {
        guard let o = ordner, let alle = try? FileManager.default.contentsOfDirectory(at: o, includingPropertiesForKeys: nil) else { return }
        let gut = Set(behalten.compactMap { bild($0)?.lastPathComponent })
        for u in alle where u.lastPathComponent.hasPrefix("titel-") && !gut.contains(u.lastPathComponent) { try? FileManager.default.removeItem(at: u) }
    }

    /// Tipp auf Widget oder Live-Anzeige: öffnet die Karte an der Reise
    static func adresse(_ reise: String) -> URL? {
        var c = URLComponents()
        c.scheme = "yovamo"; c.host = "reise"; c.queryItems = [URLQueryItem(name: "id", value: reise)]
        return c.url
    }
    static func reise(aus u: URL) -> String? {
        guard u.scheme == "yovamo", u.host() == "reise" else { return nil }
        return URLComponents(url: u, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "id" }?.value
    }
}
