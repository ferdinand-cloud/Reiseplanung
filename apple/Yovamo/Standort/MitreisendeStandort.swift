import SwiftUI
import Observation
import CoreLocation
import UIKit
import FirebaseFirestore
import YovamoKern

/// Standort mit Mitreisenden teilen (Web: locShare/locSync/drawLocs/setGhost in src/teile/07-ziele-suche.js).
/// Ferdinand 14.12.2026: wie die Web-App, aber vor dem ersten Teilen einmal ein Hinweis; Privatsphäre-Knopf im Kartenmenü.
/// - Schreiben: `trips/{id}/loc/{ich}` für jede laufende gemeinsame Reise (MitreisendeLogik.ziele), nur bei offener App.
/// - Lesen: Horcher auf `trips/{aktuelle Reise}/loc`, andere Personen, höchstens 45 Min. alt.
/// - Privatsphäre-Modus („rp-ghost-<uid>“, wie Web localStorage): nichts teilen, eigene Einträge löschen;
///   gilt auch als Hauptschalter für „Standort mit Freunden“.
@MainActor
@Observable
final class MitreisendeStandort {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: MitreisendeStandort { Beispielschutz.an ? beispiel : echt }
    private static let echt = MitreisendeStandort()
    private static let beispiel = MitreisendeStandort()

    /// Positionen der anderen in der aktuellen Reise
    private(set) var liste: [MitreisendeLogik.Position] = []
    /// Privatsphäre-Modus an
    private(set) var geist = false
    /// Hinweis vor dem ersten Teilen zeigen
    var hinweis = false
    /// Meldung unten (Privatsphäre an/aus, Tipp auf eine Person)
    var meldung: UntenMeldung?
    /// eigener Standort, solange geteilt wird (für „Meinen Standort zeigen“)
    private(set) var ich: CLLocationCoordinate2D?
    private(set) var uid: String?

    @ObservationIgnored private var reisen: [ReiseKopf] = []
    @ObservationIgnored private var lesenId: String?
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private let quelle = StandortQuelle()
    @ObservationIgnored private var stand = MitreisendeLogik.Stand()
    @ObservationIgnored private var takt: Task<Void, Never>?
    @ObservationIgnored private var vorn = true
    @ObservationIgnored private var beobachter: [NSObjectProtocol] = []

