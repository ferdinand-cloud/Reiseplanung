import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/LUECKEN.md „Freunde/Anfragen/Abos“).
// Wie die Web-App (04-konto-freunde.js aboWatch/aboSet/aboSync/subStep/subFriendsSync/subCount):
// - `abos/{ich}` {c, off, cnt, at} privat (Kern `Abos`); Freunde sind standardmäßig abonniert, Nicht-Freunde nur bei Creator-Konten.
// - Abonnenten-Zahl eines Creators: `subs/{creator}` {n, f}; n = Abos ohne Freundschaft (Merker `subs/{creator}/by/{ich}`,
//   Zahl und Merker nur gemeinsam ±1 in einer Transaktion, Regeln (3)/(4)); f = Freunde, schreibt nur der Creator selbst.
// Läuft mit FreundeModell (starten/stoppen dort).

@MainActor
@Observable
final class AboModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: AboModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = AboModell()
    private static let beispiel = AboModell()

    private(set) var abos = Abos()
    private(set) var bereit = false
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var ich: String?
    @ObservationIgnored private var laeuft: Set<String> = []
    @ObservationIgnored private var freundeGemeldet = -1

    private init() {}

    func starten(uid: String) {
        guard ich != uid, FirebaseStart.an else { return }
        stoppen()
        ich = uid
        horcher = Firestore.firestore().collection("abos").document(uid).addSnapshotListener { [weak self] d, f in
            let felder = d?.data()
            let ok = f == nil
            MainActor.assumeIsolated {
                guard let self, ok else { return }
                self.abos = Abos(felder: felder)
                self.bereit = true
                for u in self.abos.creator + self.abos.gezaehlt { ProfilLader.shared.beobachten(u) }
                self.abgleichen()
            }
        }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        ich = nil
        abos = Abos()
        bereit = false
        laeuft = []
        freundeGemeldet = -1
    }

    private var freunde: [String] { FreundeModell.shared.kreis.freunde }

    func an(_ u: String) -> Bool { abos.an(u, freund: freunde.contains(u)) }

    /// Abonnieren an/aus (`aboSet`). Liefert eine Fehlermeldung oder nil.
    @discardableResult
    func setzen(_ u: String, an: Bool) async -> String? {
        guard let me = ich, u != me else { return nil }
        guard let neu = abos.setzen(u, an: an, freund: freunde.contains(u), istCreator: ProfilLader.shared.profil(u)?.creator == true) else {
            return "Abonnieren geht nur bei Creator-Konten – oder werdet Freunde."
        }
        return await speichern(neu)
    }

    /// Nach dem Annehmen: neue Freunde sind abonniert
    func freundAngenommen(_ u: String) {
        guard abos.aus.contains(u) else { return }
        Task { await speichern(abos.freundAngenommen(u)) }
    }

    @discardableResult
    private func speichern(_ neu: Abos) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let me = ich else { return nil }
        let alt = abos
        abos = neu
        do {
            try await Firestore.firestore().collection("abos").document(me).setData(neu.felder(jetzt: Int64(Date().timeIntervalSince1970 * 1000)))
            abgleichen()
            return nil
        } catch {
            abos = alt
            return "Abo nicht gespeichert."
        }
    }

    /// `aboSync` + `subFriendsSync`: bei jedem abonnierten Creator genau einmal mitgezählt; als Creator die Freundeszahl melden
    func abgleichen() {
        guard !Beispielschutz.an else { return }
        guard let me = ich, bereit, FreundeModell.shared.bereit else { return }
        let z = abos.zaehlen(freunde: freunde) { ProfilLader.shared.profil($0)?.creator == true }
        for u in z.plus { schritt(u, +1, me) }
        for u in z.minus { schritt(u, -1, me) }
        if ProfilLader.shared.profil(me)?.creator == true, freunde.count != freundeGemeldet {
            let f = freunde.count
            freundeGemeldet = f
            Task {
                do { try await Firestore.firestore().collection("subs").document(me).setData(["f": f], merge: true) }
                catch { freundeGemeldet = -1 }
            }
        }
    }

    private func schritt(_ u: String, _ d: Int, _ me: String) {
        guard !laeuft.contains(u) else { return }
        laeuft.insert(u)
        Task {
            let ok = await Self.zaehlen(creator: u, ich: me, plus: d > 0)
            laeuft.remove(u)
            guard ok, ich == me else { return }
            var n = abos
            n.gezaehlt.removeAll { $0 == u }
            if d > 0 { n.gezaehlt.append(u) }
            await speichern(n)
        }
    }

    /// `subStep`: Zahl und Merker gemeinsam (Transaktion)
    nonisolated private static func zaehlen(creator u: String, ich me: String, plus: Bool) async -> Bool {
        guard !Beispielschutz.an else { return false }
        return await withCheckedContinuation { (fort: CheckedContinuation<Bool, Never>) in
            let db = Firestore.firestore()   // im Rumpf dieselbe Datenbank, auch wenn inzwischen der Rundgang offen ist
            db.runTransaction({ (tx, fehler) -> Any? in
                let s = db.collection("subs").document(u)
                let m = s.collection("by").document(me)
                do {
                    let md = try tx.getDocument(m), sd = try tx.getDocument(s)
                    let n = (sd.data()?["n"] as? NSNumber)?.intValue ?? 0
                    if plus && !md.exists {
                        tx.setData(["n": n + 1], forDocument: s, merge: true)
                        tx.setData(["at": Int64(Date().timeIntervalSince1970 * 1000)], forDocument: m)
                    }
                    if !plus && md.exists {
                        tx.setData(["n": max(0, n - 1)], forDocument: s, merge: true)
                        tx.deleteDocument(m)
                    }
                } catch let e as NSError {
                    fehler?.pointee = e
                }
                return nil
            }, completion: { _, f in fort.resume(returning: f == nil) })
        }
    }

    /// Abonnenten-Zahl eines Creators (`subCount`): Abos ohne Freundschaft + Freunde
    nonisolated static func abonnenten(_ u: String) async -> Int? {
        guard let d = try? await Firestore.firestore().collection("subs").document(u).getDocument() else { return nil }
        let v = d.data() ?? [:]
        return ((v["n"] as? NSNumber)?.intValue ?? 0) + ((v["f"] as? NSNumber)?.intValue ?? 0)
    }
}

/// Knopf „Abonnieren/Abonniert“ (nur Creator ohne Freundschaft, `aboBtn`) bzw. Schalter im Freunde-Menü (`frMenuHTML`)
struct AboKnopf: View {
    let uid: String
    @State private var fehler: String?
    private var m: AboModell { AboModell.shared }

    var body: some View {
        let an = m.an(uid)
        Button(an ? "Abonniert" : "Abonnieren", systemImage: an ? "checkmark" : "plus") {
            Task { fehler = await m.setzen(uid, an: !an) }
        }
        .buttonStyle(.glass)
        .disabled(!m.bereit)
        .alert("Abonnieren", isPresented: Binding(get: { fehler != nil }, set: { if !$0 { fehler = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(fehler ?? "") }
    }
}
