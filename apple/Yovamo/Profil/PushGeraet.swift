import SwiftUI
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseFirestore

// Zuständig: Thread „Push-Mitteilungen in der iPhone-App bauen“ (24.12.2026, Zweig iphone/push).
// Echte Push-Mitteilungen über Apple (APNs), Gestaltung docs/PUSH-DESIGN.md, Server functions/index.js › anIphones:
// - Nach erteilter Erlaubnis meldet sich die App bei jedem Start bei Apple an (Apple: Kennung kann sich ändern) und legt
//   die Gerätekennung unter push/{uid}/ios/{kennung} ab (Regeln (27), docs/DATENMODELL.md). env = Sandbox (Xcode-Bau)
//   oder Production (TestFlight/App Store) – der Server schickt an den passenden Apple-Dienst.
// - Abmelden löscht die Kennung, bevor die Anmeldung endet (sonst kämen Mitteilungen des alten Kontos aufs Gerät).
// - Antippen: Chat-Mitteilung öffnet den Chat (wie der Hinweis in der App), alles andere die Mitteilungen im Profil.
// - Ton: Einstellungen › Mitteilungen › Ton (MitteilungsTon, Standard Esel „I-A“), Feld ton am Gerät (Regeln (28)).
// - App im Vordergrund: Chat-Nachrichten zeigt der eigene Hinweis oben (ChatHinweis), deshalb dort kein System-Banner.

@Observable
final class PushGeraet {
    static let shared = PushGeraet()
    private init() {}

    @ObservationIgnored private var uid: String?
    @ObservationIgnored private var kennung: String?
    /// zuletzt gespeichert (Kennung + Konto), damit nicht bei jedem Start neu geschrieben wird
    @ObservationIgnored private var gespeichert: String?

    #if DEBUG
    static let umgebung = "dev"    // Xcode-Bau: aps-environment development → Apple-Sandbox
    #else
    static let umgebung = "prod"   // TestFlight/App Store: aps-environment production
    #endif

    /// Nach der Anmeldung (Hauptseiten): merken und, wenn erlaubt, bei Apple anmelden
    func starten(uid: String) async {
        guard FirebaseStart.an else { return }
        self.uid = uid
        await registrieren()
    }

    /// Bei Apple anmelden, sobald Mitteilungen erlaubt sind (auch direkt nach der Abfrage, PushErlaubnis.fragen)
    func registrieren() async {
        guard FirebaseStart.an, uid != nil else { return }
        let s = await Self.stand()
        guard s == .authorized || s == .provisional || s == .ephemeral else { return }
        UIApplication.shared.registerForRemoteNotifications()
        if let k = kennung { speichern(k) }
    }

    nonisolated private static func stand() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }

    /// Apple hat die Kennung geliefert (AppDelegate)
    func erhalten(_ daten: Data) {
        let k = daten.map { String(format: "%02x", $0) }.joined()
        kennung = k
        speichern(k)
    }

    private func speichern(_ k: String) {
        guard FirebaseStart.an, let uid, Auth.auth().currentUser?.uid == uid else { return }
        let schluessel = uid + "/" + k
        guard gespeichert != schluessel else { return }
        gespeichert = schluessel
        let db = Firestore.firestore()
        let jetzt = NSNumber(value: Int64(Date().timeIntervalSince1970 * 1000))
        let info = Bundle.main.infoDictionary
        let v = "\(info?["CFBundleShortVersionString"] as? String ?? "") (\(info?["CFBundleVersion"] as? String ?? ""))"
        // push/{uid} muss es geben (der Server liest dort Schalter und „Nur Name“); merge lässt bestehende Werte stehen
        db.collection("push").document(uid).setData(["at": jetzt], merge: true)
        db.collection("push").document(uid).collection("ios").document(k)
            .setData(["env": Self.umgebung, "at": jetzt, "v": String(v.prefix(40))]) { [weak self] f in
                if f != nil { Task { @MainActor in self?.gespeichert = nil } }
                else { Task { @MainActor in self?.tonSpeichern() } }
            }
    }

    /// Einstellungen › Mitteilungen › Ton geändert: sofort am Gerät ablegen (Server liest push/{uid}/ios/{kennung}.ton)
    func tonGeaendert() { tonSpeichern() }

    /// Ton getrennt von der Kennung schreiben: wäre das Feld noch nicht erlaubt (Regeln (28) nicht veröffentlicht),
    /// bleibt die Kennung trotzdem gültig und Mitteilungen kommen mit dem Standard (Esel).
    private func tonSpeichern() {
        guard FirebaseStart.an, let uid, let k = kennung, Auth.auth().currentUser?.uid == uid else { return }
        Firestore.firestore().collection("push").document(uid).collection("ios").document(k)
            .updateData(["ton": MitteilungsTon.gewaehlt.rawValue])
    }

    /// Vor dem Abmelden: Kennung dieses Geräts entfernen, danach `fertig` (höchstens 2 s warten)
    func abmelden(fertig: @escaping @MainActor @Sendable () -> Void) {
        // Apple stellt ab jetzt nichts mehr zu, auch wenn das Löschen der Kennung ohne Netz erst später klappt oder die Kennung bei
        // diesem Start noch nicht da war; die nächste Anmeldung meldet das Gerät neu an (`registrieren`)
        if FirebaseStart.an { UIApplication.shared.unregisterForRemoteNotifications() }
        guard FirebaseStart.an, let uid, let k = kennung, Auth.auth().currentUser?.uid == uid else {
            self.uid = nil; gespeichert = nil; fertig(); return
        }
        self.uid = nil
        gespeichert = nil
        let einmal = Einmal(fertig)
        Firestore.firestore().collection("push").document(uid).collection("ios").document(k).delete { _ in
            Task { @MainActor in einmal.los() }
        }
        Task { @MainActor in try? await Task.sleep(for: .seconds(2)); einmal.los() }
    }

    /// führt `fertig` genau einmal aus (Löschen bestätigt oder Zeit abgelaufen)
    private final class Einmal {
        private var aufgabe: (@MainActor @Sendable () -> Void)?
        init(_ a: @escaping @MainActor @Sendable () -> Void) { aufgabe = a }
        func los() { let a = aufgabe; aufgabe = nil; a?() }
    }

    /// Antippen einer Mitteilung (auch beim Kaltstart; die Seiten reagieren, sobald sie stehen)
    func oeffnen(go: String, cid: String) {
        let q = URLComponents(string: "https://x/" + go)?.queryItems ?? []
        let chat = cid.isEmpty ? (q.first { $0.name == "chat" }?.value ?? "") : cid
        if !chat.isEmpty {
            var t = Transaction()
            t.disablesAnimations = true
            withTransaction(t) { ChatHinweis.shared.offen = .init(id: chat) }
        } else {
            MitteilungenModell.shared.seiteOeffnen()
        }
    }
}

