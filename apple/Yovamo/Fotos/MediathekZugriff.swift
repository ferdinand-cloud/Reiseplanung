import SwiftUI
import Photos
import PhotosUI
import CoreLocation

// Zuständig: Thread „Push- und Fotozugriff in der App abfragen“ (16.12.2026).
// Fotozugriff (Lesen) auf die Mediathek nach Apples Vorgaben:
// - Gefragt wird nie beim Start, sondern im Zusammenhang: wenn man zum ersten Mal Fotos zu einer Reise hinzufügt
//   (Ort › Fotos hinzufügen, „Foto aus Mediathek“, „Fotos zuordnen“). Danach öffnet sich die Auswahl wie bisher.
// - Grund in der Info.plist (NSPhotoLibraryUsageDescription, project.yml); ohne ihn beendet iOS die App beim Zugriff.
// - Abgelehnt oder „Eingeschränkt“: alles geht weiter über die Auswahl von Apple (PhotosPicker braucht keinen Zugriff).
// - Mit vollem Zugriff liest die App Aufnahmeort und -zeit aus der Mediathek (PHAsset), auch wenn die Auswahl die
//   Ortsdaten aus der Datei entfernt hat (Auswahl › Optionen › Ort aus). Hochgeladen wird weiterhin ohne Metadaten.
// - Die automatische iOS-Rückfrage „Auswahl ändern“ ist abgeschaltet (Info.plist PHPhotoLibraryPreventAutomaticLimitedAccessAlert).

enum MediathekZugriff {
    /// Stand für Anzeigen (Einstellungen › Gerätezugriff)
    static var stand: PHAuthorizationStatus { PHPhotoLibrary.authorizationStatus(for: .readWrite) }

    /// Nur fragen, wenn die App den Grund in der Info.plist nennt (sonst beendet iOS die App)
    static var moeglich: Bool { Bundle.main.object(forInfoDictionaryKey: "NSPhotoLibraryUsageDescription") != nil }

    /// Einmal fragen, wenn noch nie gefragt; sonst sofort zurück (iOS fragt nie ein zweites Mal)
    static func beiBedarfFragen() async {
        guard moeglich, stand == .notDetermined else { return }
        await anfragen()
    }

    /// außerhalb des MainActor (Swift-6-Absturzfalle: iOS antwortet im Hintergrund, siehe README)
    nonisolated private static func anfragen() async {
        _ = await PHPhotoLibrary.requestAuthorization(for: .readWrite)
    }

    /// Mit Zugriff: Aufnahmeort/-zeit eines gewählten Fotos aus der Mediathek (nur nötig, wenn die Datei keine hat)
    nonisolated static func ortUndZeit(_ kennung: String?) -> (Double?, Double?, Date?) {
        guard let kennung else { return (nil, nil, nil) }
        let s = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        guard s == .authorized || s == .limited,
              let a = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: nil).firstObject else { return (nil, nil, nil) }
        return (a.location?.coordinate.latitude, a.location?.coordinate.longitude, a.creationDate)
    }

    /// Mediathek lesbar? Dann liefert die Auswahl Kennungen der Fotos (sonst nil)
    static var mitKennung: Bool { stand == .authorized || stand == .limited }
}

extension FotoDatei {
    /// Fehlende Ortsdaten aus der Mediathek ergänzen (nur mit Fotozugriff)
    nonisolated func ergaenzt(_ kennung: String?) -> FotoDatei {
        guard breite == nil || wann == nil else { return self }
        let (la, lo, w) = MediathekZugriff.ortUndZeit(kennung)
        guard la != nil || w != nil else { return self }
        return FotoDatei(jpeg: jpeg, breite: breite ?? la, laenge: breite == nil ? lo : laenge, wann: wann ?? w)
    }
}

/// Auswahl von Apple öffnen, vorher einmal nach Fotozugriff fragen. `offen` setzt der Aufrufer, die Auswahl erscheint
/// erst nach der Antwort (sonst lägen Rückfrage und Auswahl übereinander).
private struct MediathekAuswahl: ViewModifier {
    @Binding var offen: Bool
    @Binding var auswahl: [PhotosPickerItem]
    let hoechstens: Int
    @State private var zeigen = false

    func body(content: Content) -> some View {
        content
            .photosPicker(isPresented: $zeigen, selection: $auswahl, maxSelectionCount: hoechstens, selectionBehavior: .default,
                          matching: .images, preferredItemEncoding: .current, photoLibrary: .shared())
            .onChange(of: offen) { _, neu in
                guard neu, !zeigen else { return }
                Task {
                    await MediathekZugriff.beiBedarfFragen()
                    zeigen = true
                }
            }
            .onChange(of: zeigen) { _, neu in if !neu { offen = false } }
    }
}

extension View {
    /// Wie `.photosPicker(isPresented:)`, fragt beim ersten Mal nach Fotozugriff und liefert dann Kennungen der Fotos
    func mediathekAuswahl(offen: Binding<Bool>, auswahl: Binding<[PhotosPickerItem]>, hoechstens: Int) -> some View {
        modifier(MediathekAuswahl(offen: offen, auswahl: auswahl, hoechstens: hoechstens))
    }
}

extension ZuordnenVorschau {
    /// Fehlende Ortsdaten aus der Mediathek ergänzen (nur mit Fotozugriff)
    nonisolated func ergaenzt(_ kennung: String?) -> ZuordnenVorschau {
        guard breite == nil || wann == nil else { return self }
        let (la, lo, w) = MediathekZugriff.ortUndZeit(kennung)
        guard la != nil || w != nil else { return self }
        return ZuordnenVorschau(vorschau: vorschau, breite: breite ?? la, laenge: breite == nil ? lo : laenge, wann: wann ?? w)
    }
}
