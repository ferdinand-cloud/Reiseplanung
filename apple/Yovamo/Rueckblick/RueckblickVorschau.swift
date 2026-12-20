import SwiftUI
import YovamoKern

/// Bildvergleich mit der Web-App (Vorschau.swift): Seiten des Gemerkt/Rückblick-Threads mit festen Beispieldaten,
/// gleiche Reise wie der Web-Test (`seed` in tests/smoke.mjs: „Testreise“ New York, 6 Tage, Brooklyn Bridge Outstanding).
func gemerktRueckblickVorschau(_ name: String) -> AnyView? {
    let r = VorschauDaten.reise
    let rb = ReiseRueckblick(reise: r, ich: "u_me", besitzer: "u_me")
    if name.hasPrefix("rueckblick-story-"), let n = Int(name.dropFirst("rueckblick-story-".count)) {
        return AnyView(ReiseStory(rb: rb, mitreisende: [], beobachter: false, pdf: {}, start: max(0, min(n - 1, rb.folien.count - 1)), angehalten: true))
    }
    switch name {
    case "rueckblick-reise":
        return AnyView(ReiseRueckblickSeite(reise: r, beobachter: false))
    case "rueckblick-pdf":
        return AnyView(VorschauBlatt { ReisePDFBlatt(rb: rb, mitreisende: [], beobachter: false) })
    case "nachgetragen-seite":
        return AnyView(NavigationStack {
            ScrollView { NachgetragenInsel(reise: VorschauDaten.nachgetragen) {}.padding(.horizontal, 16) }
            .scrollGrundAus()
                .background(Farbe.grund)
                .navigationTitle("Portugal 2015").navigationBarTitleDisplayMode(.inline)
        })
    case "nachgetragen-bewerten":
        return AnyView(VorschauBlatt { OrteBewertenBlatt(reise: VorschauDaten.nachgetragen, folge: ["p2"]) })
    case "nachgetragen-orte":
        return AnyView(VorschauBlatt { OrteNachtragenBlatt(reise: VorschauDaten.nachgetragen) })
    case "ziele-seite":
        return AnyView(NavigationStack { ZieleSeite(vorschau: [VorschauDaten.ziel]) })
    case "ziel-seite":
        return AnyView(NavigationStack { ZielDetail(id: "z_ny", vorschau: VorschauDaten.ziel) })
    case "gemerkt-liste":
        return AnyView(VorschauBlatt { GemerktListe(reise: r, tag: "2026-12-13", gewaehlt: { _ in }, vorschauKann: true) })
    default:
        return nil
    }
}

/// Bereich von unten über grauem Grund, sofort offen
private struct VorschauBlatt<Inhalt: View>: View {
    @ViewBuilder let inhalt: () -> Inhalt
    @State private var offen = false
    var body: some View {
        Farbe.grund.ignoresSafeArea()
            .sheet(isPresented: $offen) { inhalt() }
            .onAppear { offen = true }
    }
}

