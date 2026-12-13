import SwiftUI
import YovamoKern

/// Hauptseiten wie die Web-App (Leiste: Karte, Besucht, Entdecken, Suche, Chats, Mitteilungen, Profil),
/// hier in Apples Glas-Leiste (Ferdinand 13.12.2026). iPhone zeigt höchstens 5 Reiter + Suche:
/// Suche ist der eigene Such-Reiter von iOS 26, Mitteilungen liegen als Glocke im Profil.
struct Hauptseiten: View {
    let uid: String
    @State private var reisen = ReisenModell()
    @State private var reiter: Reiter = .karte

    enum Reiter: Hashable { case karte, besucht, entdecken, chats, profil, suche }

    var body: some View {
        TabView(selection: $reiter) {
            Tab("Karte", systemImage: "map", value: .karte) {
                KarteSeite(uid: uid, reisen: reisen)
            }
            Tab("Besucht", systemImage: "list.bullet", value: .besucht) {
                BaldSeite(titel: "Besucht", symbol: "list.bullet",
                          text: "Deine besuchten Orte, Highlights und Fotos. Bis dahin in der Web-App.")
            }
            Tab("Entdecken", systemImage: "safari", value: .entdecken) {
                BaldSeite(titel: "Entdecken", symbol: "safari",
                          text: "Tipps und Stories deiner Freunde. Bis dahin in der Web-App.")
            }
            Tab("Chats", systemImage: "bubble.left", value: .chats) {
                BaldSeite(titel: "Chats", symbol: "bubble.left",
                          text: "Deine Chats. Bis dahin in der Web-App.")
            }
            Tab("Profil", systemImage: "person.crop.circle", value: .profil) {
                ProfilSeite(uid: uid, reisen: reisen)
            }
            Tab(value: .suche, role: .search) {
                BaldSeite(titel: "Suche", symbol: "magnifyingglass",
                          text: "Orte, Reisen und Personen suchen. Bis dahin in der Web-App.")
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

/// Profil: vorerst Reisen und Konto. Profilkopf, Freunde, Mitteilungen folgen.
struct ProfilSeite: View {
    let uid: String
    let reisen: ReisenModell

    var body: some View {
        ReisenListe(uid: uid, modell: reisen)
    }
}
