import Foundation

/// Beispielreise „New York und Boston“ für „Selbst ausprobieren“ im Rundgang. Liegt nur im Speicher, wird nie gespeichert.
/// Heute = Tag 2 von 7: Tag 1 besucht (Fotos, Notiz, Bewertungen), heute Platzhalter „Mittagessen“ mit drei Lokalen,
/// Flug Frankfurt – New York, zwei Ziele, eine Nacht ohne Unterkunft. Kennungen beginnen mit `bsp_`.
public enum BeispielNewYork {
    public static let reiseId = "bsp_ny"
    public static let ich = "bsp_ich", hannah = "bsp_hannah", jonas = "bsp_jonas", mira = "bsp_mira"
    /// Freund, der noch nicht mitreist (für „Einladen“)
    public static let ben = "bsp_ben"
    public static let namen: [(id: String, name: String)] = [(ich, "Du"), (hannah, "Hannah"), (jonas, "Jonas"), (mira, "Mira"), (ben, "Ben")]
    /// Fotos aus dem App-Paket: `bsp:<name>` → Bild `beispiel-<name>` (FotoLader); Quellen in `Yovamo/Rundgang/BILDER.md`
    public static let fotos = ["bruecke", "highline", "skyline"]
    /// Bildnachweis; ohne Eintrag gemeinfrei (CC0)
    public static let nachweis = ["highline": "Foto: Wil Fyfordy, CC BY-SA 4.0", "skyline": "Foto: NevinThompson, CC BY-SA 4.0"]
    public static func foto(_ n: String) -> String { "bsp:" + n }

    /// Tag, der schon vorbei ist (Rückblick, Bewerten)
    public static func gestern(_ heute: String) -> String { Datum.plus(heute, -1) }

    public static func reise(heute: String) -> Reise {
        let text = json(heute: heute)
        return (try? Reise(id: reiseId, jsonText: text)) ?? Reise(id: reiseId, roh: .objekt(["name": .text("New York und Boston")]))
    }

