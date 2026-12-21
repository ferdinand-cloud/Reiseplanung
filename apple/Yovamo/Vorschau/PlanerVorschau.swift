import SwiftUI
import YovamoKern

#if DEBUG

/// Vorschau der Reise-Seiten ohne Firebase für den Bildvergleich mit der Web-App (Ferdinand 13.12.2026: „1:1 angleichen“).
/// Namen (apple/vorschau.txt): planer-reise, planer-planer, planer-tag, planer-unterkuenfte, planer-einstellungen.
/// Gleiche Beispielreise wie tests/vergleich/web-bilder.mjs (Kern `Beispielreise`). Änderungen bleiben lokal.
struct PlanerVorschau: View {
    let seite: String
    @State private var pfad = NavigationPath()
    private let heute = heuteSchluessel()


    var body: some View {
        let b = Beispielreise.reise(heute: heute)
        let r = seite == "reise-fotos" ? Self.mitFotos(b) : b
        let json = (try? r.roh.jsonText()) ?? "{}"
        let kopf = ReiseKopf(id: r.id, felder: ["json": json, "owner": "u_me", "members": ["u_me"]])
        NavigationStack(path: $pfad) {
            ReiseAnsicht(kopf: kopf, uid: "u_me", vorschau: r)
        }
        .onAppear {
            switch seite {
            case "planer": pfad.append(ReiseWeg.planer)
            case "tag": pfad.append(ReiseWeg.tag(heute))
            case "unterkuenfte": pfad.append(ReiseWeg.unterkuenfte)
            case "einstellungen": pfad.append(ReiseWeg.einstellungen)
            default: break
            }
        }
    }

    /// Reiseseite mit vielen Fotos (Insel „Erinnerungen“: 4 Kacheln + „+n“) – damit Breite-Prüfungen den Fall sehen,
    /// der die Seite seitlich verschob (IMG_3603 20.12.2026)
    static func mitFotos(_ r: Reise) -> Reise {
        guard case .objekt(var o) = r.roh else { return r }
        o["photos"] = .objekt(["p1": .liste((1...12).map { .text("ph_vorschau\($0)") })])
        return Reise(id: r.id, roh: .objekt(o))
    }
}

/// Bereiche von unten über dem Tagesplan: Platzhalter, Platzhalter anlegen, Ortskarte
struct PlanerBlattVorschau: View {
    let blatt: String
    @State private var modell = ReiseModell()
    @State private var offen = true
    private let heute = heuteSchluessel()

    var body: some View {
        let r = Beispielreise.reise(heute: heute)
        NavigationStack {
            TagesplanSeite(reise: r, start: heute, beobachter: false)
        }
        .environment(modell)
        .onAppear { modell.vorschauStarten(r, ich: "u_me") }
        .sheet(isPresented: $offen) {
            Group {
                switch blatt {
                case "platzhalter":
                    if let p = r.orte["s1"] { PlatzhalterBlatt(reise: r, platzhalter: p, tag: heute) }
                case "platzhalter-neu":
                    PlatzhalterNeuBlatt(reise: r, tag: heute) { _ in }
                case "tag-karte":
                    NavigationStack { TagesplanSeite(reise: r, start: heute, beobachter: false, imKartenBereich: {}) }
                        .presentationDetents([.medium, .large])
                case "einplanen":
                    if let o = r.orte["p2"] {
                        EinplanenBlatt(reise: r, ort: o, start: heute, ende: { _ in }, dazwischen: { _, _ in }, alternative: { _ in })
                    }
                case "alletage":
                    AlleTageSeite(reise: r, beobachter: false, tagOeffnen: { _ in }, schliessen: {})
                        .presentationDetents([.large])
                case "rueckblick-tag":
                    TagesRueckblickSeite(reise: r, tag: Datum.plus(heute, -1))
                case "neu":
                    NeueReiseBlatt(uid: "", vorlageName: "Lissabon und Porto")
                case "fotos":
                    FotoUebersichtBlatt(reise: PlanerVorschau.mitFotos(r), beobachter: false)
                case "etappe":
                    let s = r.echteStopps(heute)
                    if s.count > 1 { EtappenMenue(etappe: Etappe(von: s[0], nach: s[1], tag: heute, uhr: nil), reise: r) }
                default:
                    if let o = r.echteStopps(heute).first { OrtBlatt(reise: r, ort: o, tag: heute) }
                }
            }
            .environment(modell)
        }
    }
}