/// App-Delegate nur für Push (Kennung von Apple, Antippen, Vordergrund). Eingehängt in YovamoApp.
final class PushAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        // vor dem Ende des Starts setzen, sonst geht der Tipp auf eine Mitteilung beim Kaltstart verloren (Apple-Doku)
        UNUserNotificationCenter.current().delegate = self
        PushAntworten.anmelden()   // „Antworten“ an Chat-Mitteilungen (wie WhatsApp, Profil/PushAntworten.swift)
        #if DEBUG
        Self.testMitteilung()
        #endif
        return true
    }

    #if DEBUG
    /// Nur Oberflächentests (`PushAblaufTests`): `-testpush <go> <cid oder „-“>` zeigt nach 15 s eine örtliche Mitteilung mit denselben
    /// Angaben wie der Server. Antippen läuft bei iOS denselben Weg wie bei einer Push-Mitteilung.
    private static func testMitteilung() {
        let a = ProcessInfo.processInfo.arguments
        guard let i = a.firstIndex(of: "-testpush"), i + 2 < a.count else { return }
        let go = a[i + 1], cid = a[i + 2] == "-" ? "" : a[i + 2]
        Task.detached { await zeigen(go: go, cid: cid) }
    }

    nonisolated private static func zeigen(go: String, cid: String) async {
        let z = UNUserNotificationCenter.current()
        guard (try? await z.requestAuthorization(options: [.alert, .sound])) == true else { return }
        let c = UNMutableNotificationContent()
        c.title = "Testmitteilung"
        c.body = "Antippen"
        c.userInfo = cid.isEmpty ? ["go": go] : ["go": go, "cid": cid]
        try? await z.add(UNNotificationRequest(identifier: "test-" + UUID().uuidString, content: c,
                                               trigger: UNTimeIntervalNotificationTrigger(timeInterval: 15, repeats: false)))
    }
    #endif

    func application(_ application: UIApplication, didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data) {
        PushGeraet.shared.erhalten(deviceToken)
    }

    func application(_ application: UIApplication, didFailToRegisterForRemoteNotificationsWithError error: Error) {
        print("Push: Anmeldung bei Apple fehlgeschlagen –", error.localizedDescription)
    }

    // Swift-6-Absturzfalle (README): iOS ruft die Mitteilungs-Methoden nicht zwingend auf dem Haupt-Thread → nonisolated,
    // nur Texte herausziehen und auf dem MainActor weitermachen
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                            withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        let info = notification.request.content.userInfo
        let chat = (info["cid"] as? String).map { !$0.isEmpty } ?? false
        // Chat: eigener Hinweis oben in der App (mit Schnellantwort), sonst doppelt
        completionHandler(chat ? [] : [.banner, .list, .sound])
    }

    // Bewusst die Fassung MIT completionHandler, nicht `async`: Bei der async-Fassung meldet Swift das Ende auf irgendeinem
    // Hintergrund-Thread an iOS, UIKit verlangt dafür den Haupt-Thread („Call must be made on main thread“) und beendet die App
    // (Absturz beim Antippen einer Mitteilung, 25.12.2026, FALLEN 3). Deshalb hier `fertig` immer auf dem MainActor.
    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                            withCompletionHandler completionHandler: @escaping () -> Void) {
        let info = response.notification.request.content.userInfo
        let go = info["go"] as? String ?? ""
        let cid = info["cid"] as? String ?? ""
        let aktion = response.actionIdentifier
        let text = (response as? UNTextInputNotificationResponse)?.userText ?? ""
        Self.verarbeiten(aktion: aktion, go: go, cid: cid, text: text, fertig: Fertig(melden: completionHandler))
    }

    /// Rückmeldung an iOS; wird nur auf dem MainActor ausgelöst (siehe `verarbeiten`)
    nonisolated struct Fertig: @unchecked Sendable { let melden: () -> Void }

    nonisolated static func verarbeiten(aktion: String, go: String, cid: String, text: String, fertig: Fertig) {
        Task { @MainActor in
            if aktion == PushAntworten.antworten {
                // Antwort aus der Mitteilung (App bleibt im Hintergrund); iOS wartet, bis `fertig` gemeldet ist
                await PushAntworten.senden(cid: cid, text: text)
            } else if aktion == UNNotificationDefaultActionIdentifier {
                PushGeraet.shared.oeffnen(go: go, cid: cid)
            }
            fertig.melden()
        }
    }
}
