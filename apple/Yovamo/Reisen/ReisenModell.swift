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
    /// Gelesene Reisen je Dokument: bei jeder Änderung nur geänderte Reisen neu lesen. Vorher wurde bei jeder
    /// Änderung irgendeiner Reise der ganze Reise-Text aller Reisen auf dem Haupt-Thread neu entpackt
    /// (Apple: keine teure Arbeit auf dem Haupt-Thread, Ergebnisse zwischenspeichern).
    @ObservationIgnored private var gelesen: [String: ReiseKopf] = [:]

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
                    guard let schnappschuss else { return }
                    for a in schnappschuss.documentChanges {
                        let id = a.document.documentID
                        if a.type == .removed { self.gelesen[id] = nil } else { self.gelesen[id] = ReiseKopf(id: id, felder: a.document.data()) }
                    }
                    let alle = schnappschuss.documents.compactMap { self.gelesen[$0.documentID] }
                    let reisen = ReiseKopf.sortiert(ReiseKopf.sichtbar(alle), heute: heuteSchluessel())
                    let geloeschte = alle.filter { $0.archiviert && !$0.geloescht && !$0.istZiel && $0.besitzer == uid }
                        .sorted { ($0.geaendert ?? .distantPast) > ($1.geaendert ?? .distantPast) }
                    // nur bei echter Änderung setzen: sonst zeichnen Karte, Leiste und alle Seiten mit Reisen neu
                    if reisen != self.reisen { self.reisen = reisen }
                    if geloeschte != self.geloeschte { self.geloeschte = geloeschte }
                }
            }
    }

    /// Vorschau ohne Firebase (Bildvergleich, apple/Yovamo/Vorschau): feste Reisen
    func vorschau(_ r: [ReiseKopf]) { reisen = r; laedt = false; fehler = nil }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        gelesen = [:]
    }
}
