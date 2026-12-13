import SwiftUI
import YovamoKern

/// Hauptseiten wie die Web-App: Karte, Besucht, Entdecken, Suche, Chats, Mitteilungen, Profil
/// in einer eigenen Glas-Leiste unten (Leiste.swift, Ferdinand 13.12.2026 „alle Reiter wie in der Web-App“).
/// Alle Seiten bleiben geladen (Zustand und Scrollstand bleiben beim Wechsel erhalten), sichtbar ist nur die gewählte.
struct Hauptseiten: View {
    let uid: String
    @State private var reisen = ReisenModell()
    @State private var leiste = LeisteModell()
    @State private var reiter: Reiter = .karte
    @State private var suchZiel: OrtTreffer?

    nonisolated enum Reiter: Hashable, Sendable { case karte, besucht, entdecken, suche, chats, mitteilungen, profil }

    private var knoepfe: [LeisteKnopf] {
        [
            LeisteKnopf(id: .karte, titel: "Karte", symbol: "map", symbolGewaehlt: "map.fill"),
            LeisteKnopf(id: .besucht, titel: "Besucht", symbol: "list.bullet", symbolGewaehlt: "list.bullet"),
            LeisteKnopf(id: .entdecken, titel: "Entdecken", symbol: "safari", symbolGewaehlt: "safari.fill"),
            LeisteKnopf(id: .suche, titel: "Suche", symbol: "magnifyingglass", symbolGewaehlt: "magnifyingglass"),
            LeisteKnopf(id: .chats, titel: "Chats", symbol: "bubble.left", symbolGewaehlt: "bubble.left.fill"),
            LeisteKnopf(id: .mitteilungen, titel: "Mitteilungen", symbol: "bell", symbolGewaehlt: "bell.fill"),
            LeisteKnopf(id: .profil, titel: "Profil", symbol: "person.crop.circle", symbolGewaehlt: "person.crop.circle.fill"),
        ]
    }

    var body: some View {
        ZStack {
            seite(.karte) { KarteSeite(uid: uid, reisen: reisen, suchZiel: $suchZiel) }
            seite(.besucht) {
                BaldSeite(titel: "Besucht", symbol: "list.bullet",
                          text: "Deine besuchten Orte, Highlights und Fotos. Bis dahin in der Web-App.")
            }
            seite(.entdecken) { EntdeckenSeite(uid: uid, reisen: reisen) }
            seite(.suche) {
                SucheSeite { treffer in
                    suchZiel = treffer
                    reiter = .karte
                }
            }
            seite(.chats) { ChatSeite(uid: uid, reisen: reisen) }
            seite(.mitteilungen) {
                BaldSeite(titel: "Mitteilungen", symbol: "bell",
                          text: "Anfragen, Kommentare und Hinweise. Bis dahin in der Web-App.")
            }
            seite(.profil) { ProfilSeite(uid: uid, reisen: reisen) }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if leiste.sichtbar {
                GlasLeiste(knoepfe: knoepfe, reiter: $reiter) { _ in }
                    .padding(.bottom, 2)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.25), value: leiste.sichtbar)
        .environment(leiste)
        .task(id: uid) { reisen.starten(uid: uid) }
    }

    /// Jede Seite bleibt im Speicher; nicht gewählte sind unsichtbar und fangen keine Tipps.
    @ViewBuilder
    private func seite<Inhalt: View>(_ r: Reiter, @ViewBuilder inhalt: () -> Inhalt) -> some View {
        let an = reiter == r
        inhalt()
            .opacity(an ? 1 : 0)
            .allowsHitTesting(an)
            .accessibilityHidden(!an)
            .zIndex(an ? 1 : 0)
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
