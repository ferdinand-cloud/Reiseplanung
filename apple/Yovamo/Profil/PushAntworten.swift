import SwiftUI
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Push-Mitteilungen in der iPhone-App bauen“ (25.12.2026, Zweig iphone/push-aufraeumen).
// Antworten direkt aus der Mitteilung wie WhatsApp (Ferdinand 25.12.2026): Mitteilung lange drücken oder nach unten
// ziehen → „Antworten“ → Textfeld über der Tastatur → Senden. Die App öffnet sich nicht (iOS startet sie kurz im
// Hintergrund). Danach gilt der Chat als gelesen, seine Mitteilungen verschwinden. Scheitert das Senden, kommt eine
// Mitteilung „Nicht gesendet“ (Tipp öffnet den Chat).
// Der Server setzt bei Chat-Push aps.category = "CHAT" (functions/lib/apns-logik.js).

enum PushAntworten {
    nonisolated static let kategorie = "CHAT"
    nonisolated static let antworten = "ANTWORT"

    /// beim Start registrieren (vor dem Ende von didFinishLaunching)
    static func anmelden() {
        let a = UNTextInputNotificationAction(identifier: antworten, title: "Antworten", options: [],
                                              textInputButtonTitle: "Senden", textInputPlaceholder: "Nachricht")
        let k = UNNotificationCategory(identifier: kategorie, actions: [a], intentIdentifiers: [],
                                       hiddenPreviewsBodyPlaceholder: "Neue Nachricht", options: [])
        UNUserNotificationCenter.current().setNotificationCategories([k])
    }

    /// Antwort aus der Mitteilung senden – wie ChatHinweis/GespraechModell.senden (Chat-Dokument + Nachricht in einem
    /// Schritt), ohne geladene Chatliste: der Chat besteht schon (sonst gäbe es keine Mitteilung), Mitglieder bleiben.
    static func senden(cid: String, text: String) async {
        let t = ChatSenden.bereinigt(text)
        guard !cid.isEmpty, !t.isEmpty, FirebaseStart.an else { return }   // FirebaseStart.an schließt die Beispielreise aus
        // iOS lässt die App im Hintergrund nur kurz laufen: Zeit erbitten, bis Firestore bestätigt hat
        let zeit = Hintergrundzeit()
        defer { zeit.ende() }
        guard let ich = await angemeldet() else { await fehler(cid: cid, grund: "Nicht angemeldet."); return }
        if Wortfilter.anstoessig(t) {
            entwurfMerken(cid: cid, text: t, ich: ich)
            await fehler(cid: cid, grund: Wortfilter.hinweis)
            return
        }
        let db = Firestore.firestore()
        let at = ChatLogik.jetztMs()
        let b = db.batch()
        b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: "", partner: "", partnerName: "", at: at, letzteText: t),
                  forDocument: db.collection("chats").document(cid), merge: true)
        b.setData(ChatSenden.textNachricht(von: ich, text: t, at: at, antwortAuf: nil),
                  forDocument: db.collection("chats").document(cid).collection("msgs").document())
        do {
            try await b.commit()
        } catch {
            // der getippte Text darf nicht verloren gehen (Nachtprüfung 25.12.2026)
            let da = entwurfMerken(cid: cid, text: t, ich: ich)
            await fehler(cid: cid, grund: da ? "Dein Text steht als Entwurf im Chat." : "Bitte im Chat erneut versuchen.")
            return
        }
        // Antworten heißt gelesen (WhatsApp): eigene Lesestelle setzen, dann räumt PushAufraeumen den Chat weg
        try? await db.collection("chread").document(ich).setData(["m": [cid: at]], merge: true)
        // geteilte Lesestelle mitziehen: der Chat gilt danach als gelesen, beim Öffnen schriebe sie niemand mehr und die andere
        // Person behielte graue Haken (Nachtprüfung 25.12.2026). merge: die Lesezeiten `h` bleiben stehen
        try? await db.collection("chats").document(cid).collection("rd").document(ich).setData(["r": at], merge: true)
        await entfernen(cid: cid)
    }

    /// nicht gesendete Antwort als Entwurf in den Chat legen, außer dort steht schon einer
    @discardableResult
    private static func entwurfMerken(cid: String, text: String, ich: String) -> Bool {
        let alle = ChatEntwurf.alle(ich: ich)
        guard (alle[cid]?.t ?? "").isEmpty, ChatModell.shared.offenerChat != cid else { return false }
        let m = ChatModell.shared
        if m.ich == ich { m.entwurf(cid, text: text, antwort: alle[cid]?.re) }
        else if let neu = ChatEntwurf.mit(alle, cid: cid, text: text, antwort: alle[cid]?.re) { ChatEntwurf.speichern(neu, ich: ich) }
        return true
    }

    /// angemeldete Person; beim Start im Hintergrund stellt Firebase die Anmeldung erst kurz danach her
    private static func angemeldet() async -> String? {
        if let u = Auth.auth().currentUser?.uid { return u }
        for _ in 0..<25 {
            try? await Task.sleep(for: .milliseconds(200))
            if let u = Auth.auth().currentUser?.uid { return u }
        }
        return nil
    }

    /// alle gezeigten Mitteilungen dieses Chats weg (die eigene Antwort ist die neueste Nachricht)
    private static func entfernen(cid: String) async {
        let ids = await gezeigt(cid: cid)
        if !ids.isEmpty { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: ids) }
    }

    nonisolated private static func gezeigt(cid: String) async -> [String] {
        await UNUserNotificationCenter.current().deliveredNotifications()
            .filter { ($0.request.content.userInfo["cid"] as? String) == cid }
            .map(\.request.identifier)
    }

    private static func fehler(cid: String, grund: String) async {
        let c = UNMutableNotificationContent()
        c.title = "Nachricht nicht gesendet"
        c.body = grund
        c.userInfo = ["cid": cid, "go": "?chat=" + cid]
        c.threadIdentifier = "chat-" + cid
        let r = UNNotificationRequest(identifier: "nicht-gesendet-" + cid, content: c, trigger: nil)
        try? await UNUserNotificationCenter.current().add(r)
    }
}

/// Hintergrundzeit von iOS (beginBackgroundTask), genau einmal beendet
private final class Hintergrundzeit {
    private var id = UIBackgroundTaskIdentifier.invalid
    init() { id = UIApplication.shared.beginBackgroundTask(withName: "Antwort") { [weak self] in self?.ende() } }
    func ende() {
        guard id != .invalid else { return }
        UIApplication.shared.endBackgroundTask(id)
        id = .invalid
    }
}
