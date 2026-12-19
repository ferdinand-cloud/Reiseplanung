import AVFoundation

// Zuständig: Thread „Hänger beim ersten Tippen im Chat beheben“ (19.12.2026), Ordner Leistung/.
// Xcode meldet „AVAudioSession Hang Risk – This method can lead to UI unresponsiveness if called on the main thread“
// (Thread Performance Checker, Bild von Ferdinand 19.12.2026). setCategory/setActive warten auf den Audio-Dienst des
// Systems (mediaserverd) und können je nach Lage (Bluetooth, Anruf, andere App spielt) spürbar blockieren.
// Darum laufen alle Aufrufe hier auf einer eigenen seriellen Warteschlange: Reihenfolge bleibt erhalten
// (Beenden nach Aktivieren), der Hauptthread wartet nie.

/// Audio-Sitzung der App (Sprachnachricht abspielen/aufnehmen, Ansagen der Navigation) – nie auf dem Hauptthread
nonisolated enum TonSitzung {
    /// eine Warteschlange für alle Sitzungs-Aufrufe (seriell = Aktivieren und Beenden in der Reihenfolge der Aufrufe)
    static let schlange = DispatchQueue(label: "com.yovamo.app.tonsitzung", qos: .userInitiated)

    /// Arbeit auf der Sitzungs-Warteschlange ausführen und auf das Ergebnis warten (ohne den Aufrufer zu blockieren)
    static func ausfuehren<T: Sendable>(_ arbeit: @escaping @Sendable () throws -> T) async throws -> T {
        try await withCheckedThrowingContinuation { (k: CheckedContinuation<T, Error>) in
            schlange.async {
                do { k.resume(returning: try arbeit()) } catch { k.resume(throwing: error) }
            }
        }
    }

    /// Kategorie setzen und aktivieren (vorher auf dem Hauptthread: Hang Risk)
    static func aktivieren(_ kategorie: AVAudioSession.Category, modus: AVAudioSession.Mode,
                           optionen: AVAudioSession.CategoryOptions = []) async throws {
        try await ausfuehren {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(kategorie, mode: modus, options: optionen)
            try s.setActive(true)
        }
    }

    /// Sitzung freigeben, andere Apps spielen weiter (ohne zu warten; läuft nach einem laufenden Aktivieren)
    static func beenden() {
        schlange.async {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        }
    }
}