/// Seite „Reisen“ mit Reitern (Privat zuerst), eine private und eine gemeinsame Beispielreise
struct ReisenSeiteVorschau: View {
    @State private var reisen = ReisenModell()

    var body: some View {
        VorschauGeschoben(titel: "Profil") { ReisenSeite(uid: "u_me", reisen: reisen) }
            .environment(KontoModell())
            .onAppear {
                let r = Beispielreise.reise(heute: heuteSchluessel())
                let json = (try? r.roh.jsonText()) ?? "{}"
                reisen.vorschau([
                    ReiseKopf(id: r.id, felder: ["json": json, "owner": "u_me", "members": ["u_me"]]),
                    ReiseKopf(id: "t_rom", felder: ["json": #"{"name":"Rom","start":"2027-04-02","end":"2027-04-06"}"#,
                                                    "owner": "u_me", "members": ["u_me"]])
                ])
            }
    }
}
#endif

/// Einhängen in `Vorschau.quellen` (im Release-Bau immer nil)
func planerVorschau(_ name: String) -> AnyView? {
    #if DEBUG
    guard name.hasPrefix("planer-") else { return nil }
    let seite = String(name.dropFirst("planer-".count))
    if ["platzhalter", "platzhalter-neu", "ort", "etappe", "tag-karte", "einplanen", "alletage", "rueckblick-tag", "neu", "fotos"].contains(seite) { return AnyView(PlanerBlattVorschau(blatt: seite)) }
    if seite == "reisen" { return AnyView(ReisenSeiteVorschau()) }
    guard ["reise", "reise-fotos", "planer", "tag", "unterkuenfte", "einstellungen"].contains(seite) else { return nil }
    return AnyView(PlanerVorschau(seite: seite))
    #else
    return nil
    #endif
}

#if DEBUG
#Preview("Reiseseite") { planerVorschau("planer-reise") ?? AnyView(Text("fehlt")) }
#Preview("Reiseseite mit Fotos") { planerVorschau("planer-reise-fotos") ?? AnyView(Text("fehlt")) }
#Preview("Planer") { planerVorschau("planer-planer") ?? AnyView(Text("fehlt")) }
#Preview("Tagesplan") { planerVorschau("planer-tag") ?? AnyView(Text("fehlt")) }
#Preview("Unterkünfte") { planerVorschau("planer-unterkuenfte") ?? AnyView(Text("fehlt")) }
#Preview("Reise-Einstellungen") { planerVorschau("planer-einstellungen") ?? AnyView(Text("fehlt")) }
#Preview("Platzhalter") { planerVorschau("planer-platzhalter") ?? AnyView(Text("fehlt")) }
#Preview("Platzhalter anlegen") { planerVorschau("planer-platzhalter-neu") ?? AnyView(Text("fehlt")) }
#Preview("Plan im Kartenbereich") { planerVorschau("planer-tag-karte") ?? AnyView(Text("fehlt")) }
#Preview("Unterwegs") { planerVorschau("planer-etappe") ?? AnyView(Text("fehlt")) }
#Preview("Ortskarte") { planerVorschau("planer-ort") ?? AnyView(Text("fehlt")) }
#Preview("Einplanen") { planerVorschau("planer-einplanen") ?? AnyView(Text("fehlt")) }
#Preview("Alle Tage") { planerVorschau("planer-alletage") ?? AnyView(Text("fehlt")) }
#Preview("Neue Reise") { planerVorschau("planer-neu") ?? AnyView(Text("fehlt")) }
#Preview("Tagesrückblick") { planerVorschau("planer-rueckblick-tag") ?? AnyView(Text("fehlt")) }
#endif
