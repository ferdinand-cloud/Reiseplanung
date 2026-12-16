import SwiftUI

/// Einen Ort auf der Karte öffnen (z. B. Ort in einer Story, Profil-/Fotos-Thread): Hauptseiten wechseln auf den Reiter Karte,
/// die Karte fliegt hin und zeigt die Ortskarte (`OrtTrefferBlatt`, wie ein Suchtreffer).
/// Aufruf: `@Environment(\.ortAufKarte) private var ortAufKarte` und
/// `ortAufKarte?(OrtTreffer(id: "story|…", name: name, adresse: "", breite: la, laenge: lo, kategorie: kat))`.
/// Vollbild-Ansichten (Story, Foto) vorher selbst schließen.
extension EnvironmentValues {
    @Entry var ortAufKarte: (@MainActor @Sendable (OrtTreffer) -> Void)? = nil
}

/// Wie oft der offene Reiter erneut angetippt wurde (Web tbHome: Profil zurück auf „Meine“ und nach oben, Chats in die Übersicht).
/// Apple nimmt den Stapel und den Scrollstand selbst zurück; Seiten mit eigenem Zustand (Profil-Reiter) hören mit
/// `.onChange(of: reiterNochmal) { … }` darauf.
extension EnvironmentValues {
    @Entry var reiterNochmal: Int = 0
}

/// Nächste gezeichnete ÖPNV-Station zu einer Lage (Web stationLine in der Ortskarte); setzt die Karte für ihre Ortskarten,
/// nil = keine ÖPNV-Zeile (Beobachter, Ortskarte außerhalb der Karte)
extension EnvironmentValues {
    @Entry var stationBei: (@MainActor @Sendable (Double, Double) -> (Haltestelle, Double)?)? = nil
}

/// Ortskarte in der Ansicht (Karte „Unterwegs“, Web finRO/edPen): gesetzt = nur lesen, Stift neben × schaltet aufs Planen
extension EnvironmentValues {
    @Entry var ansichtStift: (@MainActor @Sendable () -> Void)? = nil
}
