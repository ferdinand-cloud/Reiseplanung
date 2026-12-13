import Foundation
import FirebaseCore

/// Startet Firebase nur, wenn die Konfigurationsdatei im App-Paket liegt.
/// So baut und testet die GitHub-Action die App auch ohne diese Datei.
enum FirebaseStart {
    private(set) static var bereit = false

    static func konfigurieren() {
        guard !bereit else { return }
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        FirebaseApp.configure()
        bereit = true
    }
}
