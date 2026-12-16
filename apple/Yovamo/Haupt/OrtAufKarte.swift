import SwiftUI

/// Einen Ort auf der Karte öffnen (z. B. Ort in einer Story, Profil-/Fotos-Thread): Hauptseiten wechseln auf den Reiter Karte,
/// die Karte fliegt hin und zeigt die Ortskarte (`OrtTrefferBlatt`, wie ein Suchtreffer).
/// Aufruf: `@Environment(\.ortAufKarte) private var ortAufKarte` und
/// `ortAufKarte?(OrtTreffer(id: "story|…", name: name, adresse: "", breite: la, laenge: lo, kategorie: kat))`.
/// Vollbild-Ansichten (Story, Foto) vorher selbst schließen.
extension EnvironmentValues {
    @Entry var ortAufKarte: (@MainActor @Sendable (OrtTreffer) -> Void)? = nil
}