enum VorschauDaten {
    /// Gemerktes Ziel New York wie im Web-Bild (4 gemerkt)
    static let ziel: Reise = (try? Reise(id: "z_ny", jsonText: #"""
    {"id":"z_ny","name":"New York","start":"","end":"","ziel":1,
     "orte":[{"id":"g1","n":"New York","la":40.7128,"lo":-74.006,"r":30000}],
     "places":{"q1":{"id":"q1","n":"Ort 1","c":"essen","la":40.72,"lo":-73.99},
               "q2":{"id":"q2","n":"Ort 2","c":"sight","la":40.73,"lo":-73.99},
               "q3":{"id":"q3","n":"Ort 3","c":"kultur","la":40.74,"lo":-73.98},
               "q4":{"id":"q4","n":"Ort 4","c":"park","la":40.75,"lo":-73.97}}}
    """#)) ?? reise
    /// „Testreise“ wie der Web-Test, ohne Fotos (die Vorschau lädt nichts aus Firebase)
    static let reise: Reise = (try? Reise(id: "t_test", jsonText: #"""
    {"id":"t_test","name":"Testreise","start":"2026-12-11","end":"2026-12-16",
     "orte":[{"id":"o1","n":"New York","la":40.7128,"lo":-74.006,"from":"2026-12-11","to":"2026-12-16"}],
     "hotels":[{"id":"h1","n":"Hotel Test","la":40.7561,"lo":-73.993,"from":"2026-12-11","to":"2026-12-16"}],
     "lists":[{"id":"l_main","name":"Wunschliste"}],
     "places":{"p1":{"id":"p1","n":"Katz Deli","c":"essen","la":40.7223,"lo":-73.9874,"list":"l_main","note":"","addr":"Teststraße 1"},
               "p2":{"id":"p2","n":"Washington Square Park","c":"park","la":40.7308,"lo":-73.9973,"list":"l_main","note":"","addr":"Teststraße 1"},
               "p3":{"id":"p3","n":"MoMA","c":"kultur","la":40.7614,"lo":-73.9776,"list":"l_main","note":"","addr":"Teststraße 1"},
               "p4":{"id":"p4","n":"Brooklyn Bridge","c":"sight","la":40.7061,"lo":-73.9969,"list":"l_main","note":"","addr":"Teststraße 1"},
               "p5":{"id":"p5","n":"Fotospot Village","c":"sight","la":40.7336,"lo":-74.0027,"list":"l_main","note":"","addr":"Teststraße 1"},
               "p6":{"id":"p6","n":"Joe's Pizza","c":"essen","la":40.7306,"lo":-74.0021,"list":"l_main","note":"","addr":"Teststraße 1"},
               "p7":{"id":"p7","n":"High Line","c":"park","la":40.748,"lo":-74.0048,"list":"l_main","note":"","addr":"Teststraße 1"}},
     "order":{"2026-12-13":["p1","p2","p3"],"2026-12-12":["p4","p5"]},
     "done":{"p4":true,"p5":true},
     "rateU":{"u_me":{"p4":1,"p5":2,"p1":4}},
     "journal":{"2026-12-12":{"text":"Über die Brücke bei Sonnenaufgang, danach Kaffee in Dumbo.","hl":"Brooklyn Bridge"}}}
    """#)) ?? Reise(id: "leer", roh: .objekt([:]))

    /// „Portugal 2015“ wie der Web-Bildvergleich (nachgetragen, zwei Städte, ein Ort bewertet)
    static let nachgetragen: Reise = (try? Reise(id: "t_nach", jsonText: #"""
    {"id":"t_nach","name":"Portugal 2015","nach":1,"fin":true,"pz":{"y":2015},
     "orte":[{"id":"a","n":"Lissabon","la":38.72,"lo":-9.14,"pz":{"m":[7]}},{"id":"b","n":"Porto","la":41.15,"lo":-8.61}],
     "lists":[{"id":"l_main","name":"Wunschliste"}],
     "places":{"p1":{"id":"p1","n":"Belém","c":"sight","la":38.6916,"lo":-9.216,"list":"l_main","note":"","addr":""},
               "p2":{"id":"p2","n":"Ribeira","c":"sight","la":41.1407,"lo":-8.611,"list":"l_main","note":"","addr":""}},
     "done":{"p1":true,"p2":true},"rateU":{"u_me":{"p1":1}}}
    """#)) ?? Reise(id: "leer", roh: .objekt([:]))
}

#Preview("Rückblick") { gemerktRueckblickVorschau("rueckblick-reise")! }
#Preview("Story Zahlen") { gemerktRueckblickVorschau("rueckblick-story-2")! }
#Preview("PDF") { gemerktRueckblickVorschau("rueckblick-pdf")! }
#Preview("Nachgetragen") { gemerktRueckblickVorschau("nachgetragen-seite")! }
#Preview("Orte bewerten") { gemerktRueckblickVorschau("nachgetragen-bewerten")! }
#Preview("Orte nachtragen") { gemerktRueckblickVorschau("nachgetragen-orte")! }
#Preview("Gemerkt") { gemerktRueckblickVorschau("gemerkt-liste")! }
#Preview("Ziele") { gemerktRueckblickVorschau("ziele-seite")! }
#Preview("Zielseite") { gemerktRueckblickVorschau("ziel-seite")! }
