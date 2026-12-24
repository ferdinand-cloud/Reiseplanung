import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“. Gemeinsam benutzbar (z. B. Chat): FreundeModell.shared.
// Wie `frWatch` in der Web-App: `follows` mit `to == ich` und `from == ich` live, daraus Freunde und Anfragen (YovamoKern.Freundeskreis).

@MainActor
@Observable
final class FreundeModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: FreundeModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = FreundeModell()
    private static let beispiel = FreundeModell()

    private(set) var kreis = Freundeskreis()
    /// Zeitpunkt der Freundschaft je Freund (`at` seines Dokuments an mich, wie Web `FR.friends[].at`) – für „Neue Freunde“ im Neuen Chat (19.12.2026)
    private(set) var seit: [String: Double] = [:]
    /// beide Abfragen haben einmal geantwortet
    private(set) var bereit = false
    private(set) var fehler = false
    private(set) var uid: String?

    @ObservationIgnored private var horcher: [ListenerRegistration] = []
    @ObservationIgnored private var rein: [Folgen]?
    @ObservationIgnored private var raus: [Folgen]?

    private init() {}

    func starten(uid: String) {
        guard self.uid != uid, FirebaseStart.an else { return }
        stoppen()
        self.uid = uid
        AboModell.shared.starten(uid: uid)
        let col = Firestore.firestore().collection("follows")
        horcher.append(col.whereField("to", isEqualTo: uid).addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated { self?.antwort(rein: s.map { $0.documents.map { Folgen(felder: $0.data()) } }, fehler: f != nil) }
        })
        horcher.append(col.whereField("from", isEqualTo: uid).addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated { self?.antwort(raus: s.map { $0.documents.map { Folgen(felder: $0.data()) } }, fehler: f != nil) }
        })
    }

    private func antwort(rein r: [Folgen]? = nil, raus o: [Folgen]? = nil, fehler f: Bool) {
        if let r { rein = r }
        if let o { raus = o }
        if f { fehler = true }
        guard let rein, let raus else { return }
        let neu = Freundeskreis(zuMir: rein, vonMir: raus)
        if neu != kreis { kreis = neu }
        let f = Set(neu.freunde)
        var z: [String: Double] = [:]
        for d in rein where f.contains(d.von) { z[d.von] = max(z[d.von] ?? 0, d.um) }
        if z != seit { seit = z }
        bereit = true
        MitteilungenModell.shared.folgen(rein: rein, raus: raus)
        AboModell.shared.abgleichen()
    }

    // MARK: Ändern (Web: folFollow, folAccept, folDecline, folUnfollow in 04-konto-freunde.js)

    private func folgenRef(_ a: String, _ b: String) -> DocumentReference {
        Firestore.firestore().collection("follows").document("\(a)_\(b)")
    }

    private var jetzt: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }

    /// Anfrage senden (bzw. annehmen, wenn die andere Person schon angefragt hat)
    @discardableResult
    func anfragen(_ u: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let me = uid, u != me else { return nil }
        if kreis.anMich.contains(u) { return await annehmen(u) }
        do { try await folgenRef(me, u).setData(["from": me, "to": u, "at": jetzt, "st": "req"]); return nil }
        catch { return "Anfrage fehlgeschlagen." }
    }

    /// Annehmen: Anfrage der anderen Person auf „ok“ und eigenes Dokument „ok“ – ab dann seid ihr Freunde
    @discardableResult
    func annehmen(_ u: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let me = uid else { return nil }
        let b = Firestore.firestore().batch()
        if rein?.contains(where: { $0.von == u && $0.stand == "req" }) == true { b.updateData(["st": "ok"], forDocument: folgenRef(u, me)) }
        if raus?.contains(where: { $0.an == u }) == true { b.updateData(["st": "ok", "at": jetzt], forDocument: folgenRef(me, u)) }
        else { b.setData(["from": me, "to": u, "at": jetzt, "st": "ok"], forDocument: folgenRef(me, u)) }
        do { try await b.commit(); AboModell.shared.freundAngenommen(u); return nil } catch { return "Annehmen fehlgeschlagen." }
    }

    /// Ablehnen: Anfrage der anderen Person löschen (sie erfährt davon nichts)
    @discardableResult
    func ablehnen(_ u: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let me = uid else { return nil }
        do { try await folgenRef(u, me).delete(); return nil } catch { return "Ablehnen fehlgeschlagen." }
    }

    /// Eigene Anfrage zurückziehen
    @discardableResult
    func zurueckziehen(_ u: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let me = uid else { return nil }
        do { try await folgenRef(me, u).delete(); return nil } catch { return "Zurückziehen fehlgeschlagen." }
    }

    /// Freundschaft beenden: beide Dokumente löschen (sonst bliebe eine Anfrage übrig)
    @discardableResult
    func beenden(_ u: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard let me = uid else { return nil }
        let b = Firestore.firestore().batch()
        b.deleteDocument(folgenRef(me, u)); b.deleteDocument(folgenRef(u, me))
        do { try await b.commit(); return nil } catch { return "Beenden fehlgeschlagen." }
    }

    func beziehung(_ uid: String) -> Freundeskreis.Beziehung { kreis.beziehung(uid) }

    /// Vorschau ohne Firebase (Bildvergleich): feste Freunde
    func vorschau(ich: String, freunde: [String], anfragen: [String] = [], mails: [String: String] = [:]) {
        uid = ich
        kreis = Freundeskreis(zuMir: freunde.map { Folgen(von: $0, an: ich, stand: "ok", vonMail: mails[$0] ?? "") } + anfragen.map { Folgen(von: $0, an: ich, stand: "req") },
                              vonMir: freunde.map { Folgen(von: ich, an: $0, stand: "ok") })
        bereit = true
    }

    func stoppen() {
        AboModell.shared.stoppen()
        horcher.forEach { $0.remove() }
        horcher = []
        rein = nil
        raus = nil
        uid = nil
        seit = [:]
        bereit = false
        fehler = false
        kreis = Freundeskreis()
    }
}

