import Foundation
import FirebaseCore
import FirebaseAppCheck
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage

/// Startet Firebase nur, wenn die Konfigurationsdatei im App-Paket liegt.
/// So baut und testet die GitHub-Action die App auch ohne diese Datei.
/// App Check (docs/APP-CHECK.md): Anbieter wird VOR FirebaseApp.configure() gesetzt.
enum FirebaseStart {
    private(set) static var bereit = false

    /// Läuft die App in Xcodes Vorschau-Canvas (#Preview)?
    static let imCanvas = ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1"

    /// Firebase darf benutzt werden: eingerichtet, nicht im Canvas, keine Bildvergleichs-Vorschau (-vorschau),
    /// nicht in der Beispielreise des Rundgangs (Rundgang/Beispielschutz.swift).
    /// Jede Stelle, die Listener startet oder schreibt, prüft das, damit Beispieldaten nicht überschrieben werden.
    static var an: Bool { bereit && !imCanvas && Vorschau.name == nil && !Beispielschutz.an }

    static func konfigurieren() {
        guard !bereit else { return }
        #if DEBUG
        if ProcessInfo.processInfo.environment["YOVAMO_EMULATOR"] == "1" { emulatorEinrichten(); return }
        #endif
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
        // Chat-Nachrichten und andere Daten bleiben auf dem Gerät wie bei WhatsApp (Ferdinand 17.12.2026, Chat-Thread):
        // dauerhafter Firestore-Speicher (offline lesbar, Neuöffnen zeigt sofort den Stand, Server liefert nur Änderungen)
        // mit 512 MB statt der Vorgabe 100 MB, damit ältere Verläufe nicht so früh verdrängt werden.
        // Muss vor jedem anderen Firestore-Zugriff gesetzt werden.
        let db = Firestore.firestore()
        let einstellungen = db.settings
        einstellungen.cacheSettings = PersistentCacheSettings(sizeBytes: NSNumber(value: 512 * 1024 * 1024))
        db.settings = einstellungen
        // Chat-Fotos ins normale iPhone-iCloud-Backup (Speicherkonzept 17.12.2026, ChatMedien.swift)
        Task.detached(priority: .utility) { ChatFotoAblage.insBackup() }
        bereit = true
    }
}

#if DEBUG
extension FirebaseStart {
    static let emulatorProjekt = "demo-rp"

    /// Prüfstand (25.12.2026): Schreibwege der App gegen die Firebase-Emulatoren mit den echten Regeln aus `regeln/`, ohne echtes Konto.
    /// „demo-“-Projekte erreichen nie einen echten Server. `bereit` bleibt falsch, die App selbst benutzt Firebase also nicht;
    /// nur Tests rufen Schreibwege direkt auf (YovamoTests/StoryEmulatorTests).
    static func emulatorEinrichten() {
        guard FirebaseApp.app() == nil else { return }
        let o = FirebaseOptions(googleAppID: "1:123456789012:ios:1234567890abcdef", gcmSenderID: "123456789012")
        o.projectID = emulatorProjekt
        o.apiKey = "AIzaSyEmulatorEmulatorEmulatorEmulator0"
        o.storageBucket = "\(emulatorProjekt).appspot.com"
        FirebaseApp.configure(options: o)
        Auth.auth().useEmulator(withHost: "127.0.0.1", port: 9099)
        // Firestore: `useEmulator` setzt auf iOS nur den Host, die Verschlüsselung bleibt an (FIRFirestore.mm). Der Emulator spricht
        // unverschlüsselt, sonst „client is offline“ (Code 14). Vor dem ersten Zugriff setzen; Speicher nur im RAM, damit nichts übrig bleibt.
        let e = FirestoreSettings()
        e.host = "127.0.0.1:8085"
        e.isSSLEnabled = false
        e.cacheSettings = MemoryCacheSettings()
        FirebaseFirestore.Firestore.firestore().settings = e
        FirebaseStorage.Storage.storage().useEmulator(withHost: "127.0.0.1", port: 9199)
    }
}
#endif

/// Wer ist angemeldet? Für Ansichten (`body` und berechnete Werte), die auch ohne eingerichtetes Firebase laufen:
/// `Auth.auth()` stürzt ohne `GoogleService-Info.plist` ab (Vorschau und Oberflächentests auf GitHub, 25.12.2026).
/// Ansichten lesen deshalb hier statt `Auth.auth()` (Test FirebaseZugriffTests).
enum AngemeldetesKonto {
    private static var nutzer: FirebaseAuth.User? { FirebaseApp.app() == nil ? nil : Auth.auth().currentUser }
    static var uid: String? { nutzer?.uid }
    static var mail: String? { nutzer?.email }
}

/// App Attest für ausgelieferte Bauten (Entitlement erst mit bezahltem Apple-Konto).
final class YovamoAppCheckFabrik: NSObject, AppCheckProviderFactory {
    nonisolated func createProvider(with app: FirebaseApp) -> AppCheckProvider? {
        AppAttestProvider(app: app)
    }
}
