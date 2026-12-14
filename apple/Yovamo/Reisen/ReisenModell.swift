import Foundation
import Observation
import FirebaseFirestore
import YovamoKern

/// Live-Liste der eigenen Reisen: `trips` mit `members` enthält die eigene uid
/// (gleiche Abfrage wie `myTrips()` in der Web-App). Nur lesen.
@Observable
final class ReisenModell {
    private(set) var reisen: [ReiseKopf] = []
    /// Gelöschte (archivierte) eigene Reisen – „Gelöschte Reisen“ (Web Reisen-Seite › Archiv, `triprestore`)
    private(set) var geloeschte: [ReiseKopf] = []
    private(set) var laedt = true
    private(set) var fehler: String?

    @ObservationIgnored private var horcher: ListenerRegistration?

    func starten(uid: String) {
        stoppen()
        laedt = true
        horcher = Firestore.firestore().collection("trips")
            .whereField("members", arrayContains: uid)
            .addSnapshotListener { [weak self] schnappschuss, fehler in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.laedt = false
                    if let fehler {
                        self.fehler = "Reisen konnten nicht geladen werden (\((fehler as NSError).code))."
                        return
                    }
                    self.fehler = nil
                    let alle = schnappschuss?.documents.map { ReiseKopf(id: $0.documentID, felder: $0.data()) } ?? []
                    self.reisen = ReiseKopf.sortiert(ReiseKopf.sichtbar(alle), heute: heuteSchluessel())
                    self.geloeschte = alle.filter { $0.archiviert && !$0.geloescht && !$0.istZiel && $0.besitzer == uid }
                        .sorted { ($0.geaendert ?? .distantPast) > ($1.geaendert ?? .distantPast) }
                }
            }
    }

    /// Vorschau ohne Firebase (Bildvergleich, apple/Yovamo/Vorschau): feste Reisen
    func vorschau(_ r: [ReiseKopf]) { reisen = r; laedt = false; fehler = nil }

    func stoppen() {
        horcher?.remove()
        horcher = nil
    }
}
