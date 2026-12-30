import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

/// Gemeinsame Sicherheits-Stelle (Store-Pflicht Apple 1.2, docs/STORE.md): Melden, Blockieren, Wortfilter.
/// Genutzt von Chat, Profil, Entdecken, Stories, Kommentaren. Gleiches Verhalten wie die Web-App
/// (`src/teile/09n-melden.js`, `09f-kontakt.js`).
///
/// `blockiert` enthält nur, wen ICH blockiert habe (`blocks` mit `by == ich`): Wer mich blockiert hat,
/// darf die App nach den Regeln nicht lesen – das setzt der Server durch (kein Profil, kein Chat).
@Observable
final class Sicherheit {
    static let shared = Sicherheit()

    /// Schreiben (Meldung/Blockierung anlegen): reports + blocks + beide follows löschen wie die Web-App.
    static let schreibenFreigegeben = true  // Freigabe Ferdinand 13.12.2026 13:32 („Ja, wie die Web-App“)

    private(set) var blockiert: Set<String> = []
    private(set) var liste: [(uid: String, name: String, at: Int64)] = []
    private(set) var geladen = false
    private(set) var ich = ""
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var gemeldet: Set<String> = Set(UserDefaults.standard.stringArray(forKey: "yv-gemeldet") ?? [])

    private var db: FirebaseFirestore.Firestore { Firestore.firestore() }

    /// Mehrfach aufrufbar (jeder Bereich darf es beim Erscheinen aufrufen).
    func starten(uid: String) {
        guard FirebaseStart.an, !uid.isEmpty, uid != ich || horcher == nil else { return }
        horcher?.remove()
        ich = uid
        horcher = db.collection("blocks").whereField("by", isEqualTo: uid).addSnapshotListener { [weak self] s, _ in
            MainActor.assumeIsolated {
                guard let self, let s else { return }
                let l = s.documents.compactMap { d -> (String, String, Int64)? in
                    guard let to = d.data()["to"] as? String else { return nil }
                    return (to, d.data()["name"] as? String ?? "", (d.data()["at"] as? NSNumber)?.int64Value ?? 0)
                }.sorted { $0.2 > $1.2 }
                self.liste = l.map { (uid: $0.0, name: $0.1, at: $0.2) }
                self.blockiert = Set(l.map(\.0))
                self.geladen = true
            }
        }
    }

    func stoppen() { horcher?.remove(); horcher = nil; ich = ""; blockiert = []; liste = []; geladen = false }

    func istBlockiert(_ uid: String?) -> Bool { guard let uid else { return false }; return blockiert.contains(uid) }
    func schonGemeldet(_ m: Meldung) -> Bool { gemeldet.contains(m.ziel) }

    func melden(_ m: Meldung, grund: Int) async throws {
        try Beispielschutz.pruefen()
        guard Self.schreibenFreigegeben else { throw Fehler.nichtFreigegeben }
        guard !ich.isEmpty else { throw Fehler.nichtAngemeldet }
        let at = Int64(Date().timeIntervalSince1970 * 1000)
        try await db.collection("reports").document(m.dokId(ich: ich)).setData(m.felder(ich: ich, grund: grund, at: at))
        gemeldet.insert(m.ziel)
        UserDefaults.standard.set(Array(gemeldet), forKey: "yv-gemeldet")
    }

    /// Wie blkSet: Blockierung anlegen und beide Folgen-Einträge löschen (eine Freundschaft endet).
    func blockieren(_ uid: String, name: String) async throws {
        try Beispielschutz.pruefen()
        guard Self.schreibenFreigegeben else { throw Fehler.nichtFreigegeben }
        guard !ich.isEmpty, !uid.isEmpty, uid != ich else { throw Fehler.nichtAngemeldet }
        let b = db.batch()
        b.setData(Blockieren.felder(ich: ich, person: uid, name: name, at: Int64(Date().timeIntervalSince1970 * 1000)),
                  forDocument: db.collection("blocks").document(Blockieren.dokId(ich: ich, person: uid)))
        for f in Blockieren.folgen(ich: ich, person: uid) { b.deleteDocument(db.collection("follows").document(f)) }
        try await b.commit()
        blockiert.insert(uid)
    }

    func freigeben(_ uid: String) async throws {
        try Beispielschutz.pruefen()
        guard Self.schreibenFreigegeben else { throw Fehler.nichtFreigegeben }
        try await db.collection("blocks").document(Blockieren.dokId(ich: ich, person: uid)).delete()
        blockiert.remove(uid)
    }

    enum Fehler: LocalizedError {
        case nichtFreigegeben, nichtAngemeldet
        var errorDescription: String? {
            switch self {
            case .nichtFreigegeben: "Melden und Blockieren gehen in der iPhone-App noch nicht – bitte vorerst in der Web-App."
            case .nichtAngemeldet: "Bitte erst anmelden."
            }
        }
    }

