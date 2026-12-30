import SwiftUI
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

/// „Gelöschte Reisen“ (Web Reisen-Seite › Archiv): eigene gelöschte Reisen mit „Wiederherstellen“ und
/// „Endgültig löschen“ (rot, Rückfrage; Ferdinand hat es am 14.12.2026 freigegeben). Seite von rechts (Zurück oben links, kein ×).
struct GeloeschteReisenSeite: View {
    let uid: String
    let reisen: ReisenModell

    var body: some View {
        List { GeloeschteReisenAbschnitt(uid: uid, reisen: reisen) }
            .listStyle(.insetGrouped)
            .navigationTitle("Gelöschte Reisen")
            .navigationBarTitleDisplayMode(.inline)
    }
}

/// Inhalt „Gelöschte Reisen“ – auch Reiter „Archiv“ der Seite „Reisen“
struct GeloeschteReisenAbschnitt: View {
    let uid: String
    let reisen: ReisenModell
    @State private var arbeitet: String?
    @State private var meldung: String?
    @State private var loeschen: ReiseKopf?

    var body: some View {
        Group {
            if reisen.geloeschte.isEmpty {
                Section {
                    Text("Keine gelöschten Reisen. Gelöschte Reisen landen hier und können wiederhergestellt werden.")
                        .font(.subheadline).foregroundStyle(Farbe.leise)
                }
            } else {
                Section {
                    ForEach(reisen.geloeschte) { r in
                        VStack(alignment: .leading, spacing: 10) {
                            ReiseZeile(reise: r, uid: uid)
                            if arbeitet == r.id {
                                ProgressView().frame(maxWidth: .infinity)
                            } else {
                                HStack(spacing: 10) {
                                    Button("Wiederherstellen") { wiederherstellen(r) }
                                        .buttonStyle(.bordered)
                                    Button("Endgültig löschen", role: .destructive) { loeschen = r }
                                        .buttonStyle(.bordered)
                                        .tint(Farbe.loeschen)
                                }
                                .font(.system(size: 14.5, weight: .semibold))
                                .buttonBorderShape(.capsule)
                                .disabled(arbeitet != nil)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                } footer: {
                    Text("Wiederhergestellte Reisen erscheinen wieder in deiner Reiseliste – bei gemeinsamen Reisen auch für alle Mitreisenden.")
                }
            }
        }
        .speicherMeldung($meldung)
        .confirmationDialog(loeschen.map { "„\($0.name.isEmpty ? "Reise" : $0.name)“ endgültig löschen?" } ?? "Endgültig löschen?",
                            isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                            titleVisibility: .visible, presenting: loeschen) { r in
            Button("Endgültig löschen", role: .destructive) { endgueltigLoeschen(r) }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in
            Text("Die Reise wird mit allen Orten, Notizen und Fotos dauerhaft entfernt – auch für alle Mitreisenden. Das kann nicht rückgängig gemacht werden.")
        }
    }

    /// Wie Web `trippurge` + Sync-Löschen (04-konto-freunde.js): nur Besitzer, nur gelöschte (archivierte) Reisen.
    /// Reise-Dokument `{json:"", deleted:true, updatedAt}` (Vertrag DATENMODELL „Löschen“), `priv/data` löschen,
    /// danach Unter-Sammlungen wie `tripPurgeSubs`: Fotos (Storage-Datei zuerst), Kommentare, private Kommentare, Standorte, share – je 50 bis leer.
    private func endgueltigLoeschen(_ r: ReiseKopf) {
        guard FirebaseStart.an, r.besitzer == uid, r.archiviert, !r.geloescht else { return }
        arbeitet = r.id
        Task {
            let db = Firestore.firestore()
            let ref = db.collection("trips").document(r.id)
            do {
                try await ref.setData(["json": "", "deleted": true, "updatedAt": Int64(Date().timeIntervalSince1970 * 1000)], merge: true)
            } catch {
                meldung = "Die Reise konnte nicht gelöscht werden."
                arbeitet = nil
                return
            }
            try? await ref.collection("priv").document("data").delete()
            for c in ["photos", "comments", "pcomments", "loc", "share"] {
                await Self.leeren(ref.collection(c), reise: r.id, fotos: c == "photos")
            }
            arbeitet = nil
        }
    }

    private static func leeren(_ c: CollectionReference, reise: String, fotos: Bool) async {
        guard !Beispielschutz.an else { return }
        for _ in 0..<200 {
            guard let qs = try? await c.limit(to: 50).getDocuments(), !qs.documents.isEmpty else { return }
            var fehler = false
            for d in qs.documents {
                if fotos, d.data()["st"] != nil {
                    do { try await Storage.storage().reference(withPath: "trips/\(reise)/fotos/\(d.documentID)").delete() }
                    catch let e as NSError where e.domain == StorageErrorDomain && e.code == StorageErrorCode.objectNotFound.rawValue {}
                    catch { fehler = true; continue }
                }
                do { try await d.reference.delete() } catch { fehler = true }
            }
            if fehler || qs.documents.count < 50 { return }
        }
    }

    /// Wie Web `triprestore`: `arch` entfernen, über den Schreibweg der Reise (nur priv/data)
    private func wiederherstellen(_ r: ReiseKopf) {
        guard FirebaseStart.an else { return }
        arbeitet = r.id
        let modell = ReiseModell()
        modell.starten(id: r.id, uid: uid, beobachter: false)
        Task {
            for _ in 0..<50 where modell.reise == nil { try? await Task.sleep(for: .milliseconds(100)) }
            if modell.reise == nil {
                meldung = "Reise konnte nicht geladen werden."
            } else {
                // Erfolg: die Reise verschwindet aus dieser Liste und steht wieder in der Reiseliste
                meldung = await modell.aendern(.wiederherstellen)
            }
            modell.stoppen()
            arbeitet = nil
        }
    }
}