    private init() {
        quelle.neu = { [weak self] l in
            guard let self else { return }
            self.ich = l.coordinate
            self.senden()
        }
        quelle.erlaubnisGeaendert = { [weak self] in self?.ortung() }
        let nc = NotificationCenter.default
        beobachter.append(nc.addObserver(forName: UIApplication.didEnterBackgroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.vorn = false; self?.ortung() }
        })
        beobachter.append(nc.addObserver(forName: UIApplication.willEnterForegroundNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.vorn = true; self?.ortung(); self?.senden(erzwingen: true) }
        })
    }

    private var db: FirebaseFirestore.Firestore { Firestore.firestore() }
    private var jetzt: Double { Date().timeIntervalSince1970 * 1000 }
    private static func geistSchluessel(_ u: String) -> String { "rp-ghost-\(u)" }
    private var hinweisSchluessel: String { "rp-loc-ok-\(uid ?? "")" }

    /// Privatsphäre-Modus einer Person (auch für FreundeStandort)
    static func geistAn(_ u: String?) -> Bool {
        guard let u, !u.isEmpty else { return false }
        return UserDefaults.standard.string(forKey: geistSchluessel(u)) == "1"
    }

    /// Reisen, an die gerade geteilt wird
    var ziele: [String] {
        guard let u = uid else { return [] }
        return MitreisendeLogik.ziele(reisen, uid: u)
    }

    // MARK: Start

    /// Von der Karte bei jeder Änderung der Reisen-Liste und der gewählten Reise aufgerufen
    func aktualisieren(uid: String, reisen: [ReiseKopf], aktuell: String?) {
        guard FirebaseStart.an, !uid.isEmpty else { return }
        if self.uid != uid {
            stoppen()
            self.uid = uid
            geist = Self.geistAn(uid)
            takt = Task { [weak self] in
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(300))
                    self?.senden(erzwingen: true)
                }
            }
        }
        self.reisen = reisen
        lesen(aktuell.flatMap { id in reisen.first { $0.id == id && $0.gemeinsamMitBeobachtern } }?.id)
        if !ziele.isEmpty, !geist, !UserDefaults.standard.bool(forKey: hinweisSchluessel) { hinweis = true }
        ortung()
    }

    func stoppen() {
        horcher?.remove(); horcher = nil; lesenId = nil
        takt?.cancel(); takt = nil
        quelle.stoppen()
        liste = []; ich = nil; uid = nil; reisen = []; hinweis = false
        stand = MitreisendeLogik.Stand()
    }

    /// Antwort auf den Hinweis vor dem ersten Teilen
    func hinweisBeantwortet(teilen: Bool) {
        UserDefaults.standard.set(true, forKey: hinweisSchluessel)
        hinweis = false
        if teilen {
            quelle.fragen()
            ortung()
        } else {
            geistSetzen(true, leise: true)
        }
    }

    /// Ortung nur, solange geteilt wird, die App vorn ist, der Hinweis beantwortet und die Erlaubnis da ist
    private func ortung() {
        let soll = !geist && vorn && !ziele.isEmpty && UserDefaults.standard.bool(forKey: hinweisSchluessel)
        if soll && quelle.erlaubt { quelle.starten() } else { quelle.stoppen() }
    }

    // MARK: Privatsphäre

    func geistSetzen(_ an: Bool, leise: Bool = false) {
        guard let u = uid else { return }
        UserDefaults.standard.set(an ? "1" : "0", forKey: Self.geistSchluessel(u))
        geist = an
        if an {
            loeschen()
            if !leise { meldung = UntenMeldung("Privatsphäre-Modus an – dein Standort wird nicht geteilt", symbol: "eye.slash") }
        } else {
            UserDefaults.standard.set(true, forKey: hinweisSchluessel)
            quelle.fragen()
            if !leise {
                meldung = UntenMeldung(ziele.isEmpty ? "Privatsphäre-Modus aus"
                                                    : "Dein Standort wird wieder mit Mitreisenden und Beobachtern geteilt", symbol: "location")
            }
        }
        ortung()
        if !an { senden(erzwingen: true) }
        FreundeStandort.shared.privatsphaereGeaendert()
    }

    /// Eigenen Standort in ALLEN geteilten Reisen löschen, auch in beendeten (Web locWipe, 31.12.2026):
    /// vorher nur in laufenden, der letzte genaue Punkt blieb sonst in der alten Reise liegen
    private func loeschen() {
        guard !Beispielschutz.an else { return }
        guard let u = uid else { return }
        let alle = Set(ziele).union(reisen.filter { $0.gemeinsamMitBeobachtern && !$0.beobachter.contains(u) }.map(\.id))
        for g in alle { db.collection("trips").document(g).collection("loc").document(u).delete() }
        stand = MitreisendeLogik.Stand()
    }

    // MARK: Schreiben

    private func senden(erzwingen: Bool = false) {
        guard !Beispielschutz.an else { return }
        guard let u = uid, !geist, vorn, let l = quelle.letzter else { return }
        let ziele = self.ziele
        guard !ziele.isEmpty, UserDefaults.standard.bool(forKey: hinweisSchluessel) else { return }
        let la = l.coordinate.latitude, lo = l.coordinate.longitude, t = jetzt
        guard MitreisendeLogik.senden(stand: stand, breite: la, laenge: lo, jetzt: t, erzwingen: erzwingen) else { return }
        stand.zeit = t; stand.breite = la; stand.laenge = lo
        let name = ProfilLader.shared.name(u)
        for g in ziele {
            // je Reise neu gebaut: jedes Wörterbuch geht einzeln an Firestore (Swift 6 „sending“)
            let d = MitreisendeLogik.eintrag(breite: la, laenge: lo, genauigkeit: l.horizontalAccuracy, jetzt: t, name: name)
            db.collection("trips").document(g).collection("loc").document(u).setData(d)
        }
    }

    // MARK: Lesen

    private func lesen(_ reise: String?) {
        guard reise != lesenId else { return }
        horcher?.remove(); horcher = nil
        lesenId = reise
        liste = []
        guard let reise, let ich = uid else { return }
        horcher = db.collection("trips").document(reise).collection("loc").addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self, self.lesenId == reise else { return }
                if f != nil { self.liste = []; return }
                let t = self.jetzt
                self.liste = (s?.documents ?? []).filter { $0.documentID != ich }
                    .compactMap { MitreisendeLogik.position(uid: $0.documentID, daten: $0.data(), jetzt: t) }
                for p in self.liste { ProfilLader.shared.beobachten(p.uid) }
            }
        }
    }

    /// Sichtbare Positionen (alte nach 45 Min. ausblenden, auch ohne neuen Schnappschuss)
    func sichtbar(jetzt: Double) -> [MitreisendeLogik.Position] {
        liste.filter { jetzt - $0.um <= 45 * 60_000 }
    }

    /// Tipp auf eine Person (Web: „Anna war hier · vor 5 Min.“)
    func getippt(_ uid: String) {
        guard let p = liste.first(where: { $0.uid == uid }) else { return }
        let n = ProfilLader.shared.name(p.uid)
        meldung = UntenMeldung("\(n.isEmpty ? p.name : n) war hier · \(MitreisendeLogik.vor(p.um, jetzt: jetzt))", symbol: "location")
    }
}

