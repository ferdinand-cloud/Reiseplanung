import SwiftUI
import MapKit
import YovamoKern

// Vorschau-Seiten für den Bildvergleich mit der Web-App (apple/Yovamo/Vorschau/Vorschau.swift, Namen in apple/vorschau.txt).
// Zuständig: Thread „Standort und Startseite in der iPhone-App bauen“. Gleiche Lagen wie die Web-Bilder der Klicktests
// „Standort mit Freunden“ und „Startbild“ (Freunde anna/Clara/Ludwig in New York, Testreise, Beobachter lena). Nie Firestore.

#if DEBUG
private enum StandortStartBeispiel {
    static let ich = "u_me"
    static var jetzt: Double { Date().timeIntervalSince1970 * 1000 }
    static func tag(_ n: Int) -> String { Datum.plus(heuteSchluessel(), n) }

    @MainActor static func personen() {
        let pl = ProfilLader.shared
        for (u, n) in [(ich, "ferdinand"), ("u_anna", "anna"), ("u_clara", "Clara"), ("u_ludwig", "Ludwig"), ("u_lena", "lena")] {
            var p = Profil(); p.name = n; p.nameKlein = n.lowercased()
            pl.vorschau(u, p)
        }
        FreundeModell.shared.vorschau(ich: ich, freunde: ["u_anna", "u_clara", "u_ludwig"])
    }

    @MainActor static func freunde() {
        personen()
        let j = jetzt
        let e = StandortEinstellung(felder: ["on": true, "dur": "1h", "bis": NSNumber(value: j + 3_600_000), "nf": "off",
                                             "je": ["u_anna": "e", "u_ludwig": "e", "u_clara": "c"], "show": true])
        let liste = [
            FreundPosition(uid: "u_anna", breite: 40.7831, laenge: -73.9712, genauigkeit: .genau, stadt: "New York, Manhattan", um: j - 4 * 60_000, ablauf: j + 86_400_000),
            FreundPosition(uid: "u_clara", breite: 40.75, laenge: -74.0, genauigkeit: .stadt, stadt: "New York", um: j - 50 * 60_000, ablauf: j + 86_400_000),
            FreundPosition(uid: "u_ludwig", breite: 40.7549, laenge: -73.984, genauigkeit: .genau, stadt: "New York, Midtown", um: j - 2 * 3_600_000, ablauf: j + 86_400_000),
        ]
        FreundeStandort.shared.vorschau(uid: ich, einstellung: e, liste: liste, ich: nil)
    }

    /// Eigene Reise in 5 Tagen, 5 Tage, Tag 1 und 3 geplant (Web: „Noch 5 Tage bis New York“)
    static func baldReise() -> Reise {
        let text = """
        {"id":"t_test","name":"Testreise","start":"\(tag(5))","end":"\(tag(9))",
         "orte":[{"id":"o1","n":"New York","la":40.7128,"lo":-74.006,"from":"\(tag(5))","to":"\(tag(9))"}],
         "places":{"p1":{"id":"p1","n":"Katz Deli","c":"essen","la":40.7223,"lo":-73.9874},
                   "p2":{"id":"p2","n":"Washington Square Park","c":"sight","la":40.7308,"lo":-73.9973}},
         "order":{"\(tag(5))":["p1"],"\(tag(7))":["p2"]}}
        """
        return (try? Reise(id: "t_test", jsonText: text)) ?? Reise(id: "t_test", roh: .objekt([:]))
    }

    /// Beobachtete Reise von lena: heute Tag 3 von 6, zwei neue Fotos und ein Tagebucheintrag, gerade aktiv
    static func folgeReise() -> Reise {
        let j = jetzt
        let text = """
        {"id":"t_obs","name":"Hannahs New York","start":"\(tag(-2))","end":"\(tag(3))",
         "orte":[{"id":"o1","n":"New York","la":40.7128,"lo":-74.006,"from":"\(tag(-2))","to":"\(tag(3))"}],
         "places":{"p1":{"id":"p1","n":"Katz Deli","c":"essen","la":40.7223,"lo":-73.9874},
                   "p2":{"id":"p2","n":"Washington Square Park","c":"sight","la":40.7308,"lo":-73.9973}},
         "order":{"\(tag(0))":["p1","p2"]},
         "photos":{"p1":["ph_r","ph_g"]},
         "akt":{"ph_ph_r":{"t":"ph","p":"p1","ph":"ph_r","by":"u_lena","at":\(Int(j - 3 * 3_600_000))},
                "ph_ph_g":{"t":"ph","p":"p1","ph":"ph_g","by":"u_lena","at":\(Int(j - 30_000))}},
         "journal":{"\(tag(0))":{"text":"Pastrami bei Katz, dann Spaziergang durchs Village."}}}
        """
        return (try? Reise(id: "t_obs", jsonText: text)) ?? Reise(id: "t_obs", roh: .objekt([:]))
    }

    static func kopf(_ r: Reise, besitzer: String, beobachter: [String] = []) -> ReiseKopf {
        ReiseKopf(id: r.id, felder: ["json": (try? r.roh.jsonText()) ?? "{}", "owner": besitzer,
                                     "members": [besitzer], "viewers": beobachter])
    }
}

/// Karte als ruhige Fläche (wie der leere Kartenhintergrund der Web-Bilder)
private struct VorschauKarte<Inhalt: View>: View {
    @ViewBuilder var inhalt: () -> Inhalt
    var body: some View {
        Color(hex: 0xDEDEEC).ignoresSafeArea().overlay { inhalt() }
    }
}

