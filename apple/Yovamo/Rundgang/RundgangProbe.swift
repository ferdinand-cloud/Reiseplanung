import SwiftUI
import FirebaseAuth
import YovamoKern

/// uid des angemeldeten Kontos (nur für die echte Reise einer Einladung)
enum UserUid {
    static var jetzt: String { FirebaseStart.an ? (Auth.auth().currentUser?.uid ?? "") : "" }
}

/// „Selbst ausprobieren“: die echte Seite der App zu einer Karte, mit der Beispielreise. Bereiche von unten liegen über der
/// Seite, zu der sie gehören; wer sie schließt, ist wieder im Rundgang (Zurück führt dorthin, wo man herkam).
struct RundgangProbe: View {
    let ziel: Rundgang.Ziel
    let zurueck: () -> Void

    @State private var modell = ReiseModell()
    @State private var reisen = ReisenModell()
    @State private var suchZiel: OrtTreffer?
    @State private var reiseZiel: ReiseAufKarteZiel?
    @State private var zielKarte: String?
    @State private var pfad = NavigationPath()
    @State private var blattOffen = false
    private let reise: Reise
    private let kopf: ReiseKopf
    private let heute = heuteSchluessel()
    private let ich = BeispielDaten.ich

    init(ziel: Rundgang.Ziel, zurueck: @escaping () -> Void) {
        self.ziel = ziel
        self.zurueck = zurueck
        reise = BeispielDaten.reise
        kopf = BeispielDaten.kopf(beobachter: Self.alsBeobachter(ziel))
    }

    private static func alsBeobachter(_ z: Rundgang.Ziel) -> Bool {
        [.beobachterStart, .beobachterTag, .beobachterFoto, .beobachterMitteilungen, .beobachterMerken].contains(z)
    }

    var body: some View {
        seite
            .environment(modell)
            .onAppear {
                reisen.vorschau([kopf])
                modell.vorschauStarten(reise, ich: ich, kopf: kopf)
                if let w = weg { pfad.append(w) }
            }
            .task {
                guard hatBlatt else { return }
                // erst wenn die Seite steht, sonst verwirft iOS das Blatt
                try? await Task.sleep(for: .milliseconds(500))
                blattOffen = true
            }
            .sheet(isPresented: $blattOffen, onDismiss: zurueck) { blatt.environment(modell) }
    }

    // MARK: Seiten

    @ViewBuilder private var seite: some View {
        switch ziel {
        case .karteTag: karte(nil)
        case .karteSuche: karte("suche")
        case .ortskarte: karte("ort")
        case .heute, .beobachterStart: karte("start")
        case .freundeKarte: karte("freunde")
        case .reisechat:
            NavigationStack { GespraechAnsicht(cid: BeispielDaten.chatId, modell: ChatModell.shared, reisen: [kopf]) }
        case .entdecken: EntdeckenSeite(uid: ich, reisen: reisen)
        case .ziele: NavigationStack { ZieleSeite(vorschau: [BeispielNewYork.ziel]) }
        case .freunde: NavigationStack { FreundeSeite(uid: ich) }
        case .story: NavigationStack { StoryErstellen(ich: ich) }
        case .rueckblick: NavigationStack { TagesRueckblickSeite(reise: reise, tag: BeispielNewYork.gestern(heute)) }
        case .offline:
            NavigationStack {
                ScrollViewReader { sprung in
                    ReiseEinstellungen(kopf: kopf, reise: modell.reise ?? reise, personen: modell.personen, beobachter: false)
                        .task {
                            try? await Task.sleep(for: .milliseconds(700))
                            withAnimation(Bewegung.ruhig) { sprung.scrollTo("offlineSchalter", anchor: .center) }
                        }
                }
            }
        case .beobachterMitteilungen: NavigationStack { MitteilungenEinstellungen() }
        default:
            NavigationStack(path: $pfad) { ReiseAnsicht(kopf: kopf, uid: ich, vorschau: reise) }
        }
    }

    private func karte(_ start: String?) -> some View {
        KarteSeite(uid: ich, reisen: reisen, suchZiel: $suchZiel, reiseZiel: $reiseZiel, zielKarte: $zielKarte,
                   vorschau: reise, vorschauStart: start)
    }

    /// Unterseite der Reiseseite
    private var weg: ReiseWeg? {
        switch ziel {
        case .planer, .flug: .planer
        case .unterkuenfte: .unterkuenfte
        case .tagesplan, .platzhalter, .beobachterTag, .beobachterMerken: .tag(heute)
        case .etappe, .ortFotos, .sichtbarkeit, .bewerten, .beobachterFoto: .tag(BeispielNewYork.gestern(heute))
        default: nil
        }
    }

    // MARK: Bereiche von unten

    private var hatBlatt: Bool {
        switch ziel {
        case .neueReise, .flug, .etappe, .platzhalter, .ortFotos, .sichtbarkeit, .bewerten, .einladen, .abrechnung, .ankuendigen,
             .beobachterFoto, .beobachterMerken: true
        default: false
        }
    }

    @ViewBuilder private var blatt: some View {
        let r = modell.reise ?? reise
        switch ziel {
        case .neueReise: NeueReiseBlatt(uid: ich)
        case .flug: FlugBlatt(reise: r, flug: r.fluege.first) { a in Task { await modell.aendern(a) } }
        case .etappe:
            // gestern: mit Bahn und Bus, dort gibt es Verbindungen zu sehen
            let t = BeispielNewYork.gestern(heute), s = r.echteStopps(t)
            if s.count > 1 { EtappenMenue(etappe: Etappe(von: s[0], nach: s[1], tag: t, uhr: nil), reise: r) }
        case .platzhalter:
            if let p = r.orte["bsp_s1"] { PlatzhalterBlatt(reise: r, platzhalter: p, tag: heute) }
        case .ortFotos, .sichtbarkeit, .beobachterFoto: ort(r, "bsp_p1", BeispielNewYork.gestern(heute))
        case .bewerten: ort(r, "bsp_p2", BeispielNewYork.gestern(heute))
        case .beobachterMerken: ort(r, "bsp_p4", heute)
        case .einladen: EinladenBlatt(modell: modell, alsBeobachter: false)
        case .abrechnung: AbrechnungBlatt(reise: r, personen: modell.personen, ich: ich)
        case .ankuendigen: AnkuendigenBlatt(reise: kopf)
        default: EmptyView()
        }
    }

    @ViewBuilder private func ort(_ r: Reise, _ id: String, _ tag: String) -> some View {
        if let o = r.orte[id] { OrtBlatt(reise: r, ort: o, tag: tag) }
    }
}
