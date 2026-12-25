import SwiftUI
import UIKit
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Vorschau-Seiten für den Bildvergleich mit der Web-App (Vorschau/Vorschau.swift, Namen in apple/vorschau.txt).
// Gleiche Beispiele wie die Web-Klicktests „Stories: Leiste …“, „Reise ankündigen …“, „Eigene Highlights …“. Nie Firestore:
// die Haken unten ersetzen das Laden (reiseLesen, eigene Orte, Story-Foto).

enum TeilenVorschau {
    /// Reise-Daten statt `trips/{id}/priv/data` (nil = normale App)
    static var reisen: [String: JSONWert]?
    /// eigene Orte für „Tipp schicken“
    static var tippOrte: [TippOrt]?
    /// Foto, Text und Ort für „Neue Story“
    static var story: (bild: UIImage, text: String, ort: StoryOrt)?

    static let ich = ProfilVorschau.ich
    static var heute: String { heuteSchluessel() }
    static var jetzt: Double { Date().timeIntervalSince1970 * 1000 }

    static let reiseJSON = #"""
    {"name":"Testreise","places":{"p4":{"n":"Brooklyn Bridge","c":"sight","la":40.7061,"lo":-73.9969},"p5":{"n":"Fotospot Village","c":"sight","la":40.7336,"lo":-74.0027}},
     "photos":{"p4":["ph_a","ph_b"],"p5":["ph_c"]},"done":{"p4":1},"pubItem":{"ph:ph_a":true},"pubP":{"p4":true}}
    """#

    static var reiseKopf: ReiseKopf {
        ReiseKopf(id: "t_test", felder: ["json": #"{"name":"New York","start":"\#(Datum.plus(heute, -2))","end":"\#(Datum.plus(heute, 3))"}"#,
                                         "owner": ich, "members": [ich]])
    }

    static func einrichten() {
        ProfilVorschau.einrichten()
        UserDefaults.standard.set(48, forKey: "rp-stdur-\(ich)")
        reisen = ["t_test": (try? JSONWert(jsonText: reiseJSON)) ?? .objekt([:])]
        tippOrte = [
            TippOrt(id: "p4", name: "Brooklyn Bridge", kategorie: "sight", breite: 40.7061, laenge: -73.9969, adresse: "Teststraße 1", bewertung: "Must Have", rang: 1),
            TippOrt(id: "p5", name: "Fotospot Village", kategorie: "sight", breite: 40.7336, laenge: -74.0027, adresse: "Teststraße 1"),
        ]
        let ende = Datum.plus(heute, 3)
        let an = Ankuendigung(id: "an1", felder: [
            "src": .text("t_test"), "kind": .text("t"), "z": .text("New York"), "from": .text(Datum.plus(heute, -2)), "to": .text(ende),
            "until": .text(ende), "aud": .text("sel"), "sel": .liste([.text("u_anna"), .text("u_ludwig")]),
            "rcp": .liste([.text("u_anna"), .text("u_ludwig")]), "at": .zahl(jetzt - 3_600_000),
        ])
        let fremd = FremdeAnkuendigung(schluessel: "u_clara_p1", felder: [
            "by": .text("u_clara"), "byn": .text("Clara"), "pid": .text("p1"), "z": .text("New York"),
            "from": .text(Datum.plus(heute, 20)), "to": .text(Datum.plus(heute, 25)), "msg": .text("Erstes Mal NYC!"),
            "until": .text(Datum.plus(heute, 25)), "at": .zahl(jetzt - 600_000),
        ])
        let tipps = [
            Tipp(id: "t1", felder: ["from": .text("u_anna"), "fromN": .text("anna"), "pid": .text("an1"), "kind": .text("p"),
                                    "n": .text("Russ & Daughters"), "c": .text("essen"), "addr": .text("Houston St"), "rate": .text("Must Have"),
                                    "note": .text("Früh hingehen"), "at": .zahl(jetzt - 60_000), "st": .text("")]),
            Tipp(id: "t2", felder: ["from": .text("u_ludwig"), "fromN": .text("Ludwig"), "pid": .text("an1"), "kind": .text("t"),
                                    "note": .text("MetroCard am Flughafen kaufen"), "at": .zahl(jetzt - 120_000), "st": .text("")]),
        ]
        AnkuendigenModell.shared.vorschau(ich: ich, eigene: [an], eingang: [fremd], tipps: tipps,
                                          gruppen: [Freundesgruppe(id: "g1", name: "Familie", mitglieder: ["u_anna", "u_ludwig"])])
    }

    /// hohes Testbild für die Story (wie ein Handyfoto)
    static var storyBild: UIImage {
        let f = UIGraphicsImageRendererFormat(); f.scale = 1
        return UIGraphicsImageRenderer(size: CGSize(width: 900, height: 1400), format: f).image { c in
            let farben = [UIColor(hex: 0x6E8FB8).cgColor, UIColor(hex: 0x2B3C57).cgColor] as CFArray
            if let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: farben, locations: [0, 1]) {
                c.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 1400), options: [])
            }
        }
    }

    /// Seite als Bereich von unten über einer ruhigen Fläche
    static func alsBereich<V: View>(_ v: V) -> AnyView {
        AnyView(Farbe.grund.ignoresSafeArea().sheet(isPresented: .constant(true)) { v })
    }
}

/// Einstieg für Vorschau.quellen
func teilenVorschau(_ name: String) -> AnyView? {
    guard name.hasPrefix("teilen-") else { return nil }
    TeilenVorschau.einrichten()
    let ich = TeilenVorschau.ich
    switch name {
    case "teilen-story-neu":
        TeilenVorschau.story = (TeilenVorschau.storyBild, "Abendlicht",
                                StoryOrt(name: "Brooklyn Bridge", kategorie: "sight", breite: 40.7061, laenge: -73.9969, adresse: "", reise: "Testreise"))
        return AnyView(VorschauGeschoben(titel: "Profil") { StoryErstellen(ich: ich) })
    case "teilen-story-leer":
        return AnyView(VorschauGeschoben(titel: "Profil") { StoryErstellen(ich: ich) })
    case "teilen-story-ablauf":
        // Leiste → Plus → Neue Story → Teilen, Hochladen nachgestellt (StoryHochladen.vorschauWeg; `-story-fehler` = erster Versuch scheitert)
        TeilenVorschau.story = (TeilenVorschau.storyBild, "Abendlicht",
                                StoryOrt(name: "Brooklyn Bridge", kategorie: "sight", breite: 40.7061, laenge: -73.9969, adresse: "", reise: "Testreise"))
        return AnyView(NavigationStack { VStack { StoriesLeiste(ich: ich, personen: []); Spacer() }.navigationTitle("Entdecken") }.storyMeldung())
    case "teilen-ankuendigen":
        return TeilenVorschau.alsBereich(AnkuendigenBlatt(reise: TeilenVorschau.reiseKopf))
    case "teilen-ankuendigen-auswahl":
        return TeilenVorschau.alsBereich(AnkuendigenAuswahlVorschau())
    case "teilen-tipps":
        return TeilenVorschau.alsBereich(TippsSeite(pid: "an1"))
    case "teilen-tipp-schicken":
        return TeilenVorschau.alsBereich(TippSchicken(schluessel: "u_clara_p1", direkt: true))
    case "teilen-ankuendigung-freund":
        return TeilenVorschau.alsBereich(TippSchicken(schluessel: "u_clara_p1"))
    case "teilen-freunde-planen":
        return AnyView(VStack { FreundePlanenLeiste(ich: ich); Spacer() }.padding(.top, 20).background(Farbe.grund))
    case "teilen-highlight-fotos":
        return TeilenVorschau.alsBereich(HighlightErstellen(ich: ich, reisen: [TeilenVorschau.reiseKopf]))
    case "teilen-highlight-titel":
        return TeilenVorschau.alsBereich(HighlightErstellen(ich: ich, reisen: [TeilenVorschau.reiseKopf], vorauswahl: [
            HighlightEintrag(reise: "t_test", ort: "p4", foto: "ph_a"), HighlightEintrag(reise: "t_test", ort: "p4", foto: "ph_b"),
        ]))
    default:
        return nil
    }
}

/// „Wer sieht es“ mit gewählter Gruppe (Bildvergleich)
private struct AnkuendigenAuswahlVorschau: View {
    @State private var auswahl: Set<String> = []
    @State private var gruppen: Set<String> = ["g1"]
    var body: some View {
        VorschauGeschoben(titel: "Reise ankündigen") { AnkuendigenAuswahl(auswahl: $auswahl, gruppen: $gruppen) }
    }
}

// Xcode-Canvas: dieselben Seiten wie im Bildvergleich
#Preview("Neue Story") { teilenVorschau("teilen-story-neu") ?? AnyView(Text("fehlt")) }
#Preview("Neue Story leer") { teilenVorschau("teilen-story-leer") ?? AnyView(Text("fehlt")) }
#Preview("Story teilen") { teilenVorschau("teilen-story-ablauf") ?? AnyView(Text("fehlt")) }
#Preview("Reise ankündigen") { teilenVorschau("teilen-ankuendigen") ?? AnyView(Text("fehlt")) }
#Preview("Wer sieht es") { teilenVorschau("teilen-ankuendigen-auswahl") ?? AnyView(Text("fehlt")) }
#Preview("Tipps") { teilenVorschau("teilen-tipps") ?? AnyView(Text("fehlt")) }
#Preview("Tipp schicken") { teilenVorschau("teilen-tipp-schicken") ?? AnyView(Text("fehlt")) }
#Preview("Ankündigung ansehen") { teilenVorschau("teilen-ankuendigung-freund") ?? AnyView(Text("fehlt")) }
#Preview("Freunde planen") { teilenVorschau("teilen-freunde-planen") ?? AnyView(Text("fehlt")) }
#Preview("Highlight: Fotos") { teilenVorschau("teilen-highlight-fotos") ?? AnyView(Text("fehlt")) }
#Preview("Highlight: Titel") { teilenVorschau("teilen-highlight-titel") ?? AnyView(Text("fehlt")) }
