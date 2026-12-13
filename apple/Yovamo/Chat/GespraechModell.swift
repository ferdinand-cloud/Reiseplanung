import Foundation
import Observation
import FirebaseFirestore
import YovamoKern

/// Ein offener Chat: die letzten 100 Nachrichten live (`chQ`), ältere beim Hochscrollen (`chOlder`),
/// dazu die gelesenen Stellen der anderen (`rdOthersWatch`), nur wenn ich selbst Lesebestätigungen an habe.
/// Die Regeln geben fremde Stellen nur frei, wenn beide an haben; verweigert = -1.
@Observable
final class GespraechModell {
    let cid: String
    private(set) var nachrichten: [ChatNachricht] = []
    private(set) var laedt = true
    private(set) var fehler: String?
    private(set) var aeltereMoeglich = true
    private(set) var laedtAeltere = false
    private(set) var gelesenVon: [String: Int64] = [:]

    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var rdHorcher: [String: ListenerRegistration] = [:]

    init(cid: String) { self.cid = cid }

    private var msgs: CollectionReference {
        Firestore.firestore().collection("chats").document(cid).collection("msgs")
    }

    func starten() {
        guard horcher == nil else { return }
        horcher = msgs.order(by: "at").limit(toLast: ChatLogik.seite).addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.laedt = false
                if let f {
                    self.fehler = "Nachrichten konnten nicht geladen werden (\((f as NSError).code))."
                    return
                }
                self.fehler = nil
                let neu = (s?.documents ?? []).map { ChatNachricht(id: $0.documentID, felder: $0.data()) }
                if neu.count < ChatLogik.seite { self.aeltereMoeglich = false }
                self.nachrichten = ChatLogik.zusammenfuehren(alt: self.nachrichten, neu: neu)
            }
        }
    }

    /// Ältere Nachrichten vor der ersten geladenen
    func aeltereLaden() async {
        guard aeltereMoeglich, !laedtAeltere, let erste = nachrichten.first else { return }
        laedtAeltere = true
        defer { laedtAeltere = false }
        do {
            let s = try await msgs.order(by: "at").end(before: [erste.at]).limit(toLast: ChatLogik.seite).getDocuments()
            let alt = s.documents.map { ChatNachricht(id: $0.documentID, felder: $0.data()) }
            if alt.count < ChatLogik.seite { aeltereMoeglich = false }
            let ids = Set(nachrichten.map(\.id))
            let dazu = alt.filter { !ids.contains($0.id) }
            if !dazu.isEmpty { nachrichten = dazu + nachrichten }
        } catch {
            // nächster Versuch beim nächsten Hochscrollen
        }
    }

    /// Gelesene Stellen der anderen beobachten (nur bei eigenen Lesebestätigungen an)
    func lesestellen(mitglieder: [String], ich: String, an: Bool) {
        let gewollt = an ? Set(mitglieder.filter { $0 != ich }) : []
        for (u, h) in rdHorcher where !gewollt.contains(u) {
            h.remove()
            rdHorcher[u] = nil
            gelesenVon[u] = nil
        }
        let rd = Firestore.firestore().collection("chats").document(cid).collection("rd")
        for u in gewollt where rdHorcher[u] == nil {
            rdHorcher[u] = rd.document(u).addSnapshotListener { [weak self] d, f in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if f != nil { self.gelesenVon[u] = -1; return }
                    self.gelesenVon[u] = ChatModell.ms(d?.data()?["r"])
                }
            }
        }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        rdHorcher.values.forEach { $0.remove() }
        rdHorcher = [:]
    }

    func nachricht(_ id: String) -> ChatNachricht? { nachrichten.first { $0.id == id } }
}
