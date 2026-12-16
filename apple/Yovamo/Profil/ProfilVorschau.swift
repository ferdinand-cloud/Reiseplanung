import SwiftUI
import UIKit
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Vorschau-Seiten für den Bildvergleich mit der Web-App (apple/Yovamo/Vorschau/Vorschau.swift, Namen in apple/vorschau.txt).
// Gleiche Beispieldaten wie das Web-Vergleichsbild (tests/smoke.mjs seed: Konto u_me, Freunde anna/Ludwig/Clara,
// Fotos ph_a/ph_b/ph_c = rot 1, grün 2, blau 3). Nie Firestore.

enum ProfilVorschau {
    static let ich = "u_me"
    /// Beiträge für BeitraegeModell, solange die Vorschau läuft (nil = normale App)
    @MainActor static var beitraege: [Beitrag]?
    /// nur in der Vorschau gesetzt: Reise, die ReiseAnsicht ohne Firestore zeigt
    @MainActor static var beispielReise: Reise?

    @MainActor static func einrichten() {
        let pl = ProfilLader.shared
        var me = Profil(); me.name = "ferdinand"; me.nameKlein = "ferdinand"
        pl.vorschau(ich, me)
        for (u, n) in [("u_anna", "anna"), ("u_ludwig", "Ludwig"), ("u_clara", "Clara")] {
            var p = Profil(); p.name = n; p.nameKlein = n.lowercased(); p.freunde = 4
            pl.vorschau(u, p)
        }
        FreundeModell.shared.vorschau(ich: ich, freunde: ["u_anna", "u_ludwig", "u_clara"])
        AnkuendigenModell.shared.vorschau(ich: ich, eigene: [], eingang: [], tipps: [],
                                          gruppen: [Freundesgruppe(id: "g1", name: "Familie", mitglieder: ["u_anna", "u_clara"])])
        for (i, f) in ["ph_a", "ph_b", "ph_c"].enumerated() {
            FotoLader.shared.vormerken(reise: "t_test", foto: f, jpeg: bild(i))
        }
        // Beispielreise für Wege aus dem Profil in die Reise (Mac-Prüfer 16.12.: Profil › Reisen › Foto zeigte nur Ladekreis)
        let tag = heute(1)
        let json = #"{"name":"Testreise","start":"\#(heute(-2))","end":"\#(heute(3))","orte":[{"n":"New York","la":40.7128,"lo":-74.006}],"places":{"p4":{"n":"Brooklyn Bridge","c":"sight","la":40.7061,"lo":-73.9969},"p5":{"n":"MoMA","c":"kultur","la":40.7614,"lo":-73.9776}},"order":{"\#(tag)":["p4"]},"photos":{"p4":["ph_a","ph_b"],"p5":["ph_c"]}}"#
        beispielReise = try? Reise(id: "t_test", jsonText: json)
        beitraege = [
            Beitrag(id: "t_test_p4", von: ich, roh: .objekt(["n": .text("Brooklyn Bridge"), "c": .text("sight"), "la": .zahl(40.7061), "lo": .zahl(-73.9969),
                                                             "trip": .text("Testreise"), "rating": .zahl(1), "at": .zahl(Date().timeIntervalSince1970 * 1000),
                                                             // Foto für Reiter „Fotos“ (Vollbild mit Herz/Kommentaren/Karte, Oberflächentest)
                                                             "photos": .liste([.text("data:image/jpeg;base64," + bild(0).base64EncodedString())])])),
        ]
    }

    /// Farbfläche mit Zahl wie die Testfotos der Web-App (320 × 240)
    static func bild(_ i: Int) -> Data {
        let farben: [UIColor] = [UIColor(hex: 0xCC3333), UIColor(hex: 0x33AA33), UIColor(hex: 0x3366CC)]
        let r = UIGraphicsImageRenderer(size: CGSize(width: 320, height: 240), format: { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }())
        let img = r.image { c in
            farben[i % 3].setFill(); c.fill(CGRect(x: 0, y: 0, width: 320, height: 240))
            let t = NSAttributedString(string: "\(i + 1)", attributes: [.font: UIFont.systemFont(ofSize: 60), .foregroundColor: UIColor.white])
            t.draw(at: CGPoint(x: 142, y: 84))
        }
        return img.jpegData(compressionQuality: 0.7) ?? Data()
    }

    static func heute(_ plus: Int) -> String { Datum.plus(heuteSchluessel(), plus) }

    @MainActor static var reisen: ReisenModell {
        let m = ReisenModell()
        let json = #"{"name":"Testreise","start":"\#(heute(-2))","end":"\#(heute(3))","orte":[{"n":"New York"}],"photos":{"p4":["ph_a","ph_b"],"p5":["ph_c"]}}"#
        m.vorschau([ReiseKopf(id: "t_test", felder: ["json": json, "owner": ich, "members": [ich]])])
        return m
    }
}

