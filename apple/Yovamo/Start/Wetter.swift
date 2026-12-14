import Foundation
import MapKit
import YovamoKern

/// Wetter und Ortszeit an einem Ziel.
/// Wetter: MET Norway Locationforecast 2.0 (CC BY 4.0, kommerziell frei; Hinweis „Wetter: MET Norway“ sichtbar; nie Open-Meteo,
/// Entscheidung Ferdinand 13.12.2026). Bedingungen laut api.met.no/doc/TermsOfService: eigener User-Agent mit App und Webseite,
/// höchstens 4 Nachkommastellen, Antworten zwischenspeichern und vor `Expires` nicht erneut fragen, danach mit `If-Modified-Since`.
/// Nur bei offener App und nur für ein Ziel (keine Abfragen im Hintergrund). Ortszeit: Zeitzone aus Apples Ortsangabe des Ziels.
@MainActor
final class Wetter {
    static let shared = Wetter()
    static let quelleLink = URL(string: "https://www.met.no/en/free-meteorological-data/Licensing-and-crediting")!

    struct Stand: Sendable, Equatable {
        var jetzt: MetWetter.Jetzt?
        var zeitzone: TimeZone?
    }

    private struct Eintrag {
        var daten: Data
        var ablauf: Date
        var geaendert: String?
    }

    private var cache: [String: Eintrag] = [:]
    private var zonen: [String: TimeZone] = [:]
    private let sitzung: URLSession = {
        let k = URLSessionConfiguration.default
        k.requestCachePolicy = .reloadIgnoringLocalCacheData
        k.timeoutIntervalForRequest = 15
        return URLSession(configuration: k)
    }()

    static var userAgent: String {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0"
        return "Yovamo/\(v) github.com/ferdinand-cloud/Reiseplanung"
    }

    private init() {}

    func stand(breite: Double, laenge: Double) async -> Stand {
        async let z = zeitzone(breite, laenge)
        async let w = wetter(breite, laenge)
        return await Stand(jetzt: w, zeitzone: z)
    }

    private func wetter(_ la: Double, _ lo: Double) async -> MetWetter.Jetzt? {
        let lat = MetWetter.vier(la), lon = MetWetter.vier(lo)
        let k = "\(lat),\(lon)"
        if let c = cache[k], c.ablauf > Date() { return MetWetter.lesen(c.daten) }
        guard let url = URL(string: "https://api.met.no/weatherapi/locationforecast/2.0/compact?lat=\(lat)&lon=\(lon)") else { return nil }
        var r = URLRequest(url: url)
        r.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        if let g = cache[k]?.geaendert { r.setValue(g, forHTTPHeaderField: "If-Modified-Since") }
        guard let (daten, antwort) = try? await sitzung.data(for: r), let h = antwort as? HTTPURLResponse else {
            return cache[k].flatMap { MetWetter.lesen($0.daten) }
        }
        let ablauf = h.value(forHTTPHeaderField: "Expires").flatMap(Self.httpDatum) ?? Date().addingTimeInterval(30 * 60)
        if h.statusCode == 304, var c = cache[k] {
            c.ablauf = ablauf
            cache[k] = c
            return MetWetter.lesen(c.daten)
        }
        guard h.statusCode == 200 || h.statusCode == 203 else { return cache[k].flatMap { MetWetter.lesen($0.daten) } }
        cache[k] = Eintrag(daten: daten, ablauf: ablauf, geaendert: h.value(forHTTPHeaderField: "Last-Modified"))
        return MetWetter.lesen(daten)
    }

    private func zeitzone(_ la: Double, _ lo: Double) async -> TimeZone? {
        let k = String(format: "%.1f,%.1f", la, lo)
        if let z = zonen[k] { return z }
        guard let r = MKReverseGeocodingRequest(location: CLLocation(latitude: la, longitude: lo)),
              let z = try? await r.mapItems.first?.timeZone else { return nil }
        zonen[k] = z
        return z
    }

    nonisolated static func httpDatum(_ s: String) -> Date? {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "GMT")
        f.dateFormat = "EEE, dd MMM yyyy HH:mm:ss zzz"
        return f.date(from: s)
    }

    /// Uhrzeit in der Zeitzone des Ziels
    static func uhr(_ z: TimeZone) -> String {
        // Web: „dort 12:53“ – immer 24 Std.
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE")
        f.timeZone = z
        f.dateFormat = "HH:mm"
        return f.string(from: Date())
    }
}
