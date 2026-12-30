import Foundation
import Observation
import CoreLocation
import MapKit
import UIKit
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

/// Standort mit Freunden teilen (Web: src/teile/23-freunde-standort.js, Firestore-Regeln 16).
/// - Lesen: ein Horcher auf den eigenen Briefkasten fl/{ich}/von – die Regeln erlauben das nur, solange man selbst teilt.
/// - Schreiben: eigene Position je Freund nach fl/{freund}/von/{ich}; „Stadt“ auf 0,05° gerundet, genauer Wert nie gespeichert.
/// - Nur bei offener App (kein Hintergrund-Standort). Abmelden beendet alles (Auth-Horcher).
@MainActor
@Observable
final class FreundeStandort {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: FreundeStandort { Beispielschutz.an ? beispiel : echt }
    private static let echt = FreundeStandort()
    private static let beispiel = FreundeStandort()

    private(set) var einstellung = StandortEinstellung()
    /// flcfg einmal gelesen
    private(set) var geladen = false
    /// Regeln (16) fehlen/verweigern → Hinweis statt Fehler
    private(set) var keineRegeln = false
    /// Positionen im eigenen Briefkasten
    private(set) var liste: [FreundPosition] = []
    /// eigener Standort (für Entfernungen), nur im Gerät
    private(set) var ich: CLLocationCoordinate2D?
    private(set) var erlaubnisAbgelehnt = false
    var meldung: String?
    /// offene Liste nach Tipp auf ein Profilbild der Karte
    var offen: Offen?
    /// Kartenbreite in Metern (für das Bündeln, aus der Karte gemeldet)
    var kartenBreite: Double = 20_000
    private(set) var uid: String?

    @ObservationIgnored private var cfgHorcher: ListenerRegistration?
    @ObservationIgnored private var boxHorcher: ListenerRegistration?
    @ObservationIgnored private var authHorcher: AuthStateDidChangeListenerHandle?
    @ObservationIgnored private let quelle = StandortQuelle()
    @ObservationIgnored private var stand = StandortLogik.Sendestand()
    @ObservationIgnored private var gesendet: [String: String] = [:]
    @ObservationIgnored private var takt: Task<Void, Never>?
    @ObservationIgnored private var vorn = true
    @ObservationIgnored private var lesenVersuche = 0
    @ObservationIgnored private var ortCache: (la: Double, lo: Double, stadt: String, bezirk: String)?
    @ObservationIgnored private var beobachter: [NSObjectProtocol] = []