/// Einstieg für Vorschau.quellen
@MainActor
func profilVorschau(_ name: String) -> AnyView? {
    // „…-dunkel“: dieselbe Seite im dunklen Erscheinungsbild (Abgleich mit dem Dunkelmodus der Web-App)
    if name.hasSuffix("-dunkel"), let v = profilVorschau(String(name.dropLast("-dunkel".count))) {
        return AnyView(v.preferredColorScheme(.dark))
    }
    switch name {
    case "profil":
        ProfilVorschau.einrichten()
        return AnyView(ProfilSeite(uid: ProfilVorschau.ich, reisen: ProfilVorschau.reisen).environment(KontoModell()))
    case "profil-tipps", "profil-fotos", "profil-welt", "profil-mitmir":
        // Reiter des eigenen Profils wie web-bilder-profil.mjs (profil-tipps/-fotos/-welt/-mitmir)
        ProfilVorschau.einrichten()
        let r: ProfilReiter = name == "profil-tipps" ? .tipps : name == "profil-fotos" ? .fotos : name == "profil-welt" ? .karte : .mitmir
        return AnyView(ProfilSeite(uid: ProfilVorschau.ich, reisen: ProfilVorschau.reisen, startReiter: r).environment(KontoModell()))
    case "einst-konto", "einst-priv", "einst-mitt", "einst-app", "einst-daten", "einst-hilfe",
         "einst-uname", "einst-blk", "einst-geraet", "einst-off":
        // Unterseiten der Einstellungen (Web einst-s-*), als Stapel Einstellungen › Unterseite
        ProfilVorschau.einrichten()
        let seite: EinstellungenZiel.Seite = switch name {
        case "einst-konto": .konto
        case "einst-priv": .privatsphaere
        case "einst-mitt": .mitteilungen
        case "einst-app": .app
        case "einst-daten": .daten
        case "einst-uname": .benutzername
        case "einst-blk": .blockiert
        case "einst-geraet": .geraete
        case "einst-off": .speicher
        default: .hilfe
        }
        return AnyView(EinstellungenVorschauStapel(seite: seite).environment(KontoModell()))
    case "profil-freunde":
        // Web einst-friends: Freunde-Seite aus dem Profil (Zahl „Freunde“)
        ProfilVorschau.einrichten()
        return AnyView(NavigationStack { FreundeSeite(uid: ProfilVorschau.ich) }.environment(KontoModell()))
    case "profil-fremd":
        ProfilVorschau.einrichten()
        return AnyView(NavigationStack { FremdesProfil(uid: "u_anna", ich: ProfilVorschau.ich) }.environment(KontoModell()))
    case "profil-einstellungen":
        ProfilVorschau.einrichten()
        // als Unterseite geöffnet (mit Zurück), wie in der App aus dem Profil
        return AnyView(NavigationStack {
            Color.clear.navigationDestination(isPresented: .constant(true)) {
                EinstellungenSeite(uid: ProfilVorschau.ich, abmelden: {})
            }
            .einstellungenZiele(uid: ProfilVorschau.ich, abmelden: {}, kontoLoeschen: {})
        }.environment(KontoModell()))
    case "profil-mitteilungen":
        ProfilVorschau.einrichten()
        // gleiche Liste wie tests/vergleich/web-bilder-profil.mjs (Gefällt mir, Kommentar, Freund)
        #if DEBUG
        let jetzt = Date().timeIntervalSince1970 * 1000
        MitteilungenModell.shared.vorschau([
            Mitteilung(id: "nt_a", art: .like, von: "u_anna", rest: " gefällt dein Foto", at: jetzt, reise: "t_test", ort: "p4", foto: "ph_a"),
            Mitteilung(id: "nt_b", art: .comment, von: "u_anna", rest: " hat kommentiert", sub: "Schön!", at: jetzt - 1000, reise: "t_test", ort: "p4"),
            Mitteilung(id: "nt_c", art: .friend, von: "u_ludwig", rest: " möchte dir folgen", at: jetzt - 2000),
            Mitteilung(id: "nt_d", art: .comment, von: "u_clara", rest: " hat kommentiert", sub: "Wann wart ihr dort?", at: jetzt - 30 * 3_600_000, reise: "t_test", ort: "p5", gelesen: true),
        ])
        #endif
        return AnyView(NavigationStack {
            Color.clear.navigationDestination(isPresented: .constant(true)) { MitteilungenSeite(uid: ProfilVorschau.ich) }
        })
    case "foto", "foto-mehr":
        ProfilVorschau.einrichten()
        let tag = ProfilVorschau.heute(1)
        let json = #"{"name":"Testreise","start":"\#(ProfilVorschau.heute(-2))","end":"\#(ProfilVorschau.heute(3))","places":{"p4":{"n":"Brooklyn Bridge","c":"sight","la":40.7061,"lo":-73.9969},"p5":{"n":"MoMA","c":"kultur","la":40.7614,"lo":-73.9776}},"order":{"\#(tag)":["p4"]},"photos":{"p4":["ph_a","ph_b"],"p5":["ph_c"]}}"#
        let m = ReiseModell()
        #if DEBUG
        if let r = try? Reise(id: "t_test", jsonText: json) { m.vorschauStarten(r, ich: ProfilVorschau.ich) }
        #endif
        return AnyView(FotoGalerie(reise: "t_test", fotos: ["ph_a", "ph_b"], aktuell: "ph_a", modell: m))
    case "story":
        // Story einer Freundin wie tests/vergleich (Web stories-ansehen): Text, Ort-Kapsel, Antwortzeile
        ProfilVorschau.einrichten()
        let jetzt = Date().timeIntervalSince1970 * 1000
        let b = StoryBild(quelle: .reise(reise: "t_test", foto: "ph_a"), text: "Bester Slice der Stadt", ort: "Joe's Pizza · New York",
                          ortLage: StoryOrtLage(["la": 40.7306, "lo": -74.0021, "c": "food", "n": "Joe's Pizza"] as [String: Any]), um: jetzt - 3_600_000)
        return AnyView(StoryAnsicht(stapel: [StoryStapel(id: "u_anna", person: "u_anna", bilder: [b])], aktuell: "u_anna"))
    case "entdecken":
        ProfilVorschau.einrichten()
        let jetzt = Date().timeIntervalSince1970 * 1000
        func url(_ i: Int) -> JSONWert { .text("data:image/jpeg;base64," + ProfilVorschau.bild(i).base64EncodedString()) }
        EntdeckenModell.vorschau = [
            "u_anna": [Beitrag(id: "r1", von: "u_anna", roh: .objekt(["n": .text("Katz Deli"), "c": .text("essen"), "la": .zahl(40.7223), "lo": .zahl(-73.9874),
                                                                     "rating": .zahl(1), "note": .text("Bestes Pastrami"), "photos": .liste([url(0), url(1)]), "at": .zahl(jetzt)]))],
            "u_ludwig": [Beitrag(id: "r2", von: "u_ludwig", roh: .objekt(["n": .text("Joe's Pizza"), "c": .text("essen"), "la": .zahl(40.7306), "lo": .zahl(-74.0021),
                                                                         "rating": .zahl(3), "photos": .liste([url(2)]), "at": .zahl(jetzt - 1000)]))],
        ]
        return AnyView(EntdeckenSeite(uid: ProfilVorschau.ich, reisen: ProfilVorschau.reisen))
    case "anmelden":
        return AnyView(AnmeldenAnsicht().environment(KontoModell()))
    case "konto-erstellen":
        return AnyView(AnmeldenAnsicht().sheet(isPresented: .constant(true)) { KontoErstellenBereich(email: "anna@beispiel.de") }
            .environment(KontoModell()))
    case "passwort-vergessen":
        return AnyView(AnmeldenAnsicht().sheet(isPresented: .constant(true)) { PasswortVergessenBereich(email: "anna@beispiel.de") { _ in } }
            .environment(KontoModell()))
    case "konto-bestaetigen":
        return AnyView(EmailBestaetigenAnsicht().environment(KontoModell()))
    default:
        return nil
    }
}

