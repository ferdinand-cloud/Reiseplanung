import Foundation
import Observation
import YovamoKern

/// Bestand für die Nachrichtensuche der Übersicht: alle Nachrichten aller Chats, die auf dem iPhone liegen (`ChatAblage`), nicht
/// nur die in dieser Sitzung geöffneten Chats (Ferdinand 25.12.2026: „immer alles“). Nur Text, Zeit und Absender, keine Bilder.
@Observable
final class ChatSuchBestand {
    static let shared = ChatSuchBestand()
    private(set) var eintraege: [ChatSuchText.Eintrag] = []
    @ObservationIgnored private var laeuft = false

    func leeren() { eintraege = [] }

    func laden(modell: ChatModell) async {
        guard !laeuft else { return }
        laeuft = true
        defer { laeuft = false }
        let ich = modell.ich
        let geladen = modell.geladen
        // zuerst, was schon im Speicher liegt (sofort da), dann der ganze Bestand vom Gerät
        if eintraege.isEmpty {
            eintraege = geladen.flatMap { cid, l in l.compactMap { ChatSuchText.Eintrag($0, cid: cid) } }
        }
        guard FirebaseStart.an, !Beispielschutz.an else { return }
        await vomGeraet(modell)
        guard modell.ich == ich else { eintraege = []; return }
        // fehlt noch etwas auf dem Gerät, holen und die Treffer ergänzen
        if await ChatAbgleich.shared.alleNachrichten() {
            guard modell.ich == ich else { eintraege = []; return }
            await vomGeraet(modell)
        }
    }

    private func vomGeraet(_ modell: ChatModell) async {
        let geladen = modell.geladen, cids = modell.chats.map(\.id)
        let neu = await Task.detached(priority: .userInitiated) {
            cids.flatMap { cid -> [ChatSuchText.Eintrag] in
                var je: [String: ChatSuchText.Eintrag] = [:]
                for (id, f) in ChatAblage.lesen(cid) { je[id] = ChatSuchText.Eintrag(ChatNachricht(id: id, felder: f), cid: cid) }
                // im Speicher steht der neuere Stand (z. B. gerade gelöscht)
                for m in geladen[cid] ?? [] { je[m.id] = ChatSuchText.Eintrag(m, cid: cid) }
                return Array(je.values)
            }
        }.value
        if neu != eintraege { eintraege = neu }
    }
}