    private init() {
        quelle.neu = { [weak self] l in
            guard let self else { return }
            self.ich = l.coordinate
            self.senden()
        }
        quelle.erlaubnisGeaendert = { [weak self] in self?.erlaubnisPruefen() }
        let nc = NotificationCenter.default
        beobachter.append(nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.hintergrund(true) }
        })
        beobachter.append(nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.hintergrund(false) }
        })
    }

    private var db: FirebaseFirestore.Firestore { Firestore.firestore() }
    private var jetzt: Double { Date().timeIntervalSince1970 * 1000 }
    private var freunde: [String] { FreundeModell.shared.kreis.freunde }

    // MARK: Start/Stopp

    /// Idempotent; mehrfach aufrufbar (Karte, Startseite)
    func starten(uid: String) {
        guard FirebaseStart.an, self.uid != uid else { return }
        stoppen()
        self.uid = uid
        FreundeModell.shared.starten(uid: uid)
        gesendet = UserDefaults.standard.dictionary(forKey: sentKey) as? [String: String] ?? [:]
        if authHorcher == nil {
            authHorcher = Auth.auth().addStateDidChangeListener { [weak self] _, user in
                MainActor.assumeIsolated {
                    guard let self, let u = self.uid else { return }
                    if user?.uid != u { self.stoppen() }
                }
            }
        }
        cfgHorcher = db.collection("flcfg").document(uid).addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated { self?.cfgGelesen(s, f) }
        }
        takt = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: .seconds(60))
                self?.senden()
            }
        }
    }

    func stoppen() {
        cfgHorcher?.remove(); cfgHorcher = nil
        lesen(false)
        takt?.cancel(); takt = nil
        quelle.stoppen()
        uid = nil
        einstellung = StandortEinstellung()
        geladen = false
        liste = []
        stand = StandortLogik.Sendestand()
        gesendet = [:]
    }

    private var sentKey: String { "rp-frl-sent-\(uid ?? "")" }
    private func gesendetSichern() { UserDefaults.standard.set(gesendet, forKey: sentKey) }

    private func cfgGelesen(_ s: DocumentSnapshot?, _ f: Error?) {
        if let f {
            geladen = true
            keineRegeln = (f as NSError).code == FirestoreErrorCode.Code.permissionDenied.rawValue
            cfgHorcher?.remove(); cfgHorcher = nil
            return
        }
        keineRegeln = false
        einstellung = StandortEinstellung(felder: Self.ms(s?.data() ?? [:]))
        geladen = true
        // eigene, noch nicht bestätigte Änderung: nur anzeigen (Lesen/Schreiben erst nach Server-Bestätigung, Fehlerprotokoll 08.12.)
        if s?.metadata.hasPendingWrites == true { return }
        nachEinstellung()
    }

    /// Firestore-Timestamps (bis, pause) → ms
    static func ms(_ d: [String: Any]) -> [String: Any] {
        var r = d
        for k in ["bis", "pause"] { if let t = d[k] as? Timestamp { r[k] = t.dateValue().timeIntervalSince1970 * 1000 } }
        return r
    }

    /// Privatsphäre-Modus (Kartenmenü) ist Hauptschalter auch hier (Web frlWant: !ghostOn())
    private var teilen: Bool { einstellung.aktiv(jetzt: jetzt) && einstellung.pausiertBis(jetzt: jetzt) == nil && uid != nil
        && !MitreisendeStandort.geistAn(uid) }

    /// Privatsphäre-Modus umgeschaltet: Ortung/Senden neu bewerten (aus → sofort senden, an → Kopien löschen)
    func privatsphaereGeaendert() {
        nachEinstellung()
        if teilen { senden(erzwingen: true) }
    }

    private func nachEinstellung() {
        lesen(einstellung.aktiv(jetzt: jetzt))
        ortung()
        senden()
    }

    /// Ortung nur, solange geteilt wird, die App vorn ist und die Erlaubnis da ist
    private func ortung() {
        if teilen && vorn && quelle.erlaubt { quelle.starten() } else { quelle.stoppen() }
    }

    private func hintergrund(_ h: Bool) {
        vorn = !h
        ortung()
        if !h { senden() }
    }

    private func erlaubnisPruefen() {
        erlaubnisAbgelehnt = quelle.abgelehnt
        ortung()
    }

    // MARK: Lesen

    private func lesen(_ an: Bool) {
        guard an else {
            boxHorcher?.remove(); boxHorcher = nil
            if !liste.isEmpty { liste = [] }
            return
        }
        guard boxHorcher == nil, let me = uid else { return }
        boxHorcher = db.collection("fl").document(me).collection("von").addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                if f != nil {
                    // Einstellung noch unterwegs: später erneut (höchstens 5-mal)
                    self.boxHorcher?.remove(); self.boxHorcher = nil
                    self.liste = []
                    self.lesenVersuche += 1
                    if self.lesenVersuche <= 5 {
                        let n = self.lesenVersuche
                        Task { [weak self] in
                            try? await Task.sleep(for: .seconds(3 * n))
                            guard let self else { return }
                            self.lesen(self.einstellung.aktiv(jetzt: self.jetzt))
                        }
                    }
                    return
                }
                self.lesenVersuche = 0
                self.liste = (s?.documents ?? []).compactMap { d in
                    var v = d.data()
                    for k in ["at", "ex"] { if let t = v[k] as? Timestamp { v[k] = t.dateValue().timeIntervalSince1970 * 1000 } }
                    return FreundPosition(uid: d.documentID, felder: v)
                }
                for v in self.liste { _ = ProfilLader.shared.profil(v.uid) }
            }
        }
    }

    /// Freunde, die gerade sichtbar sind (`alle`: auch ausgeblendete)
    func sichtbar(alle: Bool = false) -> [FreundPosition] {
        StandortLogik.sichtbar(liste, freunde: Set(freunde), ausgeblendet: einstellung.ausgeblendete(jetzt: jetzt), jetzt: jetzt, alle: alle)
    }

    /// Gruppen für die Karte (nur wenn „Freunde zeigen“ an ist)
    var gruppen: [StandortLogik.Gruppe] {
        guard einstellung.zeigen, einstellung.aktiv(jetzt: jetzt) else { return [] }
        return StandortLogik.buendeln(sichtbar(), abstand: max(30, kartenBreite * 40 / 393))
    }

    func entfernung(_ v: FreundPosition) -> String? {
        guard let i = ich else { return nil }
        return StandortLogik.kmText(StandortLogik.entfernung(i.latitude, i.longitude, v.breite, v.laenge))
    }

    // MARK: Schreiben

    /// Eigene Position an die gewünschten Freunde; nicht mehr gewünschte Kopien sofort löschen
    func senden(erzwingen: Bool = false) {
        guard !Beispielschutz.an else { return }
        guard let me = uid, geladen else { return }
        guard teilen else { if !gesendet.isEmpty { allesLoeschen() }; return }
        let ziele = einstellung.empfaenger(freunde: freunde)
        let weg = gesendet.keys.filter { ziele[$0] == nil }
        for u in weg {
            db.collection("fl").document(u).collection("von").document(me).delete()
            gesendet[u] = nil
        }
        if !weg.isEmpty { gesendetSichern() }
        guard let l = quelle.letzter, vorn else { return }
        let la = l.coordinate.latitude, lo = l.coordinate.longitude
        guard StandortLogik.senden(stand: stand, empfaenger: ziele, breite: la, laenge: lo, jetzt: jetzt, erzwingen: erzwingen) else { return }
        stand.zeit = jetzt; stand.signatur = StandortLogik.signatur(ziele); stand.breite = la; stand.laenge = lo
        let ungefaehr = quelle.nurUngefaehr
        Task {
            let ort = await stadt(la, lo)
            guard teilen, let me2 = uid, me2 == me else { return }
            let bis = Date().addingTimeInterval(StandortLogik.ablauf / 1000)
            for (u, g) in ziele {
                guard let e = StandortLogik.eintrag(breite: la, laenge: lo, genauigkeit: g, stadt: ort.stadt, bezirk: ort.bezirk, nurUngefaehr: ungefaehr) else { continue }
                // je Empfänger neu gebaut: jedes Wörterbuch geht einzeln an Firestore (Swift 6 „sending“)
                let daten: [String: Any] = ["la": e.breite, "lo": e.laenge, "g": e.genauigkeit.rawValue, "city": e.stadt,
                                            "at": FieldValue.serverTimestamp(), "ex": Timestamp(date: bis)]
                gesendet[u] = e.genauigkeit.rawValue
                do { try await db.collection("fl").document(u).collection("von").document(me).setData(daten) }
                catch { stand = StandortLogik.Sendestand() }   // beim nächsten Mal erneut
            }
            gesendetSichern()
        }
    }

    /// Ausgeschaltet/pausiert: eigene Kopien bei allen entfernen
    private func allesLoeschen() {
        guard !Beispielschutz.an else { return }
        guard let me = uid else { return }
        for u in gesendet.keys { db.collection("fl").document(u).collection("von").document(me).delete() }
        gesendet = [:]
        gesendetSichern()
        stand = StandortLogik.Sendestand()
    }

    /// Stadt/Bezirk über Apple (MKReverseGeocodingRequest); erst nach ~1,5 km Bewegung neu
    private func stadt(_ la: Double, _ lo: Double) async -> (stadt: String, bezirk: String) {
        if let c = ortCache, StandortLogik.entfernung(c.la, c.lo, la, lo) < 1500 { return (c.stadt, c.bezirk) }
        guard let r = MKReverseGeocodingRequest(location: CLLocation(latitude: la, longitude: lo)) else { return (ortCache?.stadt ?? "", "") }
        r.preferredLocale = Locale(identifier: "de_DE")
        guard let item = try? await r.mapItems.first else { return (ortCache?.stadt ?? "", ortCache?.bezirk ?? "") }
        let s = String((item.addressRepresentations?.cityName ?? "").prefix(60))
        // Bezirk liefert Apple nicht getrennt; bei „Genau“ reicht die Stadt (die Karte zeigt die Lage ohnehin)
        ortCache = (la, lo, s, "")
        return (s, "")
    }

    // MARK: Einstellungen ändern (frlSave: sofort anzeigen, Server bestätigt per Horcher)

    private func speichern(_ teil: sending [String: Any]) async {
        guard FirebaseStart.an, let me = uid else { return }
        var t = teil
        t["at"] = Int64(jetzt)
        do {
            try await db.collection("flcfg").document(me).setData(t, merge: true)
            nachEinstellung()
            senden(erzwingen: true)
        } catch {
            meldung = "Speichern fehlgeschlagen – bitte erneut versuchen."
        }
    }

    nonisolated private static func bisWert(_ d: StandortDauer) -> Any {
        StandortLogik.bis(d, jetzt: Date()).map { Timestamp(date: $0) } ?? NSNull()
    }

    /// Einschalten nach Zustimmung; fragt beim ersten Mal die iPhone-Erlaubnis
    func einschalten() async {
        quelle.fragen()
        einstellung.an = true
        einstellung.pause = nil
        einstellung.bis = StandortLogik.bis(einstellung.dauer, jetzt: Date()).map { $0.timeIntervalSince1970 * 1000 }
        await speichern(["on": true, "dur": einstellung.dauer.rawValue, "bis": Self.bisWert(einstellung.dauer), "pause": NSNull()])
        ortung()
    }

    func ausschalten() async {
        einstellung.an = false
        allesLoeschen()
        quelle.stoppen()
        await speichern(["on": false, "bis": NSNull(), "pause": NSNull()])
    }

    func dauer(_ d: StandortDauer) async {
        einstellung.dauer = d
        var t: [String: Any] = ["dur": d.rawValue]
        if einstellung.an {
            t["bis"] = Self.bisWert(d)
            einstellung.bis = StandortLogik.bis(d, jetzt: Date()).map { $0.timeIntervalSince1970 * 1000 }
        }
        await speichern(t)
    }

    func neueFreunde(_ g: StandortGenauigkeit) async {
        einstellung.neueFreunde = g
        await speichern(["nf": g.rawValue])
    }

    func genauigkeit(_ g: StandortGenauigkeit, fuer u: String) async {
        einstellung.je[u] = g
        await speichern(["je": [u: g.rawValue]])
    }

    func zeigen(_ an: Bool) async {
        einstellung.zeigen = an
        await speichern(["show": an])
    }

    /// Haken in „Wen du auf der Karte siehst“: zeigt eine (auch befristet) ausgeblendete Person sofort wieder bzw. blendet dauerhaft aus
    func ausblenden(_ u: String) async {
        let neu = !istAusgeblendet(u)
        einstellung.ausgeblendetBis[u] = nil
        if neu { einstellung.ausgeblendet.insert(u) } else { einstellung.ausgeblendet.remove(u) }
        await speichern(["hid": [u: neu]])
    }

    /// Ausblenden mit Dauer aus dem Menü einer Person (Web frlHidSet, Ferdinand 20.12.2026): Zeitpunkt in ms, „Bis ich es ändere“ = true
    func ausblenden(_ u: String, dauer: AusblendDauer) async {
        einstellung.ausgeblendet.remove(u)
        einstellung.ausgeblendetBis[u] = nil
        if let b = dauer.bis(jetzt: Date()) {
            einstellung.ausgeblendetBis[u] = b
            await speichern(["hid": [u: Int64(b)]])
        } else {
            einstellung.ausgeblendet.insert(u)
            await speichern(["hid": [u: true]])
        }
    }

    func istAusgeblendet(_ u: String) -> Bool { einstellung.istAusgeblendet(u, jetzt: jetzt) }

    /// „ausgeblendet bis 21:40“ bzw. „bis Sa., 26.12.“ für die Liste; leer, wenn nicht befristet
    func ausgeblendetBisText(_ u: String) -> String {
        guard let b = einstellung.ausgeblendetBis[u], b > jetzt else { return "" }
        let d = Date(timeIntervalSince1970: b / 1000)
        return Calendar.current.isDateInToday(d) ? "ausgeblendet bis \(Self.uhr(b))"
            : "ausgeblendet bis \(d.formatted(.dateTime.weekday(.abbreviated).day().month(.twoDigits).locale(Locale(identifier: "de_DE"))))"
    }

    /// Kapsel im Menü einer Person: „Du teilst: Genau“ / „… · pausiert“ / „Du teilst nicht“
    func teilenText(_ u: String) -> (text: String, an: Bool) {
        StandortLogik.teilenText(einstellung, fuer: u, jetzt: jetzt)
    }

    func pausieren() async {
        if einstellung.pausiertBis(jetzt: jetzt) != nil {
            einstellung.pause = nil
            await speichern(["pause": NSNull()])
        } else {
            let bis = Date().addingTimeInterval(3600)
            einstellung.pause = bis.timeIntervalSince1970 * 1000
            allesLoeschen()
            await speichern(["pause": Timestamp(date: bis)])
        }
    }

    var pausiertBis: Double? { einstellung.pausiertBis(jetzt: jetzt) }
    var aktiv: Bool { einstellung.aktiv(jetzt: jetzt) }
    var nurUngefaehr: Bool { quelle.nurUngefaehr }

    func zusammenfassung() -> String {
        StandortLogik.zusammenfassung(einstellung, freunde: freunde, jetzt: jetzt) { Self.uhr($0) }
    }

    static func uhr(_ ms: Double) -> String {
        Date(timeIntervalSince1970: ms / 1000).formatted(date: .omitted, time: .shortened)
    }

    /// Zustimmung schon einmal gegeben (wie rp-frl-ok)
    var zugestimmt: Bool {
        get { UserDefaults.standard.bool(forKey: "rp-frl-ok-\(uid ?? "")") }
        set { UserDefaults.standard.set(newValue, forKey: "rp-frl-ok-\(uid ?? "")") }
    }

    /// Vorschau ohne Firebase (Startargument „-vorschau“, Bildvergleich mit der Web-App)
    func vorschau(uid: String, einstellung: StandortEinstellung, liste: [FreundPosition], ich: CLLocationCoordinate2D?) {
        self.uid = uid; self.einstellung = einstellung; self.liste = liste; self.ich = ich
        geladen = true; keineRegeln = false
    }
}
