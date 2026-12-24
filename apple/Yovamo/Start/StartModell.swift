import Foundation
import Observation
import FirebaseFirestore
import YovamoKern

/// Startseite je nach Lage (Web: 19b-willkommen.js, 19c-beobachter-start.js).
/// Nach mindestens 5 Std. Pause (oder beim ersten Öffnen) wählt die App Reise/Tag/Welt passend zur Lage
/// und zeigt dazu ein Element auf der Karte; sonst bleibt alles, wie es war („dort, wo ich aufgehört habe“).
@MainActor
@Observable
final class StartModell {
    private(set) var wahl: StartWahl?
    /// volle Reise der Wahl (Tag, Reise, Beobachter)
    let reise = ReiseModell()
    private(set) var wetter: Wetter.Stand?
    /// Titelbild und erstes Ziel je Reise (für „Die Welt“)
    private(set) var karten: [String: ReiseKarte] = [:]
    @ObservationIgnored private var schonGezeigt = false

    nonisolated struct ReiseKarte: Equatable, Sendable {
        var titelbild: String?
        var breite: Double?
        var laenge: Double?
        var ziele = 0
    }

    private static let verlassenKey = "rp-last-at"
    private static let gesehenKey = "rp-obsseen"
    private var jetzt: Double { Date().timeIntervalSince1970 * 1000 }

    // MARK: Pause merken

    static func verlassen() {
        guard !Beispielschutz.an else { return }
        UserDefaults.standard.set(Date().timeIntervalSince1970 * 1000, forKey: verlassenKey)
    }

    // MARK: „Gesehen“ je beobachteter Reise (nur im Gerät, wie rp-obsseen)

    static func gesehen(_ id: String) -> Double? {
        (UserDefaults.standard.dictionary(forKey: gesehenKey) as? [String: Double])?[id]
    }

    static func gesehenSetzen(_ id: String) {
        guard !Beispielschutz.an else { return }
        var d = UserDefaults.standard.dictionary(forKey: gesehenKey) as? [String: Double] ?? [:]
        d[id] = Date().timeIntervalSince1970 * 1000
        UserDefaults.standard.set(d, forKey: gesehenKey)
    }

    // MARK: Wählen

    /// Beim Öffnen/Zurückkommen: nur nach langer Pause (oder einmal beim ersten Start in dieser Sitzung ohne gemerkte Zeit)
    func pruefen(reisen: [ReiseKopf], uid: String, gewaehlt: String?, zwingen: Bool = false) -> StartWahl? {
        if Beispielschutz.an {   // Rundgang: Startseite der Beispielreise, ohne sich etwas zu merken
            guard !schonGezeigt else { return nil }
            schonGezeigt = true
            guard let w = StartLage.waehlen(reisen, ich: uid, heute: heuteSchluessel(), gewaehlt: gewaehlt) else { return nil }
            zeigen(w, reisen: reisen, uid: uid)
            return w
        }
        let v = UserDefaults.standard.object(forKey: Self.verlassenKey) as? Double
        if !zwingen {
            if schonGezeigt && !StartLage.nachPause(verlassen: v, jetzt: jetzt) { return nil }
            if !schonGezeigt && v != nil && !StartLage.nachPause(verlassen: v, jetzt: jetzt) { schonGezeigt = true; return nil }
        }
        schonGezeigt = true
        let heute = heuteSchluessel()
        guard let w = StartLage.waehlen(reisen, ich: uid, heute: heute, gewaehlt: gewaehlt) else { return nil }
        // Zeitpunkt nur einmal auswerten: bis zum nächsten Verlassen gilt die Lage als gezeigt
        UserDefaults.standard.set(jetzt, forKey: Self.verlassenKey)
        zeigen(w, reisen: reisen, uid: uid)
        return w
    }

    func zeigen(_ w: StartWahl, reisen: [ReiseKopf], uid: String) {
        wahl = w
        wetter = nil
        if w.modus != .welt, let k = reisen.first(where: { $0.id == w.id }) {
            if Beispielschutz.an { reise.vorschauStarten(BeispielNewYork.reise(heute: heuteSchluessel()), ich: uid, kopf: k); return }
            reise.starten(id: k.id, uid: uid, beobachter: k.istBeobachter(uid))
        }
        if w.modus == .welt { kartenLaden(StartLage.weltReisen(reisen, ich: uid, heute: heuteSchluessel())) }
    }

    func schliessen() {
        if let w = wahl, w.modus == .folge || w.modus == .zurueck { Self.gesehenSetzen(w.id) }
        wahl = nil
    }

    /// Wetter am Ziel von heute nachladen (nur „folge“ und nur, wenn der Reisende den Ort zeigt)
    func wetterLaden(_ r: Reise) async {
        guard FirebaseStart.an, wahl?.modus == .folge, Beobachten.sicht(r).ort,
              let z = Beobachten.ziel(r, heute: heuteSchluessel(), jetzt: jetzt), let la = z.breite, let lo = z.laenge else { return }
        let s = await Wetter.shared.stand(breite: la, laenge: lo)
        if wahl?.modus == .folge { wetter = s }
    }

    /// Reise-Dokumente einmal lesen: Titelbild + Lage des ersten Ziels (Globus dreht sich zur Karte vorn)
    private func kartenLaden(_ l: [ReiseKopf]) {
        guard FirebaseStart.an else { return }
        for k in l.prefix(20) where karten[k.id] == nil {
            karten[k.id] = ReiseKarte(ziele: k.ziele.count)
            Firestore.firestore().collection("trips").document(k.id).getDocument { [weak self] s, _ in
                let text = s?.data()?["json"] as? String
                MainActor.assumeIsolated {
                    guard let self, let text, let r = try? Reise(id: k.id, jsonText: text) else { return }
                    let z = r.ziele.first { $0.breite != nil && $0.laenge != nil }
                    let ph = r.roh["cover"]?["ph"]?.text
                    self.karten[k.id] = ReiseKarte(titelbild: ph?.isEmpty == false ? ph : nil, breite: z?.breite, laenge: z?.laenge,
                                                   ziele: r.ziele.filter { !$0.name.isEmpty }.count)
                }
            }
        }
    }

    #if DEBUG
    /// Vorschau ohne Firebase (Startargument „-vorschau“, Bildvergleich mit der Web-App)
    func vorschau(_ w: StartWahl, reise r: Reise?, ich: String, wetter: Wetter.Stand? = nil, karten: [String: ReiseKarte] = [:]) {
        schonGezeigt = true
        wahl = w
        if let r { reise.vorschauStarten(r, ich: ich) }
        self.wetter = wetter
        self.karten = karten
    }
    #endif
}
