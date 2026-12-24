import SwiftUI
import Observation
import FirebaseAuth
import YovamoKern

// Rundgang „Was kann Yovamo?“ (Skript freigegeben von Ferdinand 24.12.2026, nur iPhone-App). Texte und Wege: Kern `Rundgang`.
// Ablauf: Story-Karten liegen über der App (`karten`). „Selbst ausprobieren“ zeigt echte Seiten mit der Beispielreise. Dafür
// baut `Wurzel` die normale App ab (`appWeg`), erst danach geht der Schreibschutz an; zurück in umgekehrter Reihenfolge.
// So lesen nie Beispiel- und Kontoseiten gleichzeitig dieselben Modelle.

@Observable
final class RundgangModell {
    static let shared = RundgangModell()

    enum Phase: Equatable {
        case zu
        case karten
        /// leere Fläche, während App und Beispiel tauschen
        case wechsel
        case probe(Rundgang.Ziel)
        /// „Beispielreise weiter ansehen“
        case frei
        /// echte Reise, zu der jemand eingeladen hat (ohne Beispieldaten)
        case einladung(ReiseKopf)
    }

    /// Was die App nach dem Rundgang öffnet
    enum Danach: Equatable { case neueReise, hilfe }

    private(set) var phase: Phase = .zu
    var stand: Rundgang.Stand { didSet { if merken { UserDefaults.standard.set(stand.daten, forKey: Self.schluessel) } } }
    /// Seiten der App sind abgebaut (Beispielreise war oder ist offen)
    private(set) var appWeg = false
    var danach: Danach?
    /// eigene Reisen vorhanden: dann keine Beispielreise mehr zum freien Ansehen
    private(set) var hatReise = false
    @ObservationIgnored private(set) var eingeladen: ReiseKopf?
    @ObservationIgnored private var ausHilfe = false
    /// Vorschau und Oberflächentests merken sich nichts
    @ObservationIgnored private let merken = Vorschau.name == nil

    private static let schluessel = "rp-rundgang"
    private static let gesehen = "rp-rundgang-gesehen"

    private init() {
        stand = Rundgang.Stand.lesen(Vorschau.name == nil ? UserDefaults.standard.data(forKey: Self.schluessel) : nil) ?? Rundgang.Stand()
    }

    var offen: Bool { phase != .zu }

    /// `ausHilfe`: danach wieder Profil › Einstellungen › Hilfe und Info
    func oeffnen(ausHilfe: Bool = false, reisen: [ReiseKopf] = [], uid: String = "") {
        guard phase == .zu else { return }
        self.ausHilfe = ausHilfe
        hatReise = reisen.contains { !$0.istBeobachter(uid) }
        eingeladen = hatReise ? nil : reisen.first { $0.istBeobachter(uid) }
        let einladung = eingeladen.map {
            Rundgang.Einladung(reise: $0.id, name: ProfilLader.shared.name($0.besitzer), ziel: $0.ziele.first ?? "")
        }
        if stand.einladung?.reise != einladung?.reise { stand = Rundgang.Stand(einladung: einladung) } else { stand.neuWennFertig() }
        withAnimation(Bewegung.bereich) { phase = .karten }
    }

    /// Einmal nach der ersten Anmeldung (neue Konten); die erste Karte ist die Frage „Zeig mir, wie es geht“ / „Später“
    func nachAnmeldung(uid: String, reisen: [ReiseKopf]) {
        guard FirebaseStart.an, phase == .zu, danach == nil else { return }
        let gefragt = "rp-rundgang-gefragt-" + uid, d = UserDefaults.standard
        guard Rundgang.fragen(erstellt: Auth.auth().currentUser?.metadata.creationDate, jetzt: Date(),
                              schonGefragt: d.bool(forKey: gefragt), schonGesehen: d.bool(forKey: Self.gesehen)) else { return }
        d.set(true, forKey: gefragt)
        oeffnen(reisen: reisen, uid: uid)
    }

    // MARK: Karten

    func weiter() {
        if stand.karte == Rundgang.willkommen, merken { UserDefaults.standard.set(true, forKey: Self.gesehen) }
        stand.weiter()
    }

    // MARK: Beispielreise

    func ausprobieren(_ ziel: Rundgang.Ziel) {
        if let e = eingeladen, Self.echt(ziel) { tauschen(beispiel: false, zu: .einladung(e)) } else { tauschen(beispiel: true, zu: .probe(ziel)) }
    }

    /// Bei einer echten Einladung zeigt der Rundgang die echte Reise; nur die Mitteilungen kommen aus dem Beispiel
    private static func echt(_ z: Rundgang.Ziel) -> Bool {
        [.beobachterStart, .beobachterTag, .beobachterFoto, .beobachterMerken].contains(z)
    }

    func frei() { tauschen(beispiel: true, zu: .frei) }

    func zuDenKarten() {
        guard phase != .karten, phase != .wechsel else { return }
        tauschen(beispiel: false, zu: .karten)
    }

    /// Rundgang schließen; `danach` öffnet in der App die erste Reise (bzw. Konto erstellen)
    func schliessen(danach neu: Danach? = nil) {
        guard phase != .zu, phase != .wechsel else { return }
        if merken { UserDefaults.standard.set(true, forKey: Self.gesehen) }
        // Die App wurde abgebaut: Hilfe und Info wieder öffnen, sonst steht sie noch genau so da
        danach = neu ?? (ausHilfe && appWeg ? .hilfe : nil)
        if phase == .karten {
            appWeg = false
            withAnimation(Bewegung.bereich) { phase = .zu }
        } else {
            tauschen(beispiel: false, zu: .zu)
        }
    }

    /// Erst alles abbauen, dann umschalten, dann aufbauen: Seiten räumen beim Verschwinden noch ihre Modelle auf
    private func tauschen(beispiel: Bool, zu ziel: Phase) {
        withAnimation(Bewegung.ruhig) { phase = .wechsel }
        appWeg = true
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            if Beispielschutz.an != beispiel {
                if beispiel {
                    Beispielschutz.setzen(true)
                    BeispielDaten.einrichten(beobachter: stand.weg == .mitverfolgen)
                } else {
                    BeispielDaten.aufraeumen()
                    Beispielschutz.setzen(false)
                }
            }
            if ziel == .zu { appWeg = false }
            withAnimation(Bewegung.ruhig) { phase = ziel }
        }
    }
}
