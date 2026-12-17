import SwiftUI
import Network
import Observation
import FirebaseFirestore

// App ohne Internet (Ferdinand 17.12.2026, Sprachanruf): Die App startet auch ohne Netz. Anmeldung (Schlüsselbund),
// Reisen, Chats und Profile kommen aus dem Firestore-Speicher auf dem Gerät, Chat-Fotos aus ChatFotoAblage.
// Die Karte zeigt ohne Netz „Keine Internetverbindung“, außer für die Reise ist eine Offline-Karte geladen.
// Nachrichten bleiben auf dem Server (Web-App liest wie bisher); das Gerät hält nur eine Kopie.
//
// Apple (NWPathMonitor, Developer Forums „Network Path Monitoring“): Der Pfad ist nur ein Hinweis für die Anzeige,
// nie eine Vorbedingung für Anfragen – Firestore und MapLibre versuchen es selbst und fallen auf den Speicher zurück.
// Im Simulator meldet NWPathMonitor nach einem Netzwechsel manchmal falsch; zum Prüfen dort das Startargument `-offline`.

/// Netzwächter (Apple NWPathMonitor). `online` ist nur für Hinweise, Daten laden alle Stellen wie bisher.
@Observable
final class Netz {
    static let shared = Netz()

    /// Internet erreichbar (Pfad `.satisfied`). Vor der ersten Meldung `true`, damit beim Start nichts aufblitzt.
    private(set) var online = true
    /// gerade wieder online: Insel zeigt kurz „Wieder online“ (Web netIsland, 1,6 s)
    private(set) var wiederDa = false

    /// Startargument `-offline`: verhält sich wie ohne Netz (Firestore nur aus dem Gerätespeicher, Hinweise an).
    /// Für Oberflächentests und den Kaltstart-Test im Simulator, der keinen Flugmodus hat.
    nonisolated static let simuliert = ProcessInfo.processInfo.arguments.contains("-offline")

    @ObservationIgnored private var waechter: NWPathMonitor?
    @ObservationIgnored private var gestartet = false
    @ObservationIgnored private var wiederAus: Task<Void, Never>?

    func starten() {
        guard !gestartet else { return }
        gestartet = true
        if Self.simuliert {
            online = false
            // wie Flugmodus: Firestore fragt den Server nicht, Abfragen und Horcher antworten aus dem Speicher
            if FirebaseStart.an { Firestore.firestore().disableNetwork(completion: nil) }
            return
        }
        let w = NWPathMonitor()
        w.pathUpdateHandler = Self.handler()
        w.start(queue: DispatchQueue(label: "com.yovamo.netz", qos: .utility))
        waechter = w
    }

    /// Rückruf auf der eigenen Warteschlange des Wächters: bewusst `nonisolated` gebaut (Swift-6-Absturzfalle, README),
    /// der Wert springt danach auf den MainActor
    nonisolated private static func handler() -> @Sendable (NWPath) -> Void {
        { pfad in
            let an = pfad.status == .satisfied
            Task { @MainActor in Netz.shared.setzen(an) }
        }
    }

    private func setzen(_ an: Bool) {
        guard an != online else { return }
        online = an
        wiederAus?.cancel()
        wiederDa = an
        guard an else { return }
        wiederAus = Task {
            try? await Task.sleep(for: .seconds(1.6))
            guard !Task.isCancelled else { return }
            wiederDa = false
        }
    }

    /// Vorschau/Tests: Zustand fest setzen
    func vorschau(online: Bool) { self.online = online; wiederDa = false }

    /// Karte ohne Netz zeigen? Nur, wenn für die Reise keine fertige Offline-Karte auf dem Gerät liegt.
    nonisolated static func karteGesperrt(online: Bool, offlineKarteFertig: Bool) -> Bool {
        !online && !offlineKarteFertig
    }
}

/// Graue Glasinsel oben (docs/BEWEGUNG.md Block 8 Nr. 6, Web `netIsland`/`.offline.isl`): „Offline“ federt herein und
/// bleibt, bei Rückkehr kurz „Wieder online“ (grün). Nicht antippbar, liegt über allem.
private struct OfflineInsel: ViewModifier {
    private var netz: Netz { .shared }

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            Group {
                if !netz.online || netz.wiederDa {
                    Text(netz.online ? "Wieder online" : "Offline")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 7)
                        .background(
                            (netz.online ? Color(red: 63 / 255, green: 127 / 255, blue: 90 / 255) : Color(red: 107 / 255, green: 107 / 255, blue: 115 / 255))
                                .opacity(0.78),
                            in: Capsule())
                        .background(.ultraThinMaterial, in: Capsule())
                        .overlay(Capsule().stroke(.white.opacity(0.18), lineWidth: 0.5))
                        .shadow(color: .black.opacity(0.18), radius: 10, y: 6)
                        .padding(.top, 6)
                        .transition(.move(edge: .top).combined(with: .scale(scale: 0.86)).combined(with: .opacity))
                        .accessibilityIdentifier("offlineInsel")
                }
            }
            .animation(Bewegung.ploppen, value: netz.online)
            .animation(Bewegung.bereich, value: netz.wiederDa)
            .allowsHitTesting(false)
        }
    }
}

extension View {
    /// Insel „Offline“/„Wieder online“ oben (an den Hauptseiten)
    func offlineInsel() -> some View { modifier(OfflineInsel()) }
}

/// Karte ohne Netz (Ferdinand 17.12.2026): Karte abgeblendet, in der Mitte Glas-Karte mit Hinweis.
/// Kopfleiste, Knöpfe und Leiste bleiben bedienbar (liegen darüber), Chats und Plan gehen weiter.
struct KarteOhneNetz: View {
    var body: some View {
        ZStack {
            Rectangle().fill(.regularMaterial).ignoresSafeArea()
            VStack(spacing: 10) {
                Image(systemName: "wifi.slash")
                    .font(.system(size: 30, weight: .light))
                    .foregroundStyle(Farbe.leise)
                Text("Keine Internetverbindung")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                Text("Die Karte lädt wieder, sobald du online bist. Chats, Pläne und Fotos auf dem iPhone kannst du weiter ansehen.")
                    .font(.system(size: 14))
                    .foregroundStyle(Farbe.leise)
                    .multilineTextAlignment(.center)
                Text("Tipp: In den Reise-Einstellungen unter „Offline verfügbar“ die Karte vorher laden.")
                    .font(.system(size: 12.5))
                    .foregroundStyle(Farbe.leise)
                    .multilineTextAlignment(.center)
                    .padding(.top, 2)
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
            .frame(maxWidth: 320)
            .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(32)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("karteOhneNetz")
    }
}
