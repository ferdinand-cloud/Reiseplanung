import SwiftUI
import UserNotifications

// Zuständig: Thread „Push- und Fotozugriff in der App abfragen“ (16.12.2026).
// Erlaubnis für Mitteilungen nach Apples Vorgaben:
// - Gefragt wird im Zusammenhang, nicht beim Start: beim ersten Öffnen eines Chats (Ferdinand 16.12.2026 per Karte),
//   außerdem jederzeit über Einstellungen › Mitteilungen › „Mitteilungen erlauben“.
// - Direkt die Abfrage von iOS, ohne eigenen Vor-Dialog (App-Review 5.1.1(iv): nach einem Erklärtext muss es immer zur
//   Abfrage gehen, kein „Später“). iOS fragt je App nur einmal; danach ändert man es nur in den iPhone-Einstellungen.
// - Nach der Erlaubnis meldet PushGeraet die Gerätekennung bei Apple an (Push vom Server über APNs, seit 24.12.2026).

@Observable
final class PushErlaubnis {
    static let shared = PushErlaubnis()

    private(set) var stand: UNAuthorizationStatus = .notDetermined
    private init() {}

    /// Stand von iOS holen (Einstellungen, Gerätezugriff; nach Rückkehr aus den iPhone-Einstellungen neu)
    func pruefen() async {
        stand = await Self.holen()
        // erlaubt (auch nach Rückkehr aus den iPhone-Einstellungen): bei Apple anmelden (PushGeraet, 24.12.2026)
        if erlaubt { await PushGeraet.shared.registrieren() }
    }

    // außerhalb des MainActor (Swift-6-Absturzfalle: iOS antwortet im Hintergrund, siehe README)
    nonisolated private static func holen() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    nonisolated private static func abfrage() async -> Bool {
        (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])) ?? false
    }

    /// Abfrage von iOS zeigen (nur wenn noch nie gefragt; sonst kommt nichts, iOS merkt sich die Antwort)
    @discardableResult
    func fragen() async -> Bool {
        let ok = await Self.abfrage()
        await pruefen()
        return ok
    }

    /// Beim ersten Öffnen eines Chats: kurz warten, bis der Chat eingeblendet ist, dann einmal fragen
    func imChatFragen() async {
        // Vorschau/Oberflächentests (-vorschau): nie fragen – die offene iOS-Abfrage lag sonst über allen
        // folgenden Vorschau-Bildern (Fehler-Rundgang 21.12.2026, frischer Simulator)
        guard Vorschau.name == nil else { return }
        await pruefen()
        guard stand == .notDetermined else { return }
        try? await Task.sleep(for: .milliseconds(700))
        guard !Task.isCancelled else { return }
        await fragen()
    }

    /// Text für Gerätezugriff/Einstellungen
    var text: String {
        switch stand {
        case .authorized, .provisional, .ephemeral: "Erlaubt"
        case .denied: "Nicht erlaubt"
        default: "Noch nicht gefragt"
        }
    }

    var erlaubt: Bool { stand == .authorized || stand == .provisional || stand == .ephemeral }
}

/// Einstellungen › Mitteilungen › Abschnitt „Push“: Stand, Erlauben-Knopf oder Weg in die iPhone-Einstellungen
struct PushErlaubnisZeilen: View {
    @State private var erlaubnis = PushErlaubnis.shared
    @Environment(\.scenePhase) private var phase

    @Environment(\.openURL) private var oeffnen

    var body: some View {
        Group {
            if erlaubnis.stand == .notDetermined || erlaubnis.stand == .denied {
                // Abgelehnt: iOS zeigt die Abfrage nie wieder (Apple-Vorgabe) – derselbe Knopf führt dann direkt
                // zu Yovamo in den iPhone-Einstellungen, dort nur noch den Schalter umlegen (Ferdinand 16.12.2026)
                Button {
                    if erlaubnis.stand == .notDetermined { Task { await erlaubnis.fragen() } }
                    else if let u = URL(string: UIApplication.openNotificationSettingsURLString) { oeffnen(u) }
                } label: {
                    EinstellungsZeile(titel: "Mitteilungen erlauben", symbol: "bell.badge",
                                      unter: erlaubnis.stand == .denied ? "Abgelehnt – in den iPhone-Einstellungen einschalten" : "iOS fragt dich einmal")
                }
                .foregroundStyle(Farbe.akzent)
            } else {
                HStack {
                    EinstellungsZeile(titel: "Mitteilungen", symbol: "bell")
                    Spacer()
                    Text(erlaubnis.text).font(.subheadline).foregroundStyle(Color.green)
                }
                if let u = URL(string: UIApplication.openNotificationSettingsURLString) {
                    Link(destination: u) { EinstellungsZeile(titel: "Mitteilungen in den iPhone-Einstellungen", symbol: "app.badge") }
                        .foregroundStyle(Farbe.text)
                }
            }
        }
        .task { await erlaubnis.pruefen() }
        .onChange(of: phase) { if phase == .active { Task { await erlaubnis.pruefen() } } }
    }
}
