import SwiftUI
import Observation
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Gefällt mir und „× gemerkt“ je Ort wie die Web-App (06-kommentare-entdecken.js spotLoad/spotLike/spotAdd):
// `spots/{Spot.kennung}` mit Zählern `likes`/`adds`, Merker `likes/{uid}` bzw. `adds/{uid}` (Regeln: Schritt ±1 nur mit Merker).

struct SpotStand: Equatable {
    var likes: Int?
    var adds: Int?
    var ich = false
    var ichGemerkt = false
}

@MainActor
@Observable
final class SpotModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: SpotModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = SpotModell()
    private static let beispiel = SpotModell()
    private(set) var staende: [String: SpotStand] = [:]
    @ObservationIgnored private var geladen: [String: Date] = [:]
    @ObservationIgnored private var laeuft: Set<String> = []

    static func kennung(_ b: Beitrag) -> String? {
        guard let la = b.breite, let lo = b.laenge else { return nil }
        return Spot.kennung(name: b.name, breite: la, laenge: lo)
    }

    func stand(_ b: Beitrag) -> SpotStand {
        guard let id = Self.kennung(b) else { return SpotStand() }
        if let s = staende[id] { return s }
        // eigenes Like aus dem Gerätespeicher, bis der Server antwortet (wie rp-likes)
        return SpotStand(ich: Self.meineLikes.contains(id))
    }

    /// Abmelden: „Gefällt mir“ und „gemerkt“ gehören zum Konto
    func stoppen() {
        staende = [:]
        geladen = [:]
        laeuft = []
        UserDefaults.standard.removeObject(forKey: Self.likesSchluessel)
    }

    /// Zähler und eigene Merker laden, höchstens alle 90 s je Ort
    func laden(_ b: Beitrag) {
        guard FirebaseStart.an, let me = Auth.auth().currentUser?.uid, let id = Self.kennung(b),
              !laeuft.contains(id), Date().timeIntervalSince(geladen[id] ?? .distantPast) > 90 else { return }
        laeuft.insert(id)
        Task {
            let ref = Firestore.firestore().collection("spots").document(id)
            let dok = try? await ref.getDocument()
            let like = try? await ref.collection("likes").document(me).getDocument()
            let add = try? await ref.collection("adds").document(me).getDocument()
            laeuft.remove(id)
            geladen[id] = Date()
            let v = dok?.data() ?? [:]
            let s = SpotStand(likes: (v["likes"] as? NSNumber)?.intValue ?? 0, adds: (v["adds"] as? NSNumber)?.intValue ?? 0,
                              ich: like?.exists ?? false, ichGemerkt: add?.exists ?? false)
            staende[id] = s
            Self.meinLike(id, s.ich)
        }
    }

    /// Gefällt mir an/aus: Merker setzen/löschen und Zähler ±1 in einem Batch, bei Fehler zurück
    func liken(_ b: Beitrag) {
        guard let id = Self.kennung(b) else { return }
        var s = stand(b)
        let an = !s.ich
        s.ich = an
        s.likes = max(0, (s.likes ?? 0) + (an ? 1 : -1))
        staende[id] = s
        Self.meinLike(id, an)
        guard FirebaseStart.an, let me = Auth.auth().currentUser?.uid else { return }
        laeuft.insert(id)
        let db = Firestore.firestore(), ref = db.collection("spots").document(id), batch = db.batch()
        if an { batch.setData(["at": Date().timeIntervalSince1970 * 1000], forDocument: ref.collection("likes").document(me)) }
        else { batch.deleteDocument(ref.collection("likes").document(me)) }
        batch.setData(["likes": FieldValue.increment(Int64(an ? 1 : -1))], forDocument: ref, merge: true)
        batch.commit { [weak self] f in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.laeuft.remove(id)
                guard f != nil, var z = self.staende[id] else { return }
                z.ich = !an
                z.likes = max(0, (z.likes ?? 0) + (an ? -1 : 1))
                self.staende[id] = z
                Self.meinLike(id, !an)
            }
        }
    }

    /// Merken zählen: je Konto und Ort einmal (`spotAdd`)
    func gemerkt(_ b: Beitrag) {
        guard let id = Self.kennung(b) else { return }
        var s = stand(b)
        guard !s.ichGemerkt else { return }
        s.ichGemerkt = true
        s.adds = (s.adds ?? 0) + 1
        staende[id] = s
        guard FirebaseStart.an, let me = Auth.auth().currentUser?.uid else { return }
        let db = Firestore.firestore(), ref = db.collection("spots").document(id), batch = db.batch()
        batch.setData(["at": Date().timeIntervalSince1970 * 1000], forDocument: ref.collection("adds").document(me))
        batch.setData(["adds": FieldValue.increment(Int64(1))], forDocument: ref, merge: true)
        batch.commit { [weak self] f in
            MainActor.assumeIsolated {
                guard f != nil, var z = self?.staende[id] else { return }
                z.ichGemerkt = false
                z.adds = max(0, (z.adds ?? 0) - 1)
                self?.staende[id] = z
            }
        }
    }

    private static let likesSchluessel = "rp-likes"
    private static var meineLikes: Set<String> {
        Set((UserDefaults.standard.dictionary(forKey: likesSchluessel) ?? [:]).keys)
    }

    private static func meinLike(_ id: String, _ an: Bool) {
        var d = UserDefaults.standard.dictionary(forKey: likesSchluessel) ?? [:]
        d[id] = an ? 1 : nil
        UserDefaults.standard.set(d, forKey: likesSchluessel)
    }

    /// Zahl wie `dcCnt`: leer ohne Wert, ab 1000 „1,2k“, ab 10000 „12k“
    static func zahl(_ n: Int?) -> String {
        guard let n else { return "" }
        if n >= 10000 { return "\(Int((Double(n) / 1000).rounded()))k" }
        if n >= 1000 { return String(format: "%.1f", Double(n) / 1000).replacingOccurrences(of: ".", with: ",") + "k" }
        return "\(n)"
    }
}
