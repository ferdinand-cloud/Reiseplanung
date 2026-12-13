import Foundation
import FirebaseCore
import FirebaseAppCheck

/// Startet Firebase nur, wenn die Konfigurationsdatei im App-Paket liegt.
/// So baut und testet die GitHub-Action die App auch ohne diese Datei.
/// App Check (docs/APP-CHECK.md): Anbieter wird VOR FirebaseApp.configure() gesetzt.
enum FirebaseStart {
    private(set) static var bereit = false

    /// Läuft die App in Xcodes Vorschau-Canvas (#Preview)?
    static let imCanvas = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    /// Firebase darf benutzt werden: eingerichtet, nicht im Canvas, keine Bildvergleichs-Vorschau (-vorschau).
    /// Jede Stelle, die Listener startet oder schreibt, prüft das, damit Beispieldaten nicht überschrieben werden.
    static var an: Bool { bereit && !imCanvas && Vorschau.name == nil }

    static func konfigurieren() {
        guard !bereit else { return }
        guard Bundle.main.path(forResource: "GoogleService-Info", ofType: "plist") != nil else { return }
        #if DEBUG
        // Simulator und Xcode-Bauten: Debug-Anbieter. Das Token steht beim Start in der Xcode-Konsole
        // („App Check debug token: …“) und wird in der Firebase-Konsole eingetragen. Nie ins Repo.
        AppCheck.setAppCheckProviderFactory(AppCheckDebugProviderFactory())
        #else
        // Ausgelieferte App (TestFlight/App Store): App Attest.
        AppCheck.setAppCheckProviderFactory(YovamoAppCheckFabrik())
        #endif
        FirebaseApp.configure()
        bereit = true
    }
}

/// App Attest für ausgelieferte Bauten (Entitlement erst mit bezahltem Apple-Konto).
final class YovamoAppCheckFabrik: NSObject, AppCheckProviderFactory {
    nonisolated func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        AppAttestProvider(app: app)
    }
}
