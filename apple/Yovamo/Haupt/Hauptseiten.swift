import SwiftUI
import YovamoKern

/// Hauptseiten in Apples Glas-Leiste. ENTSCHIEDEN Ferdinand 13.12.2026 16:31: 5 Plätze wie von Apple
/// (iPhone zeigt höchstens 5 inkl. Suche, sonst „Mehr“): Karte, Entdecken, Chats, Profil + runde Suche.
/// Die Liste „Besucht“ liegt in der Karte, Mitteilungen als Knopf im Profil.
struct Hauptseiten: View {
    let uid: String
    @State private var reisen = ReisenModell()
    @State private var reiter: Reiter = .karte
    @State private var suchZiel: OrtTreffer?
    @State private var kartenZiel: ReiseAufKarteZiel?
    /// Zähler: Reiter Karte erneut angetippt (Web tbHome) → Karte schließt Ortskarte, Bereiche, Menüs
    @State private var karteNochmal = 0
    @Environment(KontoModell.self) private var konto

    nonisolated enum Reiter: Hashable, Sendable { case karte, entdecken, chats, profil, suche }

    var body: some View {
        // Erneut antippen des offenen Reiters kommt als Setzen desselben Werts an
        TabView(selection: Binding(get: { reiter }, set: { neu in
            if neu == reiter && neu == .karte { karteNochmal += 1 }
            reiter = neu
        })) {
            Tab("Karte", systemImage: "map", value: .karte) {
                KarteSeite(uid: uid, reisen: reisen, suchZiel: $suchZiel, reiseZiel: $kartenZiel, nochmal: karteNochmal)
            }
            Tab("Entdecken", systemImage: "safari", value: .entdecken) {
                EntdeckenSeite(uid: uid, reisen: reisen)
            }
            Tab("Chats", systemImage: "bubble.left", value: .chats) {
                ChatSeite(uid: uid, reisen: reisen)
            }
            // Fotos-Thread (docs/funktionen/01 Nr. 9): eigenes Profilbild im Reiter wie navAv der Web-App
            Tab(value: .profil) {
                ProfilSeite(uid: uid, reisen: reisen)
            } label: {
                Label { Text("Profil") } icon: { ProfilReiterSymbol() }
            }
            .badge(MitteilungenModell.shared.ungelesen)
            Tab(value: .suche, role: .search) {
                SucheSeite(uid: uid, reisen: reisen) { treffer in   // Fotos-Thread: Personen/Reisen/Orte wie renderGs
                    suchZiel = treffer
                    reiter = .karte
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        // Reiseseite: Knopf „Karte“, Tageskreise, Heute-Insel öffnen die Karte an der Reise/dem Tag (wie Web)
        .environment(\.reiseAufKarte, { @MainActor @Sendable id, tag in
            kartenZiel = ReiseAufKarteZiel(reise: id, tag: tag)
            reiter = .karte
        })
        .mitteilungen(uid: uid, email: konto.email, reisen: reisen.reisen)
        .task(id: uid) { reisen.starten(uid: uid) }
        .task(id: ProfilLader.shared.profil(uid)) {   // Fotos-Thread: Profilbild für den Reiter
            await ProfilReiterBild.shared.laden(uid: uid, profil: ProfilLader.shared.profil(uid))
        }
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
