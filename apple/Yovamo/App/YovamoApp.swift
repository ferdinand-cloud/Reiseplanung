import SwiftUI

@main
struct YovamoApp: App {
    @State private var konto = KontoModell()
    /// Push über Apple: Gerätekennung, Antippen, Vordergrund (Profil/PushGeraet.swift)
    @UIApplicationDelegateAdaptor(PushAppDelegate.self) private var pushDelegate

    init() {
        FirebaseStart.konfigurieren()
        Netz.shared.starten()   // Netzwächter; mit -offline Firestore nur aus dem Gerätespeicher (Haupt/Netz.swift)
    }

    var body: some Scene {
        WindowGroup {
            Group {
                if let n = Vorschau.name {
                    VorschauWurzel(name: n)   // Bildvergleich (Vorschau.swift), ohne Anmeldung
                } else {
                    Wurzel()
                        .environment(konto)
                }
            }
            .messAnzeige()   // nur mit Startargument -messen (Leistung/Messen.swift)
        }
    }
}

/// Entscheidet zwischen Anmeldung und Reisen.
struct Wurzel: View {
    @Environment(KontoModell.self) private var konto
    @Environment(\.scenePhase) private var phase
    @State private var bedingungen = NutzungsbedingungenModell()

    @State private var rundgang = RundgangModell.shared

    var body: some View {
        ZStack {
            // Beispielreise im Rundgang: die App ist so lange abgebaut (Rundgang/RundgangModell.swift)
            if !rundgang.appWeg { app }
            if rundgang.offen { RundgangWurzel().zIndex(1) }
        }
        .tint(Farbe.akzent)
        .erscheinungsbild()   // Fotos/Profil-Thread: Auto/Hell/Dunkel aus Einstellungen › App und Karte (Web rp-theme)
        .task { konto.beobachten() }
        // Abgemeldet: keine Reisedaten auf Sperr- und Home-Bildschirm lassen (Unterwegs/UnterwegsModell.swift)
        .onChange(of: konto.uid) { alt, neu in if alt != nil, neu == nil { UnterwegsModell.leeren() } }
        // App kommt nach vorn (auch ohne Tipp auf eine Mitteilung): Mitteilungen gelesener Chats wegräumen (wie WhatsApp)
        .onChange(of: phase) { _, p in if p == .active { PushAufraeumen.bald() } }
    }

    @ViewBuilder private var app: some View {
        Group {
            if !FirebaseStart.bereit {
                OhneKonfiguration()
            } else if konto.laedt {
                LogoStart()
            } else if konto.uid == nil || konto.erstelltGerade {
                // Ein Zweig für beides: der Bereich „Konto erstellen“ bleibt offen, bis der Benutzername belegt ist (Fotos-Thread)
                AnmeldenAnsicht()
            } else if !konto.bestaetigt {
                EmailBestaetigenAnsicht()   // wie renderGate: unbestätigte E-Mail sperrt die App (Fotos-Thread, docs/funktionen/01 1.5)
            } else if let uid = konto.uid {
                Hauptseiten(uid: uid)
                    .onlineHerzschlag(uid: uid)
                    .chatHinweis()   // Glas-Banner bei neuer Chat-Nachricht mit Schnellantwort (Chat-Thread, Web 08c)
                    .hochladenFrage()   // Reisefotos später hochladen + einmalige Abfrage mobile Daten (Speicherkonzept 17.12.2026)
                    .storyMeldung(wurzel: true)   // Story teilen: Meldung, „Ansehen“, Weiterschicken nach Funkloch/Neustart (Teilen/StoryHochladen)
                    .task(id: uid) {
                        bedingungen.beobachten(uid: uid)
                        Sicherheit.shared.starten(uid: uid)
                    }
                    // Push über Apple: bei jedem Start Gerätekennung holen und ablegen, wenn erlaubt (Profil/PushGeraet.swift)
                    .task(id: uid) { await PushGeraet.shared.starten(uid: uid) }
                    .fullScreenCover(isPresented: .constant(bedingungen.noetig)) {
                        NutzungsbedingungenAnsicht(modell: bedingungen)
                    }
            }
        }
    }
}

/// Hinweis, solange `GoogleService-Info.plist` fehlt (z. B. im Test-Bau der Action).
struct OhneKonfiguration: View {
    var body: some View {
        ContentUnavailableView(
            "Firebase nicht eingerichtet",
            systemImage: "gearshape.2",
            description: Text("Die Datei GoogleService-Info.plist fehlt im Ordner apple/Yovamo/App. Anleitung: apple/README.md")
        )
    }
}

/// Logo-Start (Web #splash, 08.12.2026): heller Grund, Logo mittig, darunter „Yovamo“ – gleich wie der
/// Startbildschirm (Info.plist UILaunchScreen), damit beim Übergang nichts springt
struct LogoStart: View {
    /// direkt mit Namen (Fortsetzung des Logo-Starts über den Hauptseiten, sonst blendet der Name noch einmal ein)
    var mitName = false
    @State private var name = false

    var body: some View {
        VStack(spacing: 20) {
            Image("logo-start")
                .resizable()
                .frame(width: 96, height: 96)
                .shadow(color: Color(red: 79 / 255, green: 116 / 255, blue: 179 / 255).opacity(0.16), radius: 17, y: 10)
            Text("Yovamo")
                .font(.system(size: 24, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .opacity(name || mitName ? 1 : 0)
        }
        // Logo bleibt an der Stelle des Startbildschirms (Mitte), der Name kommt darunter dazu
        .offset(y: 22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color("StartGrund").ignoresSafeArea())
        .task { withAnimation(.easeOut(duration: 0.3)) { name = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Yovamo wird geladen")
    }
}
