import SwiftUI

/// Reisende als Gesichter-Stapel auf der Reiseseite (Entwurf A, Ferdinand 20.12.2026; Web `rspFaces` in `09g-reiseseite.js`):
/// eigenes Profilbild zuerst, dann die Mitreisenden, höchstens vier Gesichter überlappend, weitere als „+n“, kleiner Pfeil.
/// Beobachter zählen nicht mit. Allein unterwegs bleibt der Text „Nur du“ (kein Stapel).
struct ReisendeStapel: View {
    let ich: String
    let mitreisende: [String]
    var groesse: CGFloat = 30

    /// Wer als Gesicht erscheint und wie viele im „+n“ stecken (wie Web: mehr als vier Personen → du + drei, Rest als Zahl)
    struct Teile: Equatable {
        var gezeigt: [String]
        var mehr: Int
    }

    static func teile(ich: String, mitreisende: [String]) -> Teile {
        let alle = mitreisende.count + 1
        let zeigen = alle > 4 ? 3 : mitreisende.count
        return Teile(gezeigt: [ich] + Array(mitreisende.prefix(zeigen)), mehr: mitreisende.count - zeigen)
    }

    var body: some View {
        let t = Self.teile(ich: ich, mitreisende: mitreisende)
        HStack(spacing: 3) {
            HStack(spacing: -8 - 4) {   // 8 pt Überlappung wie Web; der Ring (2 pt je Seite) liegt außen um jedes Bild
                ForEach(t.gezeigt, id: \.self) { u in
                    ProfilBild(uid: u, groesse: groesse)
                        .padding(2)
                        .background(Farbe.grund, in: Circle())
                }
                if t.mehr > 0 {
                    Text("+\(t.mehr)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(Farbe.leise)
                        .frame(width: groesse, height: groesse)
                        .background(Color(uiColor: .systemGray5), in: Circle())
                        .padding(2)
                        .background(Farbe.grund, in: Circle())
                }
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Farbe.leise.opacity(0.55))
        }
    }
}
