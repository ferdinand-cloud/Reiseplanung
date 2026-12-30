import SwiftUI
import YovamoKern

/// Rundgang über der App: Karten, echte Seiten mit Beispielreise, freies Ansehen. Liegt in `Wurzel` über allem.
struct RundgangWurzel: View {
    @State private var m = RundgangModell.shared
    @State private var hinweis = BeispielHinweis.shared

    var body: some View {
        ZStack {
            switch m.phase {
            case .zu: EmptyView()
            case .karten:
                RundgangKarten(m: m)
                    .transition(m.appWeg ? .opacity : .move(edge: .bottom))
            case .wechsel:
                Farbe.grund.ignoresSafeArea().transition(.opacity)
            case .probe(let z):
                RundgangBand(titel: "Beispielreise", zusatz: "nichts wird gespeichert", knopf: "Zum Rundgang") { m.zuDenKarten() } inhalt: {
                    RundgangProbe(ziel: z) { m.zuDenKarten() }
                }
                .transition(.opacity)
            case .frei:
                RundgangBand(titel: "Beispielreise", zusatz: "nichts wird gespeichert", knopf: "Beenden") { m.schliessen() } inhalt: { RundgangFrei() }
                    .transition(.opacity)
            case .einladung(let k):
                RundgangBand(titel: k.name.isEmpty ? "Reise" : k.name, zusatz: "", knopf: "Zum Rundgang") { m.zuDenKarten() } inhalt: {
                    NavigationStack { ReiseAnsicht(kopf: k, uid: UserUid.jetzt) }
                }
                .transition(.opacity)
            }
        }
        .overlay(alignment: .bottom) {
            if hinweis.sichtbar {
                Text(Beispielschutz.text)
                    .font(.system(size: 14.5, weight: .medium))
                    .foregroundStyle(Farbe.text)
                    .padding(.horizontal, 16).padding(.vertical, 11)
                    .glassEffect(.regular, in: Capsule())
                    .padding(.bottom, 90)
                    .transition(.opacity)
            }
        }
        .animation(Bewegung.ruhig, value: hinweis.sichtbar)
    }
}

/// Schmales Band über den echten Seiten. Eigene Zeile statt Überlagerung, damit Kopfknöpfe der Seiten frei bleiben.
struct RundgangBand<Inhalt: View>: View {
    let titel: String
    let zusatz: String
    let knopf: String
    let aktion: () -> Void
    @ViewBuilder let inhalt: () -> Inhalt

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(titel).font(.system(size: 13.5, weight: .semibold)).foregroundStyle(Farbe.text)
                    if !zusatz.isEmpty { Text(zusatz).font(.system(size: 12)).foregroundStyle(Farbe.leise) }
                }
                .lineLimit(1)
                .accessibilityElement(children: .combine)
                Spacer(minLength: 8)
                Button(action: aktion) {
                    Text(knopf).font(.system(size: 14, weight: .semibold)).lineLimit(1).fixedSize()
                }
                .buttonStyle(.glass)
                .buttonBorderShape(.capsule)
                .tint(Farbe.akzent)
                .accessibilityIdentifier("rundgangZurueck")
            }
            .padding(.horizontal, 16)
            .frame(height: 44)
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            inhalt()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Farbe.grund.ignoresSafeArea())
        .defaultAppStorage(UserDefaults(suiteName: BeispielDaten.ablage) ?? .standard)
    }
}

/// „Beispielreise weiter ansehen“: die Hauptseiten mit der Beispielreise, ohne Profil und Einstellungen (die gehören zum Konto)
struct RundgangFrei: View {
    @State private var reisen = ReisenModell()
    @State private var suchZiel: OrtTreffer?
    @State private var reiseZiel: ReiseAufKarteZiel?
    @State private var zielKarte: String?
    @State private var reiter = "karte"
    private let kopf = BeispielDaten.kopf(beobachter: false)
    private let reise = BeispielDaten.reise

    var body: some View {
        TabView(selection: $reiter) {
            Tab("Karte", systemImage: "map", value: "karte") {
                KarteSeite(uid: BeispielDaten.ich, reisen: reisen, suchZiel: $suchZiel, reiseZiel: $reiseZiel, zielKarte: $zielKarte, vorschau: reise)
            }
            Tab("Reise", systemImage: "suitcase", value: "reise") {
                NavigationStack { ReiseAnsicht(kopf: kopf, uid: BeispielDaten.ich, vorschau: reise) }
            }
            Tab("Entdecken", systemImage: "safari", value: "entdecken") { EntdeckenSeite(uid: BeispielDaten.ich, reisen: reisen) }
            Tab("Chats", systemImage: "bubble.left", value: "chats") { ChatSeite(uid: BeispielDaten.ich, reisen: reisen) }
        }
        .tabBarMinimizeBehavior(.never)
        .environment(\.reiseAufKarte, { @MainActor @Sendable id, tag in
            reiseZiel = ReiseAufKarteZiel(reise: id, tag: tag)
            reiter = "karte"
        })
        .environment(\.ortAufKarte, { @MainActor @Sendable t in
            suchZiel = t
            reiter = "karte"
        })
        .onAppear { reisen.vorschau([kopf]) }
    }
}
