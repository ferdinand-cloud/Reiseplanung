import Foundation
import Observation
import FirebaseFirestore
import YovamoKern

/// Eine Reise live lesen: `trips/{id}` plus `priv/data` (Mitreisende) bzw. `share/{uid}` (Beobachter).
/// Welche Fassung gilt, entscheidet `ReiseQuelle` im Kern (wie die Web-App). Nur lesen.
@Observable
final class ReiseModell {
    private(set) var reise: Reise?
    private(set) var laedt = true
    private(set) var fehler: String?

    @ObservationIgnored private var horcher: [ListenerRegistration] = []
    @ObservationIgnored private var oeffentlich: JSONWert?
    @ObservationIgnored private var oeffentlichZeit: Double = 0
    @ObservationIgnored private var zusatz: JSONWert?
    @ObservationIgnored private var zusatzZeit: Double = 0
    @ObservationIgnored private var zusatzDa = false
    @ObservationIgnored private var beobachter = false
    @ObservationIgnored private var id = ""

    func starten(id: String, uid: String, beobachter: Bool) {
        stoppen()
        self.id = id
        self.beobachter = beobachter
        laedt = true
        let ref = Firestore.firestore().collection("trips").document(id)
        horcher.append(ref.addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                if let f { self.fehlerSetzen(f); return }
                let d = s?.data() ?? [:]
                self.oeffentlich = (d["json"] as? String).flatMap { try? JSONWert(jsonText: $0) }
                self.oeffentlichZeit = (d["updatedAt"] as? NSNumber)?.doubleValue ?? 0
                self.zusammensetzen()
            }
        })
        let zusatzRef = beobachter ? ref.collection("share").document(uid) : ref.collection("priv").document("data")
        horcher.append(zusatzRef.addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                // Fehlt die Freigabe oder ist sie nicht lesbar, gilt der öffentliche Stand
                let d = f == nil ? (s?.data() ?? [:]) : [:]
                self.zusatz = (d["json"] as? String).flatMap { try? JSONWert(jsonText: $0) }
                self.zusatzZeit = (d["updatedAt"] as? NSNumber)?.doubleValue ?? 0
                self.zusatzDa = true
                self.zusammensetzen()
            }
        })
    }

    func stoppen() {
        horcher.forEach { $0.remove() }
        horcher = []
        oeffentlich = nil
        zusatz = nil
        zusatzDa = false
    }

    private func zusammensetzen() {
        // erst zeigen, wenn beide Teile da sind (sonst blitzt der Stand ohne Privates kurz auf)
        guard zusatzDa, let pub = oeffentlich else { return }
        let roh = beobachter
            ? ReiseQuelle.fuerBeobachter(oeffentlich: pub, freigabe: zusatz)
            : ReiseQuelle.fuerMitreisende(oeffentlich: pub, oeffentlichGeaendert: oeffentlichZeit,
                                          privat: zusatz, privatGeaendert: zusatzZeit)
        reise = Reise(id: id, roh: roh)
        fehler = nil
        laedt = false
    }

    private func fehlerSetzen(_ f: Error) {
        fehler = "Reise konnte nicht geladen werden (\((f as NSError).code))."
        laedt = false
    }
}
