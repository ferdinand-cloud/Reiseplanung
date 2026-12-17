import Foundation
import MapLibre

// Zuständig: Thread „iPhone-App und Karte schneller machen“ (Ordner Leistung/).
// Wie der Service Worker der Web-App (sw.js: Stil „Zwischenspeicher zuerst, im Hintergrund aktualisieren“,
// Kacheln bis 3000 Stück auf dem Gerät): Die Karte wartet beim Öffnen nicht mehr auf das Netz, um ihren Stil zu holen.
// Vorher lud JEDE Karte (Hauptkarte, Profil-Weltkarte, Platzhalter, Standort setzen …) den Stil erst aus dem Netz.

/// Kartenstil (OpenFreeMap Positron mit Globus) aus dem Gerätespeicher, im Hintergrund aufgefrischt
@MainActor
enum KartenStil {
    /// fertig aufbereiteter Stil (Globus an, ohne Kamera-Werte), nil = noch nie geladen
    private static var imSpeicher: String?
    private static var aufgefrischt = false
    private static var laeuft: Task<String?, Never>?

    nonisolated static let datei: URL = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("karte-stil.json")

    /// Kacheln auf dem Gerät: 200 MB statt 50 MB (Web: bis 3000 Kacheln im Zwischenspeicher)
    static let kachelSpeicher = 200 * 1024 * 1024
    private static var eingerichtet = false

    /// Einmal je Start: Kachelspeicher vergrößern, Stil aus der Datei in den Speicher holen
    static func einrichten() {
        guard !eingerichtet else { return }
        eingerichtet = true
        // Rückmeldung kommt aus einem Hintergrund-Thread: ausdrücklich nicht am MainActor (Swift-6-Absturzfalle, README)
        MLNOfflineStorage.shared.setMaximumAmbientCacheSize(UInt(kachelSpeicher)) { @Sendable _ in }
        if imSpeicher == nil, let d = try? Data(contentsOf: datei), let s = String(data: d, encoding: .utf8), !s.isEmpty {
            imSpeicher = s
        }
    }

    /// Sofort verfügbarer Stil (ohne Netz) – nil, wenn er noch nie geladen wurde
    static func sofort() -> String? {
        einrichten()
        return Messen.kartenStilAus ? nil : imSpeicher   // A/B-Messung: wie früher jedes Mal aus dem Netz
    }

    /// Stil für eine neue Karte: aus dem Speicher (und einmal je Start im Hintergrund auffrischen), sonst aus dem Netz
    static func json() async -> String? {
        if let s = sofort() {
            auffrischen()
            return s
        }
        return await ausNetz()
    }

    /// Einmal je Start im Hintergrund neu holen (nächste Karte nutzt den neuen Stand)
    static func auffrischen() {
        guard !aufgefrischt else { return }
        aufgefrischt = true
        Task { _ = await ausNetz() }
    }

    private static func ausNetz() async -> String? {
        if let t = laeuft { return await t.value }
        let adresse = MapLibreKarte.stilAdresse
        let t = Task<String?, Never> {
            let s = await Task.detached(priority: .utility) { () async -> String? in
                guard let antwort = try? await URLSession.shared.data(from: adresse),
                      (antwort.1 as? HTTPURLResponse)?.statusCode == 200 else { return nil }
                return aufbereiten(antwort.0)
            }.value
            if let s {
                imSpeicher = s
                let d = Data(s.utf8)
                Task.detached(priority: .utility) { try? d.write(to: datei, options: .atomic) }
            }
            return s
        }
        laeuft = t
        let s = await t.value
        laeuft = nil
        aufgefrischt = true
        return s
    }

    /// Globus einschalten (Web: map.setProjection({type:"globe"})); Kamera bestimmt die Seite, nicht der Stil
    /// (sonst springt sie beim Laden auf dessen Mitte)
    nonisolated static func aufbereiten(_ daten: Data) -> String? {
        guard var stil = (try? JSONSerialization.jsonObject(with: daten)) as? [String: Any], stil["layers"] != nil else { return nil }
        stil["projection"] = ["type": "globe"]
        for k in ["center", "zoom", "bearing", "pitch"] { stil.removeValue(forKey: k) }
        guard let neu = try? JSONSerialization.data(withJSONObject: stil) else { return nil }
        return String(data: neu, encoding: .utf8)
    }
}
