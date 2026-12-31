import Foundation
import FirebaseFirestore
import YovamoKern

/// Hört auf die Abstimmungs-Nachricht eines Platzhalters im Reisechat (`slotPvWatch`) und schreibt nach dem
/// Übernehmen die Systemzeile in den Reisechat (`rcSlotSys`); die Abstimmung beendet nur, wer sie gestartet hat.
@MainActor @Observable
final class PlatzhalterStimmen {
    private(set) var nachricht: [String: Any]?
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var schluessel = ""

    func hoeren(chat: String, nachricht m: String) {
        let k = chat + "/" + m
        guard k != schluessel else { return }
        stoppen()
        guard FirebaseStart.an, Kennung.gueltig(chat), Kennung.gueltig(m) else { return }
        schluessel = k
        horcher = Firestore.firestore().collection("chats").document(chat).collection("msgs").document(m)
            .addSnapshotListener { [weak self] d, _ in
                MainActor.assumeIsolated { self?.nachricht = d?.data() }
            }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        schluessel = ""
        nachricht = nil
    }

    func stand(_ alternativen: [String], gewaehlt: Bool) -> PlatzhalterAbstimmung? {
        PlatzhalterAbstimmung(nachricht: nachricht, alternativen: alternativen, gewaehlt: gewaehlt)
    }

    /// Systemzeile „„X“ für „Mittagessen“ übernommen“, eigene Abstimmung zugleich beenden (`poll.end`)
    static func uebernommen(chat: String, nachricht m: String, ich: String, vonMir: Bool, platzhalter: String, auswahl: String) async {
        guard !Beispielschutz.an else { return }
        guard !ich.isEmpty else { return }
        let at = Int64(Date().timeIntervalSince1970 * 1000)
        let n = PlatzhalterAbstimmung.uebernommenNotiz(ich: ich, platzhalter: platzhalter, auswahl: auswahl, at: at)
        let db = Firestore.firestore()
        let c = db.collection("chats").document(chat)
        let b = db.batch()
        b.setData(["at": at, "last": ["t": n.letzte, "from": ich, "at": at, "place": "", "ph": false]], forDocument: c, merge: true)
        b.setData(n.nachricht, forDocument: c.collection("msgs").document())
        if vonMir { b.updateData(["poll.end": true], forDocument: c.collection("msgs").document(m)) }
        try? await b.commit()
    }
}
