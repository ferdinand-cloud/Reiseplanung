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
        let r = seite == "reise-fotos" ? Self.mitFotos(b) : seite.hasSuffix("-viel") ? Self.mitViel(b, heute: heute) : b
        let json = (try? r.roh.jsonText()) ?? "{}"
        let kopf = ReiseKopf(id: r.id, felder: ["json": json, "owner": "u_me", "members": ["u_me"]])
        NavigationStack(path: $pfad) {
            ReiseAnsicht(kopf: kopf, uid: "u_me", vorschau: r)
        }
        .onAppear {
            switch seite.replacingOccurrences(of: "-viel", with: "") {
            case "planer": pfad.append(ReiseWeg.planer)
            case "tag": pfad.append(ReiseWeg.tag(heute))
            case "unterkuenfte": pfad.append(ReiseWeg.unterkuenfte)
            case "einstellungen": pfad.append(ReiseWeg.einstellungen)
            default: break
            }
        }
    }

    /// Schwere Reise für den Fehler-Rundgang (21.12.2026): 3 Wochen, 8 Ziele, 120 Orte mit langen Namen, 400 Fotos,
    /// 8 Unterkünfte, 4 Flüge – Seiten mit „-viel“ (planer-reise-viel …) prüfen Hänger, Überstehen und abgeschnittene Texte
    static func mitViel(_ r: Reise, heute: String) -> Reise {
        guard case .objekt(var o) = r.roh else { return r }
        let d = { (n: Int) in Datum.plus(heute, n) }
        let staedte: [(String, Double, Double)] = [("Lissabon", 38.72, -9.14), ("Sintra", 38.80, -9.38), ("Coimbra", 40.21, -8.43),
            ("Porto", 41.16, -8.63), ("Braga", 41.55, -8.42), ("Aveiro", 40.64, -8.65), ("Évora", 38.57, -7.91), ("Lagos (Algarve, Ponta da Piedade)", 37.10, -8.67)]
        let arten = ["sight", "essen", "cafe", "kultur", "bar", "natur"]
        var places: [String: JSONWert] = [:], order: [String: JSONWert] = [:], photos: [String: JSONWert] = [:], done: [String: JSONWert] = [:]
        var orte: [JSONWert] = [], hotels: [JSONWert] = []
        for (z, s) in staedte.enumerated() {
            let von = d(-10 + z * 3), bis = d(-10 + z * 3 + 3)
            orte.append(.objekt(["id": .text("o\(z)"), "n": .text(s.0), "la": .zahl(s.1), "lo": .zahl(s.2), "from": .text(von), "to": .text(bis)]))
            hotels.append(.objekt(["id": .text("h\(z)"), "n": .text("Hotel mit einem sehr langen Namen am Rio Douro \(z + 1)"), "la": .zahl(s.1 + 0.003), "lo": .zahl(s.2),
                                   "from": .text(von), "to": .text(bis), "ci": .text("15:00"), "co": .text("11:00")]))
        }
        for i in 0..<120 {
            let z = i % staedte.count, s = staedte[z], id = "v\(i)"
            let name = i % 7 == 0 ? "Miradouro de Santa Luzia mit Blick über die Alfama und den Tejo Nr. \(i)" : "\(s.0) Ort \(i)"
            places[id] = .objekt(["id": .text(id), "n": .text(name), "c": .text(arten[i % arten.count]),
                                  "la": .zahl(s.1 + Double(i % 9) * 0.004), "lo": .zahl(s.2 + Double(i % 5) * 0.004),
                                  "list": .text("l_main"), "note": .text(i % 5 == 0 ? String(repeating: "Lange Notiz mit vielen Wörtern. ", count: 12) : ""),
                                  "addr": .text("Rua Exemplo \(i), \(s.0)")])
            let tag = d(-10 + (i % 21))
            if case .liste(var l)? = order[tag] { l.append(.text(id)); order[tag] = .liste(l) } else { order[tag] = .liste([.text(id)]) }
            if i % 21 < 10 { done[id] = .zahl(1) }
            if i % 2 == 0 { photos[id] = .liste((0..<7).map { .text("ph_vorschau\((i * 7 + $0) % 12 + 1)") }) }
        }
        o["start"] = .text(d(-10)); o["end"] = .text(d(13)); o["name"] = .text("Große Portugal-Rundreise mit Freunden und Familie 2027")
        o["orte"] = .liste(orte); o["hotels"] = .liste(hotels); o["places"] = .objekt(places)
        o["order"] = .objekt(order); o["done"] = .objekt(done); o["photos"] = .objekt(photos)
        return Reise(id: r.id, roh: .objekt(o))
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
    guard ["reise", "reise-fotos", "planer", "tag", "unterkuenfte", "einstellungen"].contains(seite.replacingOccurrences(of: "-viel", with: "")) else { return nil }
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