    static func text(_ e: Error) -> String {
        if let f = e as? Fehler { return f.errorDescription ?? "" }
        if (e as NSError).domain == FirestoreErrorDomain && (e as NSError).code == FirestoreErrorCode.Code.permissionDenied.rawValue {
            return "Nicht möglich (schon gemeldet oder Regeln noch nicht veröffentlicht)."
        }
        return "Hat nicht geklappt. Bitte später noch einmal."
    }
}

/// Zu blockierende Person (für `.blockierenFrage`).
nonisolated struct BlockZiel: Identifiable, Equatable { let uid: String; let name: String; var id: String { uid } }

extension View {
    /// Melde-Ablauf wie repOpen/repGo: Gründe wählen → senden → „Auch blockieren?“ (bei Person, nicht schon blockiert).
    /// Setzt man `meldung`, öffnet sich der Ablauf.
    func meldenAblauf(_ meldung: Binding<Meldung?>) -> some View { modifier(MeldenAblauf(meldung: meldung)) }
    /// Bestätigung „… blockieren?“ wie blkSet (mit Rückfrage).
    func blockierenFrage(_ ziel: Binding<BlockZiel?>) -> some View { modifier(BlockierenFrage(ziel: ziel)) }
}

private struct MeldenAblauf: ViewModifier {
    @Binding var meldung: Meldung?
    @State private var auchBlockieren: BlockZiel?
    @State private var hinweis: String?

    func body(content: Content) -> some View {
        content
            .confirmationDialog(meldung.map { "\($0.art.titel) melden" } ?? "", isPresented: Binding(get: { meldung != nil }, set: { if !$0 { meldung = nil } }),
                                titleVisibility: .visible, presenting: meldung) { m in
                ForEach(Array(Meldung.gruende.enumerated()), id: \.offset) { i, g in
                    Button(g) { senden(m, i) }
                }
                Button("Abbrechen", role: .cancel) {}
            } message: { m in
                Text(verbatim: (m.vorschau.isEmpty ? "" : "„\(m.vorschau.prefix(80))“ · ")
                     + "Was stimmt nicht? Wir prüfen jede Meldung innerhalb von 24 Stunden."
                     + (m.besitzer.isEmpty ? "" : " Die Person erfährt nicht, wer gemeldet hat."))
            }
            .alert("Danke – gemeldet", isPresented: Binding(get: { auchBlockieren != nil }, set: { if !$0 { auchBlockieren = nil } }), presenting: auchBlockieren) { z in
                Button("Auch blockieren", role: .destructive) { blockieren(z) }
                Button("Nicht blockieren", role: .cancel) {}
            } message: { z in
                Text(verbatim: "Wir prüfen das innerhalb von 24 Stunden. Möchtest du \(z.name.isEmpty ? "diese Person" : z.name) auch blockieren? Dann kann sie dir nicht mehr schreiben und dein Profil nicht öffnen.")
            }
            .alert(hinweis ?? "", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
                Button("OK", role: .cancel) {}
            }
    }

    private func senden(_ m: Meldung, _ grund: Int) {
        let s = Sicherheit.shared
        if s.schonGemeldet(m) { hinweis = "Schon gemeldet – wir kümmern uns darum."; return }
        Task {
            do {
                try await s.melden(m, grund: grund)
                if !m.besitzer.isEmpty && m.besitzer != s.ich && !s.istBlockiert(m.besitzer) {
                    auchBlockieren = BlockZiel(uid: m.besitzer, name: m.name)
                } else {
                    hinweis = "Danke – gemeldet. Wir prüfen das innerhalb von 24 Stunden."
                }
            } catch { hinweis = "Meldung konnte nicht gesendet werden. " + Sicherheit.text(error) }
        }
    }

    private func blockieren(_ z: BlockZiel) {
        Task {
            do { try await Sicherheit.shared.blockieren(z.uid, name: z.name) }
            catch { hinweis = "Blockieren fehlgeschlagen. " + Sicherheit.text(error) }
        }
    }
}

private struct BlockierenFrage: ViewModifier {
    @Binding var ziel: BlockZiel?
    @State private var hinweis: String?

    func body(content: Content) -> some View {
        content
            .alert(ziel.map { "\($0.name.isEmpty ? "Person" : $0.name) blockieren?" } ?? "", isPresented: Binding(get: { ziel != nil }, set: { if !$0 { ziel = nil } }), presenting: ziel) { z in
                Button("Blockieren", role: .destructive) {
                    Task {
                        do { try await Sicherheit.shared.blockieren(z.uid, name: z.name) }
                        catch { hinweis = "Blockieren fehlgeschlagen. " + Sicherheit.text(error) }
                    }
                }
                Button("Abbrechen", role: .cancel) {}
            } message: { z in
                let n = z.name.isEmpty ? "Die Person" : z.name
                Text(verbatim: "\(n) kann dir dann nicht mehr schreiben, dich nicht anfragen oder abonnieren und dein Profil nicht öffnen. Eine Freundschaft endet. Kommentare und Beiträge von \(n) siehst du nicht mehr. \(n) wird nicht benachrichtigt.")
            }
            .alert(hinweis ?? "", isPresented: Binding(get: { hinweis != nil }, set: { if !$0 { hinweis = nil } })) {
                Button("OK", role: .cancel) {}
            }
    }
}
