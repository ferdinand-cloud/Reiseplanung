import SwiftUI

@main
struct YovamoApp: App {
    @State private var konto = KontoModell()

    init() {
        FirebaseStart.konfigurieren()
    }

    var body: some Scene {
        WindowGroup {
            if let n = Vorschau.name {
                VorschauWurzel(name: n)   // Bildvergleich (Vorschau.swift), ohne Anmeldung
            } else {
                Wurzel()
                    .environment(konto)
            }
        }
    }
}

/// Entscheidet zwischen Anmeldung und Reisen.
struct Wurzel: View {
    @Environment(KontoModell.self) private var konto
    @State private var bedingungen = NutzungsbedingungenModell()

    var body: some View {
        Group {
            if !FirebaseStart.bereit {
                OhneKonfiguration()
            } else if konto.laedt {
                ProgressView()
            } else if let uid = konto.uid {
                Hauptseiten(uid: uid)
                    .onlineHerzschlag(uid: uid)
                    .chatHinweis()   // Glas-Banner bei neuer Chat-Nachricht mit Schnellantwort (Chat-Thread, Web 08c)
                    .task(id: uid) {
                        bedingungen.beobachten(uid: uid)
                        Sicherheit.shared.starten(uid: uid)
                    }
                    .fullScreenCover(isPresented: .constant(bedingungen.noetig)) {
                        NutzungsbedingungenAnsicht(modell: bedingungen)
                    }
            } else {
                AnmeldenAnsicht()
            }
        }
        .tint(Farbe.akzent)
        .task { konto.beobachten() }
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
