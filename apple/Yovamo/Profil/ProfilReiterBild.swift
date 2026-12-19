import SwiftUI
import UIKit

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (docs/funktionen/01 Nr. 9).
/// Eigenes Profilbild als Symbol des Profil-Reiters wie die Web-App (navAv: Profilbild bzw. Anfangsbuchstabe auf Farbverlauf).
/// Die Leiste übernimmt nur fertige Bilder, keine Ansichten mit eigenem Laden → hier als UIImage (rund, 26 pt, Originalfarben).
@Observable
final class ProfilReiterBild {
    static let shared = ProfilReiterBild()
    private(set) var bild: UIImage?
    @ObservationIgnored private var zuletzt: String?

    static let kante: CGFloat = 26

    /// Neu zeichnen, wenn sich Name oder Bild ändern (live wie pfWatch)
    func laden(uid: String, profil: Profil?) async {
        let schluessel = "\(profil?.name ?? "")|\(profil?.bild ?? "")"
        guard schluessel != zuletzt else { return }
        zuletzt = schluessel
        var foto: UIImage?
        if FirebaseStart.an, let q = profil?.bild, profil?.geloescht != true {
            foto = await FotoLader.shared.bild(.daten(q), kante: Self.kante * 3)
        }
        guard schluessel == zuletzt else { return }
        bild = Self.rund(foto: foto, uid: uid, name: profil?.name)
    }

    private static func rund(foto: UIImage?, uid: String, name: String?) -> UIImage? {
        if foto == nil, (name ?? "").isEmpty { return nil }   // noch nichts geladen: Standardsymbol
        let g = CGSize(width: kante, height: kante)
        let inhalt = ZStack {
            Circle().fill(LinearGradient(colors: [ProfilBild.ton(uid, s: 0.28, l: 0.66), ProfilBild.ton(uid, s: 0.25, l: 0.50)],
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
            if let foto {
                Image(uiImage: foto).resizable().scaledToFill()
            } else {
                Text(String(name?.first ?? "?").uppercased())
                    .font(.system(size: kante * 0.45, weight: .semibold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: g.width, height: g.height)
        .clipShape(Circle())
        let r = ImageRenderer(content: inhalt)
        r.scale = 3
        return r.uiImage?.withRenderingMode(.alwaysOriginal)
    }
}

/// Symbol im Reiter: Profilbild, sonst das bisherige Personensymbol
struct ProfilReiterSymbol: View {
    /// ohne Profilbild: Umriss, gewählt gefüllt (Ferdinand 19.12.2026, wie die anderen Reiter)
    var gewaehlt = false
    var body: some View {
        if let b = ProfilReiterBild.shared.bild {
            Image(uiImage: b)
        } else {
            Image(systemName: gewaehlt ? "person.crop.circle.fill" : "person.crop.circle")
                .environment(\.symbolVariants, .none)
        }
    }
}
