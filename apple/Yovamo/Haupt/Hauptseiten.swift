import SwiftUI
import YovamoKern

/// Hauptseiten wie die Web-App (Leiste: Karte, Besucht, Entdecken, Suche, Chats, Mitteilungen, Profil),
/// hier in Apples Glas-Leiste (Ferdinand 13.12.2026). iPhone zeigt höchstens 5 Plätze INKLUSIVE Suche,
/// sonst erscheint „Mehr“ (Ferdinand 13.12. 16:25: alles direkt in der Leiste). Daher 4 Reiter + runde Suche;
/// Besucht wandert ins Profil (Vorschlag, Entscheidung offen), Mitteilungen als Glocke im Profil.
struct Hauptseiten: View {
    let uid: String
    @State private var reisen = ReisenModell()
    @State private var reiter: Reiter = .karte
    @State private var suchZiel: OrtTreffer?

    enum Reiter: Hashable { case karte, entdecken, chats, profil, suche }

    var body: some View {
        TabView(selection: $reiter) {
            Tab("Karte", systemImage: "map", value: .karte) {
                KarteSeite(uid: uid, reisen: reisen, suchZiel: $suchZiel)
            }
            Tab("Entdecken", systemImage: "safari", value: .entdecken) {
                EntdeckenSeite(uid: uid, reisen: reisen)
            }
            Tab("Chats", systemImage: "bubble.left", value: .chats) {
                ChatSeite(uid: uid, reisen: reisen)
            }
            Tab("Profil", systemImage: "person.crop.circle", value: .profil) {
                ProfilSeite(uid: uid, reisen: reisen)
            }
            Tab(value: .suche, role: .search) {
                SucheSeite { treffer in
                    suchZiel = treffer
                    reiter = .karte
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .task(id: uid) { reisen.starten(uid: uid) }
    }
}

/// Platzhalter „noch nicht verfügbar“ (wie Vorschau-Funktionen in der Web-App)
struct BaldSeite: View {
    let titel: String
    let symbol: String
    let text: String

    var body: some View {
        NavigationStack {
            ContentUnavailableView {
                Label("Noch nicht verfügbar", systemImage: symbol)
            } description: {
                Text(text)
            }
            .navigationTitle(titel)
        }
    }
}