    static func json(heute: String) -> String {
        let t = (-1...6).map { Datum.plus(heute, $0) }   // t[0] = Tag 1 … t[6] = Tag 7
        return #"""
        {"id":"bsp_ny","name":"New York und Boston","start":"\#(t[0])","end":"\#(t[6])",
         "cover":{"mo":"newyork","ph":"mo:newyork"},
         "lists":[{"id":"l_main","n":"Gemerkt"}],
         "orte":[{"id":"o_ny","n":"New York","la":40.7128,"lo":-74.006,"from":"\#(t[0])","to":"\#(t[4])"},
                 {"id":"o_bo","n":"Boston","la":42.3601,"lo":-71.0589,"from":"\#(t[4])","to":"\#(t[6])"}],
         "hotels":[{"id":"bsp_h1","n":"Hotel am Washington Square","la":40.7322,"lo":-73.9986,"from":"\#(t[0])","to":"\#(t[4])","ci":"15:00","co":"11:00"},
                   {"id":"bsp_h2","n":"Pension am Hafen","la":42.3634,"lo":-71.0532,"from":"\#(t[4])","to":"\#(t[5])","ci":"15:00","co":"11:00"}],
         "flights":[{"id":"bsp_f1","no":"","dd":"\#(t[0])","ad":"\#(t[0])","dt":"08:30","at":"11:10",
                     "a":{"c":"FRA","n":"Frankfurt Airport","ci":"Frankfurt","la":50.0333,"lo":8.5706},
                     "b":{"c":"JFK","n":"John F. Kennedy Airport","ci":"New York","la":40.6413,"lo":-73.7781}}],
         "places":{\#(orte)},
         "order":{"\#(t[0])":["bsp_p1","bsp_p2"],
                  "\#(t[1])":["bsp_p3","bsp_p4","bsp_s1","bsp_p5"],
                  "\#(t[2])":["bsp_p6","bsp_p7"],
                  "\#(t[5])":["bsp_p8"]},
         "times":{"bsp_p3":"10:00","bsp_s1":"13:00"},
         "legMode":{"\#(t[1])|>bsp_p4":"walk","\#(t[1])|>bsp_p5":"bike"},
         "done":{"bsp_p1":true,"bsp_p2":true,"bsp_p3":true},
         "photos":{"bsp_p1":["bsp:bruecke","bsp:skyline"]},
         "rateU":{"bsp_ich":{"bsp_p1":1},"bsp_hannah":{"bsp_p1":1,"bsp_p2":2}},
         "journal":{"\#(t[0])":{"text":"Zu Fuß über die Brücke, danach mit einem Kaffee in den Park.","hl":"Brooklyn Bridge"}}}
        """#
    }

    private static let orte: String = {
        let l: [(String, String, String, Double, Double, String)] = [
            ("bsp_p1", "Brooklyn Bridge", "sight", 40.7061, -73.9969, "Brooklyn Bridge, New York"),
            ("bsp_p2", "Central Park", "park", 40.7712, -73.9742, "Central Park, New York"),
            ("bsp_p3", "Washington Square Park", "park", 40.7308, -73.9973, "Washington Square, New York"),
            ("bsp_p4", "High Line", "sight", 40.7480, -74.0048, "High Line, New York"),
            ("bsp_p5", "Museum of Modern Art", "kultur", 40.7614, -73.9776, "11 W 53rd St, New York"),
            ("bsp_p6", "Grand Central Terminal", "sight", 40.7527, -73.9772, "89 E 42nd St, New York"),
            ("bsp_p7", "The Morgan Library", "kultur", 40.7492, -73.9814, "225 Madison Ave, New York"),
            ("bsp_p8", "Boston Common", "park", 42.3550, -71.0656, "139 Tremont St, Boston"),
            ("bsp_r1", "Katz’s Delicatessen", "essen", 40.7223, -73.9874, "205 E Houston St, New York"),
            ("bsp_r2", "Joe’s Pizza", "essen", 40.7306, -74.0021, "7 Carmine St, New York"),
            ("bsp_r3", "Chelsea Market", "essen", 40.7424, -74.0060, "75 9th Ave, New York"),
            ("bsp_g1", "Top of the Rock", "sight", 40.7593, -73.9794, "30 Rockefeller Plaza, New York"),
            ("bsp_g2", "Whitney Museum", "kultur", 40.7396, -74.0089, "99 Gansevoort St, New York"),
        ]
        let o = l.map { #""\#($0.0)":{"id":"\#($0.0)","n":"\#($0.1)","c":"\#($0.2)","la":\#($0.3),"lo":\#($0.4),"list":"l_main","note":"","addr":"\#($0.5)"}"# }
        return (o + [#""bsp_s1":{"id":"bsp_s1","k":"slot","n":"Mittagessen","st":"mi","c":"essen","alt":["bsp_r1","bsp_r2","bsp_r3"]}"#]).joined(separator: ",")
    }()

    /// Gemerktes Ziel „Lissabon“ für „Ziele für irgendwann“
    public static let zielId = "bsp_lis"
    public static let ziel: Reise = (try? Reise(id: zielId, jsonText: #"""
    {"id":"bsp_lis","name":"Lissabon","start":"","end":"","ziel":1,
     "orte":[{"id":"g1","n":"Lissabon","la":38.7223,"lo":-9.1393,"r":20000}],
     "lists":[{"id":"l_main","n":"Gemerkt"}],
     "places":{"bsp_z1":{"id":"bsp_z1","n":"Miradouro da Graça","c":"sight","la":38.7166,"lo":-9.1312,"list":"l_main"},
               "bsp_z2":{"id":"bsp_z2","n":"Time Out Market","c":"essen","la":38.7069,"lo":-9.1459,"list":"l_main"},
               "bsp_z3":{"id":"bsp_z3","n":"LX Factory","c":"sight","la":38.7035,"lo":-9.1787,"list":"l_main"}}}
    """#)) ?? Reise(id: zielId, roh: .objekt(["name": .text("Lissabon"), "ziel": .zahl(1)]))

    /// Ausgaben für die Abrechnung (Reisewährung Euro, eine in US-Dollar)
    public static func ausgaben(jetzt: Double) -> [Abrechnung.Eintrag] {
        func e(_ id: String, _ titel: String, _ cent: Int, _ waehrung: String, _ zahler: String, _ tage: Double) -> Abrechnung.Eintrag {
            let zeit = Int(jetzt - tage * 86_400_000), je = cent / 3
            return Abrechnung.Eintrag(id: id, titel: titel, betrag: cent, waehrung: waehrung, zahler: zahler,
                                      anteile: [ich: je, hannah: je, jonas: cent - 2 * je], datum: zeit, von: zahler, angelegt: zeit)
        }
        return [e("bsp_k1", "Unterkunft New York", 48_000, "EUR", ich, 1), e("bsp_k2", "Museum", 7_500, "USD", hannah, 0),
                e("bsp_k3", "Abendessen", 9_600, "EUR", jonas, 0)]
    }

    /// Fester Kurs nur für das Beispiel, damit die Abrechnung ohne Netz rechnet
    public static var abrechnung: Abrechnung.Konfig {
        var k = Abrechnung.Konfig()
        k.kurse = ["USD": 0.9]
        return k
    }
}