// Xcode-Canvas: dieselben Beispielseiten wie der Bildvergleich
#Preview("Profil") { profilVorschau("profil") ?? AnyView(Text("fehlt")) }
#Preview("Fremdes Profil") { profilVorschau("profil-fremd") ?? AnyView(Text("fehlt")) }
#Preview("Einstellungen") { profilVorschau("profil-einstellungen") ?? AnyView(Text("fehlt")) }
#Preview("Mitteilungen") { profilVorschau("profil-mitteilungen") ?? AnyView(Text("fehlt")) }
#Preview("Foto-Ansicht") { profilVorschau("foto") ?? AnyView(Text("fehlt")) }
#Preview("Entdecken") { profilVorschau("entdecken") ?? AnyView(Text("fehlt")) }
#Preview("Konto erstellen") { profilVorschau("konto-erstellen") ?? AnyView(Text("fehlt")) }
#Preview("Passwort vergessen") { profilVorschau("passwort-vergessen") ?? AnyView(Text("fehlt")) }

/// Vorschau: Einstellungen mit geöffneter Unterseite (Zurück führt auf die Einstellungen)
private struct EinstellungenVorschauStapel: View {
    @State var pfad: [EinstellungenZiel]
    init(seite: EinstellungenZiel.Seite) { _pfad = State(initialValue: [EinstellungenZiel(seite: seite)]) }
    var body: some View {
        NavigationStack(path: $pfad) {
            EinstellungenSeite(uid: ProfilVorschau.ich, abmelden: {})
                .einstellungenZiele(uid: ProfilVorschau.ich, abmelden: {}, kontoLoeschen: {})
        }
    }
}
