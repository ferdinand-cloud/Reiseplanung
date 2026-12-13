import SwiftUI
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (Einstieg aus Hauptseiten).
/// Profil: vorerst Reisen und Konto. Profilkopf, Freunde, Mitteilungen folgen.
struct ProfilSeite: View {
    let uid: String
    let reisen: ReisenModell

    var body: some View {
        ReisenListe(uid: uid, modell: reisen)
    }
}
