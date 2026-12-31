import Foundation
import SwiftUI
import os
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Seiten der iPhone-App beim ersten Öffnen schneller“ (apple/ZUSTAENDIGKEIT.md, Ordner Leistung/).
// Ursache (Fehlerprotokoll 16.12.2026): Apples TabView baut einen Reiter erst beim ersten Antippen. Erst dann starteten
// die Chats ihre Firestore-Abfragen, Profilbilder wurden auf dem Haupt-Thread entpackt, und der Verlauf eines nie
// geöffneten Chats kam erst nach einer Server-Runde. Hier wird das nach dem Start im Hintergrund vorgezogen.

/// Lädt nach dem Start leise vor, was beim ersten Öffnen einer Seite sonst erst geholt würde:
/// Chat-Übersicht (auch für die Zahl am Reiter), Freunde, Entdecken und die Verläufe der neuesten Chats.
@MainActor
enum Vorladen {
    static let log = Logger(subsystem: "com.yovamo.app", category: "Leistung")
    /// Zeitpunkt des Starts, für die Messpunkte (Konsole am Mac, Kategorie „Leistung“)
    static let start = Date()

    /// Höchstens so viele Chats (neueste zuerst) werden vorgeladen
    static let chatZahl = 8
    @MainActor private static var gestartet: String?

    /// Einmal je Konto nach dem Start: erst kurz warten (Karte und Reisen haben Vorrang), dann die anderen Reiter füllen.
    static func starten(uid: String) async {
        guard FirebaseStart.an, gestartet != uid else { return }
        gestartet = uid
        // Abfragen aus dem Zwischenspeicher bei großem Speicher schneller (Firestore legt Indizes selbst an)
        Firestore.firestore().persistentCacheIndexManager?.enableIndexAutoCreation()
        try? await Task.sleep(for: .milliseconds(1200))
        messpunkt("Vorladen beginnt")
        ChatModell.shared.starten(uid: uid)
        Sicherheit.shared.starten(uid: uid)
        FreundeModell.shared.starten(uid: uid)
        try? await Task.sleep(for: .milliseconds(1500))
        EntdeckenModell.shared.starten(ich: uid)
    }

    /// Abgemeldet: nach dem nächsten Anmelden wieder vorladen, auch mit demselben Konto
    static func zuruecksetzen() {
        gestartet = nil
        vorgeladen = [:]
    }

    /// Messpunkt mit Zeit seit dem Start (in Xcode-Konsole/Console.app sichtbar, für Ferdinand unsichtbar)
    static func messpunkt(_ was: String) {
        let ms = Int(Date().timeIntervalSince(start) * 1000)
        log.info("\(was, privacy: .public) · \(ms) ms nach Start")
    }

    // MARK: Chat-Verläufe

    /// zuletzt vorgeladener Stand je Chat (Zeitpunkt der letzten Nachricht) – nichts doppelt holen
    @MainActor private static var vorgeladen: [String: Int64] = [:]
    @MainActor private static var laeuft = false

    /// Verläufe der neuesten Chats in den Zwischenspeicher holen, sobald sich dort etwas Neues tut.
    /// Lesekosten klein halten: liegt der Verlauf schon auf dem Gerät, werden nur die Nachrichten nach der letzten
    /// gespeicherten geholt; nur ein nie geöffneter Chat liest einmal die letzte Seite (wie beim Öffnen ohnehin).
    static func chatVerlaeufe(_ modell: ChatModell) async {
        guard FirebaseStart.an, !laeuft else { return }
        let l = modell.liste
        let kandidaten = (l.fixiert + l.haupt)
            .filter { ($0.letzte?.at ?? 0) > (vorgeladen[$0.id] ?? 0) }
            .sorted { ($0.letzte?.at ?? 0) > ($1.letzte?.at ?? 0) }
            .prefix(chatZahl)
        guard !kandidaten.isEmpty else { return }
        laeuft = true
        defer { laeuft = false }
        for c in kandidaten {
            let at = c.letzte?.at ?? 0
            if await verlauf(c.id, bis: at, modell: modell) { vorgeladen[c.id] = at }
        }
        messpunkt("Chat-Verläufe vorgeladen (\(kandidaten.count))")
    }

    /// Ein Chat: Zwischenspeicher prüfen, fehlendes holen, Ergebnis als geladenen Verlauf ablegen (öffnet dann sofort)
    private static func verlauf(_ cid: String, bis at: Int64, modell: ChatModell) async -> Bool {
        let msgs = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        // dieselbe Abfrage wie GespraechModell.starten → der Horcher findet sie beim Öffnen im Zwischenspeicher
        let seite = msgs.order(by: "at").limit(toLast: ChatLogik.seite)
        var lokal = (try? await seite.getDocuments(source: .cache))?.documents ?? []
        let letzteLokal = lokal.last.map { ChatModell.ms($0.data()["at"]) } ?? 0
        if letzteLokal < at {
            do {
                if lokal.isEmpty {
                    _ = try await seite.getDocuments(source: .server)
                } else {
                    _ = try await msgs.whereField("at", isGreaterThan: letzteLokal).order(by: "at")
                        .limit(toLast: ChatLogik.seite).getDocuments(source: .server)
                }
            } catch {
                return false
            }
            lokal = (try? await seite.getDocuments(source: .cache))?.documents ?? []
        }
        guard !lokal.isEmpty else { return true }
        let nachrichten = lokal.map { ChatNachricht(id: $0.documentID, felder: $0.data()) }
        // ein offener Chat hält seinen eigenen, aktuelleren Stand
        if modell.offenerChat != cid { modell.geladen[cid] = nachrichten }
        // Vorschaubilder der letzten Nachrichten schon entpacken (sonst beim ersten Zeichnen auf dem Haupt-Thread)
        await ChatBilder.shared.vorbereiten(nachrichten.suffix(30).flatMap(bildQuellen))
        return true
    }

    /// Alle Vorschaubilder (data-URL) einer Nachricht
    nonisolated static func bildQuellen(_ m: ChatNachricht) -> [String] {
        var q = m.album.map(\.vorschau)
        if let b = m.bild { q.append(b) }
        if let s = m.story?.vorschau { q.append(s) }
        if let o = m.ort?.vorschau { q.append(o) }
        if let f = m.foto?.vorschau { q.append(f) }
        if let r = m.reise?.vorschau { q.append(r) }
        return q.filter { !$0.isEmpty }
    }
}

extension View {
    /// Vorladen nach dem Start und Chat-Verläufe aktuell halten (eingehängt in Hauptseiten)
    func vorladen(uid: String) -> some View { modifier(VorladenSchicht(uid: uid)) }
}

private struct VorladenSchicht: ViewModifier {
    let uid: String

    func body(content: Content) -> some View {
        // Schlüssel: neueste Nachricht je Chat – ändert er sich, kurz warten (mehrere Änderungen bündeln), dann vorladen
        let stand = ChatModell.shared.chats.reduce(Int64(0)) { max($0, $1.letzte?.at ?? 0) }
        content
            .task(id: uid) { await Vorladen.starten(uid: uid) }
            .task(id: stand) {
                guard stand > 0 else { return }
                try? await Task.sleep(for: .seconds(2))
                guard !Task.isCancelled else { return }
                await Vorladen.chatVerlaeufe(.shared)
            }
    }
}