extension ReiseKopf {
    /// Andere können dort Standorte teilen (Mitglieder > 1 oder Beobachter)
    var gemeinsamMitBeobachtern: Bool { mitglieder.count > 1 || !beobachter.isEmpty }
}

/// Lila Kreis mit Profilbild oder Anfangsbuchstabe und Name daneben (Web drawLocs)
struct MitreisenderMarke: View {
    let position: MitreisendeLogik.Position
    /// weitere Mitreisende an derselben Stelle: Zahl am Kreis und „Anna +1“ (Ferdinand 16.12.2026)
    var weitere: Int = 0

    var body: some View {
        let n = ProfilLader.shared.name(position.uid)
        let name = n.isEmpty ? position.name : n
        let alt = position.alt(jetzt: Date().timeIntervalSince1970 * 1000)
        // Kreis sitzt mittig auf der Lage, der Name steht rechts daneben (außerhalb des Rahmens)
        ZStack {
            Circle().fill(Self.lila.opacity(0.18)).frame(width: 34, height: 34)
            Circle().fill(Self.lila).frame(width: 26, height: 26)
                .overlay(Circle().stroke(.white, lineWidth: 2.5))
            if ProfilLader.shared.profil(position.uid)?.bild != nil {
                ProfilBild(uid: position.uid, groesse: 21)
            } else {
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
            }
        }
        .frame(width: 34, height: 34)
        .overlay(alignment: .topTrailing) {
            if weitere > 0 {
                Text("\(weitere + 1)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Farbe.aufAkzent)
                    .frame(minWidth: 18, minHeight: 18)
                    .akzentFlaeche(Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .offset(x: 6, y: -6)
            }
        }
        .overlay(alignment: .leading) {
            Text(weitere > 0 ? "\(name) +\(weitere)" : name)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .shadow(color: Color(.systemBackground), radius: 1.5)
                .lineLimit(1)
                .fixedSize()
                .offset(x: 38)
        }
        .opacity(alt ? 0.6 : 1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(name), \(MitreisendeLogik.vor(position.um, jetzt: Date().timeIntervalSince1970 * 1000))")
    }

    static let lila = Color(hex: 0xAF52DE)
}

extension View {
    /// An die Karte hängen: startet Teilen/Lesen für die Reisen-Liste und zeigt Hinweis und Meldungen
    func mitreisendeStandort(uid: String, reisen: [ReiseKopf], aktuell: String?) -> some View {
        modifier(MitreisendeStandortModifier(uid: uid, reisen: reisen, aktuell: aktuell))
    }
}

private struct MitreisendeStandortModifier: ViewModifier {
    let uid: String
    let reisen: [ReiseKopf]
    let aktuell: String?

    func body(content: Content) -> some View {
        @Bindable var m = MitreisendeStandort.shared
        content
            .task(id: "\(uid)|\(aktuell ?? "")|\(reisen.map { "\($0.id):\($0.mitglieder.count):\($0.beobachter.count):\($0.start):\($0.ende)" }.joined(separator: ","))") {
                MitreisendeStandort.shared.aktualisieren(uid: uid, reisen: reisen, aktuell: aktuell)
            }
            .alert("Standort mit Mitreisenden teilen?", isPresented: $m.hinweis) {
                Button("Teilen") { MitreisendeStandort.shared.hinweisBeantwortet(teilen: true) }
                Button("Nicht teilen", role: .cancel) { MitreisendeStandort.shared.hinweisBeantwortet(teilen: false) }
            } message: {
                Text("Solange eine gemeinsame Reise läuft, sehen Mitreisende und Beobachter auf der Karte, wo du gerade bist – nur bei offener App. Im Kartenmenü schaltest du das mit „Privatsphäre“ jederzeit aus.")
            }
            .untenMeldung($m.meldung)
    }
}
