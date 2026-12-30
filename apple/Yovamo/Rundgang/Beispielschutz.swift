import Foundation
import Observation
import FirebaseCore
import FirebaseFirestore
import FirebaseStorage

// Beispielreise im Rundgang: „nichts wird gespeichert“ (Skript, Ferdinand 24.12.2026).
// Der Rundgang zeigt die echten Seiten der App mit einer Beispielreise. Damit dort nie etwas ins Konto oder zum Server
// gelangt, greifen drei Schichten, solange `Beispielschutz.an` gilt:
//  1. `FirebaseStart.an` ist falsch (Horcher und Schreibwege, die das schon prüfen, ruhen).
//  2. Schreibfunktionen beginnen mit `try Beispielschutz.pruefen()` bzw. `guard !Beispielschutz.an` (Test BeispielschutzTests
//     sucht im Quelltext nach Schreibwegen ohne diese Zeile).
//  3. Auffangnetz: `Firestore` und `Storage` sind in der App eigene Namen (unten). Sie liefern sonst das Original, in der
//     Beispielreise aber eine getrennte leere Datenbank nur im Speicher ohne Netz bzw. einen Speicher ohne Gegenstelle.
// Wer den TYP Firestore braucht (z. B. `var db`), schreibt `FirebaseFirestore.Firestore`.

nonisolated enum Beispielschutz {
    /// Schalter; nur der Rundgang setzt ihn (`Rundgang/RundgangModell.swift`), immer auf dem MainActor
    nonisolated(unsafe) private static var schalter = false

    /// Ein schon laufendes Hochladen echter Fotos bleibt beim echten Konto, auch wenn währenddessen der Rundgang aufgeht
    @TaskLocal static var echtesKonto = false

    static var an: Bool { schalter && !echtesKonto }

    @MainActor static func setzen(_ neu: Bool) { schalter = neu }

    static let text = "In der Beispielreise wird nichts gespeichert."

    struct Fehler: LocalizedError {
        var errorDescription: String? { Beispielschutz.text }
    }

    static func pruefen() throws { if an { throw Fehler() } }

    /// Für Aktionen ohne eigene Fehlermeldung: in der Beispielreise Hinweis zeigen und nichts tun
    @MainActor static func gesperrt() -> Bool {
        guard an else { return false }
        BeispielHinweis.shared.zeigen()
        return true
    }
}

/// Hinweis „In der Beispielreise wird nichts gespeichert.“, gezeigt vom Rundgang über der Seite
@Observable
final class BeispielHinweis {
    static let shared = BeispielHinweis()
    private(set) var sichtbar = false
    @ObservationIgnored private var aus: Task<Void, Never>?

    func zeigen() {
        sichtbar = true
        aus?.cancel()
        aus = Task {
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            sichtbar = false
        }
    }
}

/// Verdeckt den Namen aus FirebaseFirestore (siehe oben)
nonisolated enum Firestore {
    static func firestore() -> FirebaseFirestore.Firestore {
        // ohne eingerichtetes Firebase (Vorschau, Test-Bau) gibt es keine zweite Datenbank
        guard Beispielschutz.an, FirebaseApp.app() != nil else { return FirebaseFirestore.Firestore.firestore() }
        return leer
    }

    nonisolated(unsafe) private static let leer: FirebaseFirestore.Firestore = {
        let db = FirebaseFirestore.Firestore.firestore(database: "beispiel")
        let e = FirestoreSettings()
        e.cacheSettings = MemoryCacheSettings()
        e.host = "127.0.0.1:9"      // selbst wenn das Netz wieder an wäre: keine Gegenstelle
        e.isSSLEnabled = false
        db.settings = e
        db.disableNetwork(completion: nil)
        return db
    }()
}

/// Verdeckt den Namen aus FirebaseStorage (siehe oben)
nonisolated enum Storage {
    static func storage() -> FirebaseStorage.Storage {
        guard Beispielschutz.an, FirebaseApp.app() != nil else { return FirebaseStorage.Storage.storage() }
        return leer
    }

    nonisolated(unsafe) private static let leer: FirebaseStorage.Storage = {
        let s = FirebaseStorage.Storage.storage(url: "gs://beispielreise")
        s.useEmulator(withHost: "127.0.0.1", port: 9)
        s.maxUploadRetryTime = 1
        s.maxDownloadRetryTime = 1
        s.maxOperationRetryTime = 1
        return s
    }()
}
