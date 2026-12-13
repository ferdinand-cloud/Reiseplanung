import UIKit
import Photos
import FirebaseFirestore
import FirebaseStorage

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// „In Fotos sichern“ und Aufräumen nach „Foto löschen“ in der Foto-Ansicht (Web: phSaveLib, phFlush → delete).

enum FotoSichern {
    /// Sichern nur, wenn die App den Grund dafür in der Info.plist nennt (sonst beendet iOS die App beim Zugriff)
    static var moeglich: Bool {
        Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryAddUsageDescription") != nil
    }

    /// Foto in die Mediathek legen (nur Hinzufügen, kein Lesezugriff)
    static func inMediathek(_ bild: UIImage) async -> Bool {
        guard let daten = bild.jpegData(compressionQuality: 0.92) else { return false }
        return await speichern(daten)
    }

    nonisolated private static func speichern(_ daten: Data) async -> Bool {
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else { return false }
        do {
            try await PHPhotoLibrary.shared().performChanges {
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: daten, options: nil)
            }
            return true
        } catch {
            return false
        }
    }

    /// Foto-Dokument und Datei entfernen, nachdem das Foto aus der Reise genommen wurde (Fehler still, wie die Web-App)
    static func dokumentEntfernen(reise: String, foto: String) async {
        guard FirebaseStart.an else { return }
        try? await Firestore.firestore().collection("trips").document(reise).collection("photos").document(foto).delete()
        try? await Storage.storage().reference(withPath: "trips/\(reise)/fotos/\(foto)").delete()
    }
}
