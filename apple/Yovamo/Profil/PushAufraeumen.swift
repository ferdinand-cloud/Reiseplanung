import SwiftUI
import UserNotifications

// Zuständig: Thread „Push-Mitteilungen in der iPhone-App bauen“ (25.12.2026, Zweig iphone/push-aufraeumen).
// Wie WhatsApp (Ferdinand 25.12.2026 „Bau das nach wie es bei WhatsApp ist“): Wird ein Chat gelesen – auch ohne die
// Mitteilung anzutippen, auch in der Web-App auf einem anderen Gerät –, verschwinden seine Mitteilungen aus der
// Mitteilungszentrale. Mitteilungen ungelesener Chats bleiben stehen. Die Zahl am App-Symbol = ungelesene Chats ohne
// stumme und archivierte (wie Web chBadge/pushAppBadge; der Server schickt sie bei Chat-Push mit, aps.badge).
// Läuft, sobald sich Chats oder Lesestellen ändern (ChatModell.zahlNeu) und wenn die App nach vorn kommt.

enum PushAufraeumen {
    private static var geplant: Task<Void, Never>?

    /// gebündelt (Chats ändern sich oft kurz hintereinander, z. B. „schreibt …“)
    static func bald() {
        geplant?.cancel()
        geplant = Task {
            try? await Task.sleep(for: .milliseconds(600))
            guard !Task.isCancelled else { return }
            await jetzt()
        }
    }

    static func jetzt() async {
        guard FirebaseStart.an else { return }
        let m = ChatModell.shared
        // erst mit geladener Chatliste und Lesestellen: sonst verschwände zu viel bzw. zählte kurz jeder Chat als ungelesen
        guard !m.laedt, m.gelesenDa, !m.ich.isEmpty else { return }
        let l = m.liste
        let zahl = (l.fixiert + l.haupt).filter { m.ungelesen($0) && !m.stumm($0) }.count
        try? await UNUserNotificationCenter.current().setBadgeCount(zahl)
        let gezeigt = await Self.gezeigt()
        // nur Chats, die die App kennt und die gelesen sind; unbekannte (noch nicht geladen) bleiben stehen
        let weg = gezeigt.filter { e in m.chat(e.cid).map { !m.ungelesen($0) } ?? false }.map(\.id)
        if !weg.isEmpty { UNUserNotificationCenter.current().removeDeliveredNotifications(withIdentifiers: weg) }
    }

    /// Beim Abmelden: Zahl am App-Symbol und Mitteilungen des alten Kontos weg
    static func abgemeldet() {
        geplant?.cancel()
        UNUserNotificationCenter.current().removeAllDeliveredNotifications()
        Task { try? await UNUserNotificationCenter.current().setBadgeCount(0) }
    }

    struct Gezeigt: Sendable { let id: String; let cid: String }

    // außerhalb des MainActor (Swift-6-Absturzfalle, README): iOS antwortet im Hintergrund
    nonisolated private static func gezeigt() async -> [Gezeigt] {
        await UNUserNotificationCenter.current().deliveredNotifications().compactMap { n in
            let cid = n.request.content.userInfo["cid"] as? String ?? ""
            return cid.isEmpty ? nil : Gezeigt(id: n.request.identifier, cid: cid)
        }
    }
}