/// Veröffentlichte Orte einer Person, so wie ich sie sehen darf (`pfoLoad`/`pfmLoad`):
/// Freunde und ich selbst → `recs/{uid}/items` (Freunde + Alle), sonst → `pub` mit `by == uid` (nur „Alle“).
/// Nie geladen: Privates, Gemerkt, Pläne/Routen, Abos, Freundesliste.
@MainActor
@Observable
final class BeitraegeModell {
    enum Quelle { case freunde, oeffentlich }

    private(set) var beitraege: [Beitrag] = []
    private(set) var laedt = true
    private(set) var fehler: String?
    private(set) var quelle: Quelle = .oeffentlich
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var schluessel = ""

    /// Vorschau ohne Firebase (Bildvergleich)
    func vorschau(_ l: [Beitrag]) { beitraege = l; laedt = false; fehler = nil; quelle = .freunde; schluessel = "vorschau" }

    /// Live (Regel live-aktualisierung): Neues erscheint ohne Neuladen
    func laden(uid: String, alsFreund: Bool) {
        let s = "\(uid)|\(alsFreund)"
        guard s != schluessel, FirebaseStart.an else { return }
        schluessel = s
        horcher?.remove()
        laedt = beitraege.isEmpty
        fehler = nil
        let db = Firestore.firestore()
        if alsFreund {
            quelle = .freunde
            horcher = db.collection("recs").document(uid).collection("items")
                .order(by: "at", descending: true).limit(to: 300)
                .addSnapshotListener { [weak self] q, f in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        if f != nil, self.beitraege.isEmpty {
                            // Rückfall wie die Web-App: dann eben nur Öffentliches
                            self.schluessel = ""
                            self.laden(uid: uid, alsFreund: false)
                            return
                        }
                        self.setzen(q?.documents.map { Beitrag(id: $0.documentID, von: uid, roh: JSONWert(beliebig: $0.data())) })
                    }
                }
        } else {
            quelle = .oeffentlich
            horcher = db.collection("pub").whereField("by", isEqualTo: uid).limit(to: 300)
                .addSnapshotListener { [weak self] q, f in
                    MainActor.assumeIsolated {
                        guard let self else { return }
                        if f != nil { self.laedt = false; self.fehler = "Inhalte konnten nicht geladen werden."; return }
                        self.setzen(q?.documents.map {
                            Beitrag(id: String($0.documentID.dropFirst(uid.count + 1)), von: uid, roh: JSONWert(beliebig: $0.data()))
                        })
                    }
                }
        }
    }

    private func setzen(_ l: [Beitrag]?) {
        guard let l else { return }
        beitraege = Beitraege.sortiert(l)
        laedt = false
        fehler = nil
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        schluessel = ""
    }
}
