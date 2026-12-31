import SwiftUI
import Observation
import CoreLocation
import MapKit
import UIKit
import AVFoundation
import AudioToolbox
import YovamoKern

/// Navigation in der App (Web 15-blatt-navigation.js: navPreview/navStart). Ferdinand 14.12.2026: „Alles selbst wie in der Web-App“.
/// Ein gemeinsames Modell: Vorschau (Arten, bis zu 3 Wege, Wegoptionen, Los) und später die Führung.
/// Wege: Valhalla (FOSSGIS), Rückfall OSRM – höchstens eine Anfrage gleichzeitig, mindestens 1 s Abstand (Betreiber-Regel).
@MainActor
@Observable
final class NavigationModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: NavigationModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = NavigationModell()
    private static let beispiel = NavigationModell()

    struct Ziel: Identifiable, Equatable {
        let id: String
        let name: String
        let lage: Lage
        /// Ort der Reise (für Abhaken am Ziel), sonst nil
        var ortId: String?
    }

    /// Vorschau offen für dieses Ziel
    var ziel: Ziel?
    /// Auto: Mautstraßen/Autobahnen meiden je Ziel-Ort (Routenoptionen der Etappe, Web carAvoid(N.pref)); setzt die Karte
    @ObservationIgnored var meidenFuer: ((String) -> String)?
    var art: Navigation.Art = .zuFuss
    /// ÖPNV gewählt (Web navPvModes „oepnv“): Verbindungen von Transitous statt Weg
    private(set) var oepnv = false
    private(set) var verbindungen: [OEPNV.Verbindung]?
    var verbindungWahl = 0
    private(set) var oepnvLaedt = false
    private(set) var oepnvFehler: String?
    /// laufende Führung entlang einer Verbindung (Linien farbig zeichnen, keine Neuberechnung)
    private(set) var fuehrungVerbindung: OEPNV.Verbindung?
    private(set) var wege: [Navigation.Art: [Navigation.Weg]] = [:]
    var gewaehlt: [Navigation.Art: Int] = [:]
    private(set) var laedt: Set<Navigation.Art> = []
    private(set) var fehler: [Navigation.Art: String] = [:]
    private(set) var start: Lage?
    private(set) var standortFehlt = false
    var optionen = Navigation.Optionen()

    // Führung (Web navStart/navProgress)
    private(set) var laeuft = false
    private(set) var fuehrung: Navigation.Weg?
    private(set) var fortschritt: Navigation.Fortschritt?
    private(set) var richtung: Double = 0
    private(set) var angekommen = false
    @ObservationIgnored private var ab = 0
    @ObservationIgnored private var abseitsSeit: Date?
    @ObservationIgnored private var neuBerechnet = Date.distantPast
    @ObservationIgnored private var fuehrungsZiel: Ziel?
    /// Gemerktes am Weg (Web navNear): höchstens 6, Tipp = als Zwischenstopp
    private(set) var amWeg: [Navigation.AmWeg] = []
    @ObservationIgnored private var kandidaten: [Navigation.AmWeg] = []
    @ObservationIgnored private var zwischen: [Lage] = []
    /// Ton: 0 Stumm · 1 Hinweiston · 2 Ansagen (Web rp-navsnd, je Gruppe „car“ / „o“; Standard Auto an, sonst stumm)
    private(set) var ton = 0
    @ObservationIgnored private var gesagt: [Int: Int] = [:]
    @ObservationIgnored private var ankunftGesagt = false
    @ObservationIgnored private let sprecher = AVSpeechSynthesizer()
    @ObservationIgnored private let ansageEnde = AnsageEnde()
    /// Ansagen, die noch auf die Ton-Sitzung warten
    @ObservationIgnored private var ansagenOffen = 0

    @ObservationIgnored private let quelle = StandortQuelle()
    @ObservationIgnored private var letzteAnfrage = Date.distantPast
    @ObservationIgnored private var pauseBis = Date.distantPast
    @ObservationIgnored private var schlange: Task<Void, Never>?
    /// alle Weg-Anfragen nacheinander (FOSSGIS: nie parallel), auch die Tageswege der Karte
    @ObservationIgnored private var kette: Task<Void, Never>?

    private init() {
        optionenLesen()
        ansageEnde.fertig = { [weak self] in self?.ansageFertig() }
        sprecher.delegate = ansageEnde
        quelle.neu = { [weak self] l in
            guard let self else { return }
            let erst = self.start == nil
            self.start = Lage(breite: l.coordinate.latitude, laenge: l.coordinate.longitude)
            if erst, self.ziel != nil { self.allesLaden() }
            if l.course >= 0, l.speed > 0.6 { self.richtung = l.course }
            if self.laeuft { self.weiter() }
        }
        quelle.erlaubnisGeaendert = { [weak self] in
            guard let self else { return }
            self.standortFehlt = self.quelle.abgelehnt
            if self.ziel != nil { self.quelle.starten() }
        }
    }

    var verbindung: OEPNV.Verbindung? {
        guard oepnv, let v = verbindungen, !v.isEmpty else { return nil }
        return v[min(verbindungWahl, v.count - 1)]
    }

    var weg: Navigation.Weg? {
        if oepnv { return verbindung.map { Navigation.ausVerbindung($0) } }
        guard let a = wege[art], !a.isEmpty else { return nil }
        return a[min(gewaehlt[art] ?? 0, a.count - 1)]
    }

    // MARK: Vorschau

    /// Vorschau öffnen (Route an Stopp, Ortskarte, Suchtreffer, Haltestelle …)
    func vorschau(_ z: Ziel, art a: Navigation.Art? = nil) {
        wege = [:]; gewaehlt = [:]; fehler = [:]; laedt = []
        verbindungen = nil; verbindungWahl = 0; oepnvFehler = nil; oepnvLaedt = false
        if let a { art = a; oepnv = false }
        ziel = z
        standortFehlt = quelle.abgelehnt
        quelle.fragen()
        quelle.starten()
        if let l = quelle.letzter { start = Lage(breite: l.coordinate.latitude, laenge: l.coordinate.longitude) }
        if start != nil { allesLaden() }
    }

    func schliessen() {
        ziel = nil
        schlange?.cancel(); schlange = nil
        if !laeuft { quelle.stoppen() }
    }

    func oepnvWaehlen() {
        oepnv = true
        if verbindungen == nil { oepnvLaden() }
    }

    private func oepnvLaden() {
        guard let s = start, let z = ziel, !oepnvLaedt else { return }
        oepnvLaedt = true
        oepnvFehler = nil
        let url = OEPNV.anfrage(von: .init(breite: s.breite, laenge: s.laenge), nach: .init(breite: z.lage.breite, laenge: z.lage.laenge), zeit: Date())
        Task { [weak self] in
            let antwort = try? await URLSession.shared.data(from: url)
            guard let self, self.ziel == z else { return }
            self.oepnvLaedt = false
            if let antwort, (antwort.1 as? HTTPURLResponse)?.statusCode == 200, let v = try? OEPNV.verbindungen(aus: antwort.0) {
                self.verbindungen = v
                if v.isEmpty { self.oepnvFehler = "Keine Verbindung gefunden" }
            } else {
                self.oepnvFehler = "Fahrplan gerade nicht erreichbar"
            }
        }
    }

    func artWaehlen(_ a: Navigation.Art) {
        oepnv = false
        art = a
        if wege[a] == nil { laden(a) }
    }

    func optionSetzen(_ k: String, _ an: Bool) {
        optionen.setzen(k, an)
        optionenSichern()
        wege[art] = nil
        laden(art)
    }

    /// Gewählte Art zuerst, dann die anderen (für die Dauer am Umschalter)
    private func allesLaden() {
        laden(art)
        for a in Navigation.Art.allCases where a != art { laden(a) }
        oepnvLaden()
    }

    private func laden(_ a: Navigation.Art) {
        guard let s = start, let z = ziel, !laedt.contains(a) else { return }
        laedt.insert(a)
        fehler[a] = nil
        let vorher = schlange
        let o = optionen
        schlange = Task { [weak self] in
            await vorher?.value
            guard let self, !Task.isCancelled, self.ziel == z else { self?.laedt.remove(a); return }
            let w = await self.holen(a, punkte: [s, z.lage], optionen: o)
            guard self.ziel == z else { return }
            self.laedt.remove(a)
            if w.isEmpty { self.fehler[a] = "Kein Weg gefunden" } else { self.wege[a] = w }
        }
    }

    /// Tageswege der Karte (Web legRoute): ein Weg über dieselbe Quelle wie die Navigation, hinter allen laufenden Anfragen
    func wegHolen(_ a: Navigation.Art, punkte: [Lage], meiden: String = "") async -> Navigation.Weg? {
        let vorher = kette, o = optionen
        let t = Task { [weak self] () -> Navigation.Weg? in
            await vorher?.value
            guard let self else { return nil }
            return await self.holen(a, punkte: punkte, optionen: o, meiden: meiden).first
        }
        kette = Task { _ = await t.value }
        return await t.value
    }

    /// Valhalla, sonst OSRM (Web navRoutes)
    private func holen(_ a: Navigation.Art, punkte: [Lage], optionen: Navigation.Optionen, meiden m: String? = nil) async -> [Navigation.Weg] {
        // ohne Angabe: Routenoptionen der Etappe zum aktuellen Ziel (nur Auto); unterwegs ist die Vorschau zu, dann gilt das Ziel der Führung
        let meiden = m ?? (a == .auto ? (ziel ?? fuehrungsZiel).flatMap { z in meidenFuer?(z.id) } ?? "" : "")
        if Date() >= pauseBis, let u = Navigation.valhallaAdresse(art: a, punkte: punkte, optionen: optionen, meiden: meiden) {
            await abstand()
            if let d = await abrufen(u, zeit: 7) {
                let w = Navigation.valhallaLesen(d.0)
                if !w.isEmpty { return w }
                if d.1 != 400 { pauseBis = Date().addingTimeInterval(300) }
            } else {
                pauseBis = Date().addingTimeInterval(300)
            }
        }
        guard let u = Navigation.osrmAdresse(art: a, punkte: punkte, meiden: meiden) else { return [] }
        await abstand()
        guard let d = await abrufen(u, zeit: 10), let w = Navigation.osrmLesen(d.0) else { return [] }
        return [w]
    }

    private func abstand() async {
        // Platz vor dem Warten belegen: sonst warten zwei Anfragen gleich lang und gehen zusammen hinaus
        let jetzt = Date(), dran = max(jetzt, letzteAnfrage.addingTimeInterval(1.1))
        letzteAnfrage = dran
        if dran > jetzt { try? await Task.sleep(for: .seconds(dran.timeIntervalSince(jetzt))) }
    }

    private func abrufen(_ u: URL, zeit: Double) async -> (Data, Int)? {
        var r = URLRequest(url: u, timeoutInterval: zeit)
        r.setValue(Wetter.userAgent, forHTTPHeaderField: "User-Agent")
        guard let antwort = try? await URLSession.shared.data(for: r) else { return nil }
        let code = (antwort.1 as? HTTPURLResponse)?.statusCode ?? 0
        return (antwort.0, code)
    }

    // MARK: Führung

    /// Los: gewählten Weg führen; Vorschau schließt
    func los(gemerkt: [Navigation.AmWeg] = []) {
        guard let w = weg, let z = ziel else { return }
        fuehrungVerbindung = oepnv ? verbindung : nil
        if oepnv { art = .zuFuss }
        kandidaten = gemerkt.filter { $0.id != z.ortId }
        zwischen = []
        fuehrung = w
        fuehrungsZiel = z
        ab = 0; abseitsSeit = nil; angekommen = false
        gesagt = [:]; ankunftGesagt = false
        ton = Self.tonLesen(art)
        laeuft = true
        ziel = nil
        quelle.genau(true)
        quelle.starten()
        UIApplication.shared.isIdleTimerDisabled = true
        amWegSuchen()
        weiter()
    }

    /// Art für „Ankunft teilen“
    var geteilteArt: String { Navigation.geteilteArt(art, verbindung: fuehrungVerbindung != nil) }

    func beenden() {
        AnkunftTeilen.shared.ende(ziel: fuehrungName, art: geteilteArt, eta: ankunftMs, angekommen: angekommen)
        sprecher.stopSpeaking(at: .immediate)
        TonSitzung.beenden()
        laeuft = false
        fuehrung = nil; fortschritt = nil; fuehrungsZiel = nil; fuehrungVerbindung = nil
        amWeg = []; kandidaten = []; zwischen = []
        angekommen = false
        quelle.genau(false)
        quelle.stoppen()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    var fuehrungName: String { fuehrungsZiel?.name ?? "" }
    var fuehrungOrt: String? { fuehrungsZiel?.ortId }

    /// Restzeit anteilig nach Reststrecke
    var restSekunden: Double {
        guard let w = fuehrung, let f = fortschritt, w.meter > 0 else { return 0 }
        return w.sekunden * min(1, f.restMeter / w.meter)
    }

    /// Ankunftszeit in ms, auf die Minute gerundet (Web navShEta)
    var ankunftMs: Double {
        ((Date().timeIntervalSince1970 + restSekunden) / 60).rounded() * 60_000
    }

    /// angezeigte Lage in der Führung: auf den Weg gezogen (Glättung), sonst roh
    var anzeigeLage: Lage? {
        guard let s = start else { return nil }
        guard laeuft, let w = fuehrung, let f = fortschritt else { return s }
        return Navigation.aufWeg(w, lage: s, index: f.index)
    }

    var naechsterSchritt: Navigation.Schritt? {
        guard let w = fuehrung, let i = fortschritt?.schritt, i < w.schritte.count else { return nil }
        return w.schritte[i]
    }

    private func weiter() {
        guard laeuft, let w = fuehrung, let s = start else { return }
        let f = Navigation.fortschritt(w, lage: s, ab: ab)
        fortschritt = f
        ab = f.abseits < 50 ? f.index : ab
        zwischen.removeAll { $0.entfernung(s) < 40 }
        AnkunftTeilen.shared.nachfuehren(ziel: fuehrungName, art: geteilteArt, eta: ankunftMs, angekommen: f.angekommen)
        if f.angekommen {
            angekommen = true
            if !ankunftGesagt { ankunftGesagt = true; sagen("Du hast dein Ziel erreicht: \(fuehrungName)", stufe: 2) }
            return
        }
        if let i = f.schritt, i < w.schritte.count,
           let a = Navigation.ansage(w.schritte[i], meterBis: f.meterBisSchritt, art: art, gesagt: gesagt[i] ?? 0) {
            gesagt[i] = a.stufe
            sagen(a.text, stufe: a.stufe)
        }
        // weiter als 50 m abseits für 8 s → neu berechnen (höchstens alle 20 s)
        if f.abseits > 50 && fuehrungVerbindung == nil {
            if abseitsSeit == nil { abseitsSeit = Date() }
            if let a = abseitsSeit, Date().timeIntervalSince(a) > 8, Date().timeIntervalSince(neuBerechnet) > 20, let z = fuehrungsZiel {
                neuBerechnet = Date()
                let o = optionen, art = self.art, stopps = zwischen
                Task { [weak self] in
                    guard let self else { return }
                    let neu = await self.holen(art, punkte: [s] + stopps + [z.lage], optionen: o)
                    // inzwischen anderes Ziel, beendet oder Zwischenstopp dazu: dieser Weg gilt nicht mehr
                    guard self.laeuft, self.fuehrungsZiel == z, self.zwischen.allSatisfy({ stopps.contains($0) }), let n = neu.first else { return }
                    self.fuehrung = n; self.ab = 0; self.abseitsSeit = nil; self.gesagt = [:]
                    self.amWegSuchen()
                    self.weiter()
                }
            }
        } else {
            abseitsSeit = nil
        }
    }

    // MARK: Gemerktes am Weg

    private func amWegSuchen() {
        guard let w = fuehrung, let z = fuehrungsZiel, fuehrungVerbindung == nil else { amWeg = []; return }
        amWeg = Navigation.amWeg(w, orte: kandidaten, art: art, ziel: z.lage)
    }

    /// Umweg grob: hin und zurück vom Weg mit der Geschwindigkeit der Art
    func umwegMinuten(_ o: Navigation.AmWeg) -> Int {
        let v: Double = art == .auto ? 11 : art == .rad ? 4.5 : 1.3
        return max(1, Int((2 * o.abstand / v / 60).rounded()))
    }

    /// Ort als Zwischenstopp einfügen (Web navNearAdd): Weg über den Ort neu berechnen
    func zwischenstopp(_ id: String) {
        guard let o = amWeg.first(where: { $0.id == id }), let s = start, let z = fuehrungsZiel else { return }
        zwischen.append(o.lage)
        kandidaten.removeAll { $0.id == id }
        amWeg.removeAll { $0.id == id }
        let pts = [s] + zwischen + [z.lage], o2 = optionen, a = art
        Task { [weak self] in
            guard let self else { return }
            let neu = await self.holen(a, punkte: pts, optionen: o2)
            guard self.laeuft, self.fuehrungsZiel == z, let n = neu.first else { return }
            self.fuehrung = n; self.ab = 0; self.gesagt = [:]
            self.amWegSuchen()
            self.weiter()
        }
    }

    // MARK: Ton (Web navSnd)

    private static func tonGruppe(_ a: Navigation.Art) -> String { a == .auto ? "car" : "o" }

    private static func tonLesen(_ a: Navigation.Art) -> Int {
        let d = UserDefaults.standard.dictionary(forKey: "rp-navsnd") as? [String: Int] ?? [:]
        if let v = d[tonGruppe(a)], (0...2).contains(v) { return v }
        return a == .auto ? 2 : 0
    }

    /// Stumm → Hinweiston → Ansagen → Stumm; sagt kurz, was gilt
    func tonWeiter() {
        ton = (ton + 1) % 3
        var d = UserDefaults.standard.dictionary(forKey: "rp-navsnd") as? [String: Int] ?? [:]
        d[Self.tonGruppe(art)] = ton
        UserDefaults.standard.set(d, forKey: "rp-navsnd")
        if ton == 1 { AudioServicesPlaySystemSound(1057) }
        else if ton == 2 { sprechen("Ansagen an") }
        else { sprecher.stopSpeaking(at: .immediate) }
    }

    /// Hinweis ausgeben: Ansage (Stufe 2) bzw. Ton (Stufe 1 = ein Ton, „Jetzt“/Ankunft = zwei)
    private func sagen(_ text: String, stufe: Int) {
        guard ton > 0, UIApplication.shared.applicationState == .active else { return }
        if ton == 2 { sprechen(text) }
        else {
            AudioServicesPlaySystemSound(1057)
            if stufe == 2 { Task { try? await Task.sleep(for: .milliseconds(220)); AudioServicesPlaySystemSound(1057) } }
        }
    }

    private func sprechen(_ text: String) {
        sprecher.stopSpeaking(at: .immediate)
        // Sitzung nicht auf dem Hauptthread (Xcode „AVAudioSession Hang Risk“, Leistung/TonSitzung.swift), dann sprechen
        ansagenOffen += 1
        Task {
            defer { ansagenOffen -= 1 }
            try? await TonSitzung.aktivieren(.playback, modus: .voicePrompt, optionen: [.duckOthers, .interruptSpokenAudioAndMixWithOthers])
            let u = AVSpeechUtterance(string: text)
            u.voice = AVSpeechSynthesisVoice(language: "de-DE")
            sprecher.speak(u)
        }
    }

    /// Nach jeder Ansage die Ton-Sitzung freigeben: Solange sie aktiv ist, bleibt Musik leise (`duckOthers`) und ein Podcast angehalten
    /// (`interruptSpokenAudioAndMixWithOthers`) – vorher von der ersten Ansage bis zum Ende der Navigation
    private func ansageFertig() {
        guard ansagenOffen == 0, !sprecher.isSpeaking, !SprachSpieler.shared.spielt else { return }
        TonSitzung.beenden()
    }

    // MARK: Optionen (Web rp-navopt)

    private func optionenLesen() {
        let d = UserDefaults.standard.dictionary(forKey: "rp-navopt") as? [String: Bool] ?? [:]
        for (k, v) in d { optionen.setzen(k, v) }
    }

    private func optionenSichern() {
        var d: [String: Bool] = [:]
        for k in ["ws", "wh", "bq", "bh"] where optionen.an(k) { d[k] = true }
        UserDefaults.standard.set(d, forKey: "rp-navopt")
    }

    // MARK: Andere App

    func inAppleKarten() {
        guard let z = ziel else { return }
        let item = MKMapItem(location: CLLocation(latitude: z.lage.breite, longitude: z.lage.laenge), address: nil)
        item.name = z.name
        var modus = switch art {
        case .zuFuss: MKLaunchOptionsDirectionsModeWalking
        case .rad: MKLaunchOptionsDirectionsModeCycling
        case .auto: MKLaunchOptionsDirectionsModeDriving
        }
        if oepnv { modus = MKLaunchOptionsDirectionsModeTransit }
        _ = item.openInMaps(launchOptions: [MKLaunchOptionsDirectionsModeKey: modus])
    }
}

/// Meldet das Ende jeder Ansage (gesprochen oder abgebrochen)
private final class AnsageEnde: NSObject, AVSpeechSynthesizerDelegate {
    var fertig: (() -> Void)?
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didFinish u: AVSpeechUtterance) { melden() }
    nonisolated func speechSynthesizer(_ s: AVSpeechSynthesizer, didCancel u: AVSpeechUtterance) { melden() }
    nonisolated private func melden() { Task { @MainActor in self.fertig?() } }
}
