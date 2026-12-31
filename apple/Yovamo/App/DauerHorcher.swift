import Foundation
import FirebaseFirestore

/// Ein Firestore-Horcher ist nach einem einzigen Fehler tot (Anmeldung kurz abgelaufen, Regeln gerade getauscht). Reisen, Freunde und
/// Kommentare blieben dann bis zum Neustart der App auf dem alten Stand. `dauerhaft` meldet sich neu an: nach 15 s, 45 s, 2, 5 und 5 min,
/// ein Stand vom Server setzt den Zähler zurück (Web `fbHorch`, docs/FALLEN.md 8). Der Fehler kommt wie bei `addSnapshotListener` trotzdem an.
/// Nicht für Abfragen nehmen, deren Ablehnung erwartet ist (z. B. `pcomments` als Beobachter).
nonisolated final class DauerHorcher: NSObject, ListenerRegistration, @unchecked Sendable {
    private let sperre = NSLock()
    private var innen: (any ListenerRegistration)?
    private var aus = false
    private var versuche = 0
    private let anmelden: (DauerHorcher) -> any ListenerRegistration
    private let pause: (Int) -> Double

    init(pause: @escaping (Int) -> Double = DauerHorcher.wartezeit, anmelden: @escaping (DauerHorcher) -> any ListenerRegistration) {
        self.pause = pause
        self.anmelden = anmelden
        super.init()
        verbinden()
    }

    /// Sekunden bis zum n-ten neuen Versuch (n ab 1)
    static func wartezeit(_ n: Int) -> Double { min(300, 15 * pow(3, Double(n - 1))) }

    private func verbinden() {
        guard !sperre.withLock({ aus }) else { return }
        let r = anmelden(self)
        let zuSpaet = sperre.withLock { () -> Bool in
            if aus { return true }
            innen = r
            return false
        }
        if zuSpaet { r.remove() }
    }

    /// Jede Antwort des inneren Horchers läuft hier durch, bevor sie weitergeht
    func gemeldet(fehler: Bool, vomServer: Bool) {
        let warten: Double? = sperre.withLock {
            guard fehler else {
                if vomServer { versuche = 0 }
                return nil
            }
            innen = nil
            guard !aus, versuche < 5 else { return nil }
            versuche += 1
            return pause(versuche)
        }
        guard let warten else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + warten) { [weak self] in self?.verbinden() }
    }

    func remove() {
        let r = sperre.withLock { () -> (any ListenerRegistration)? in
            aus = true
            defer { innen = nil }
            return innen
        }
        r?.remove()
    }
}

extension Query {
    nonisolated func dauerhaft(mitMetadaten: Bool = false, _ da: @escaping (QuerySnapshot?, (any Error)?) -> Void) -> any ListenerRegistration {
        DauerHorcher { h in
            self.addSnapshotListener(includeMetadataChanges: mitMetadaten) { s, f in
                h.gemeldet(fehler: f != nil, vomServer: s?.metadata.isFromCache == false)
                da(s, f)
            }
        }
    }
}

extension DocumentReference {
    nonisolated func dauerhaft(_ da: @escaping (DocumentSnapshot?, (any Error)?) -> Void) -> any ListenerRegistration {
        DauerHorcher { h in
            self.addSnapshotListener { s, f in
                h.gemeldet(fehler: f != nil, vomServer: s?.metadata.isFromCache == false)
                da(s, f)
            }
        }
    }
}