private struct StartVorschau: View {
    let seite: String
    @State private var m = StartModell()
    private let ich = StandortStartBeispiel.ich

    var body: some View {
        VorschauKarte { Color.clear }
            .safeAreaInset(edge: .top) {
                if seite == "tag", let r = m.reise.reise {
                    TagKapsel(reise: r) { _ in }.padding(.horizontal, 14).padding(.top, 56)
                }
            }
            .safeAreaInset(edge: .bottom) {
                Group {
                    switch seite {
                    case "reise":
                        if let r = m.reise.reise {
                            ReiseCountdown(reise: r, schliessen: {}, tagWaehlen: { _ in }).padding(.horizontal, 14)
                        }
                    case "welt":
                        let a = StandortStartBeispiel.baldReise()
                        let neu = StandortStartBeispiel.kopf(Self.verschoben(a, tage: 10), besitzer: ich)
                        let alt = ReiseKopf(id: "t_alt", felder: ["json": #"{"name":"Alte Reise","start":"2020-01-01","end":"2020-01-03"}"#,
                                                                   "owner": ich, "members": [ich]])
                        WeltKarten(reisen: [neu, alt], uid: ich, karten: [:], start: "", schliessen: {}, vorn: { _ in }, oeffnen: { _ in })
                    case "folge":
                        if let r = m.reise.reise {
                            BeobachterKarte(wahl: StartWahl(modus: .folge, id: r.id),
                                            kopf: StandortStartBeispiel.kopf(r, besitzer: "u_lena", beobachter: [ich]),
                                            uid: ich, modell: m, eigene: nil) { _ in }
                                .padding(.horizontal, 14)
                        }
                    default: EmptyView()
                    }
                }
                .padding(.bottom, 130)
            }
            .onAppear(perform: einrichten)
    }

    private func einrichten() {
        StandortStartBeispiel.personen()
        switch seite {
        case "tag":
            m.vorschau(StartWahl(modus: .tag, id: "t_lis"), reise: Beispielreise.reise(heute: heuteSchluessel()), ich: ich)
        case "reise":
            m.vorschau(StartWahl(modus: .reise, id: "t_test"), reise: StandortStartBeispiel.baldReise(), ich: ich)
        case "welt":
            m.vorschau(StartWahl(modus: .welt, id: ""), reise: nil, ich: ich)
        case "folge":
            for (i, f) in ["ph_r", "ph_g"].enumerated() {
                FotoLader.shared.vormerken(reise: "t_obs", foto: f, jpeg: ProfilVorschau.bild(i))
            }
            m.vorschau(StartWahl(modus: .folge, id: "t_obs"), reise: StandortStartBeispiel.folgeReise(), ich: ich,
                       wetter: Wetter.Stand(jetzt: nil, zeitzone: TimeZone(identifier: "America/New_York")))
        default: break
        }
    }

    /// Reise um n Tage nach hinten verschieben (Welt: „In 15 Tagen“)
    private static func verschoben(_ r: Reise, tage: Int) -> Reise {
        guard case .objekt(var o) = r.roh else { return r }
        o["start"] = .text(Datum.plus(r.start, tage)); o["end"] = .text(Datum.plus(r.ende, tage))
        return Reise(id: r.id, roh: .objekt(o))
    }
}

private struct StandortVorschau: View {
    let seite: String
    @State private var bereit = false

    var body: some View {
        VorschauKarte { Color.clear }
            .sheet(isPresented: $bereit) {
                Group {
                    switch seite {
                    case "teilen":
                        VorschauGeschoben(titel: "Freunde auf der Karte") { StandortTeilenSeite(schliessen: {}) }
                    case "liste":
                        FreundeHierListe(uid: StandortStartBeispiel.ich, hier: ["u_anna", "u_clara"], zeigen: { _ in })
                    default:
                        FreundeEinstellungen()
                    }
                }
                .bereich()
            }
            .onAppear {
                StandortStartBeispiel.freunde()
                bereit = true
            }
    }
}
#endif

/// Einstieg für Vorschau.quellen: standort-freunde, standort-teilen, standort-liste, start-tag, start-reise, start-welt, start-folge
@MainActor
func standortStartVorschau(_ name: String) -> AnyView? {
    #if DEBUG
    if name.hasPrefix("standort-") {
        let s = String(name.dropFirst("standort-".count))
        guard ["freunde", "teilen", "liste"].contains(s) else { return nil }
        return AnyView(StandortVorschau(seite: s))
    }
    if name.hasPrefix("start-") {
        let s = String(name.dropFirst("start-".count))
        guard ["tag", "reise", "welt", "folge"].contains(s) else { return nil }
        return AnyView(StartVorschau(seite: s))
    }
    return nil
    #else
    return nil
    #endif
}

#if DEBUG
#Preview("Freunde auf der Karte") { standortStartVorschau("standort-freunde")! }
#Preview("Mein Standort teilen") { standortStartVorschau("standort-teilen")! }
#Preview("Freunde hier") { standortStartVorschau("standort-liste")! }
#Preview("Start · Tag") { standortStartVorschau("start-tag")! }
#Preview("Start · Reise") { standortStartVorschau("start-reise")! }
#Preview("Start · Welt") { standortStartVorschau("start-welt")! }
#Preview("Start · Beobachter") { standortStartVorschau("start-folge")! }
#endif
