import Foundation

/// Beispielreise „Lissabon und Porto“ für die Vorschau ohne Firebase (Bildvergleich mit der Web-App).
/// Gleiche Daten wie tests/vergleich/web-bilder.mjs: heute = Tag 3 von 6, zwei Ziele, Flug, Unterkunft, Platzhalter.
public enum Beispielreise {
    public static func reise(heute: String) -> Reise {
        let d = { (n: Int) in Datum.plus(heute, n) }
        let orte: [(String, String, String, Double, Double)] = [
            ("p1", "Castelo de São Jorge", "sight", 38.7139, -9.1335), ("p2", "Time Out Market", "essen", 38.7069, -9.1459),
            ("p3", "Miradouro da Graça", "sight", 38.7166, -9.1312), ("p4", "Pastéis de Belém", "cafe", 38.6975, -9.2032),
            ("p5", "Mosteiro dos Jerónimos", "kultur", 38.6979, -9.2068), ("p6", "LX Factory", "sight", 38.7035, -9.1787),
            ("p7", "Cervejaria Ramiro", "essen", 38.7209, -9.1355), ("p8", "Livraria Lello", "kultur", 41.1469, -8.6149),
            ("h2", "Porto Hostel", "hotel", 41.1496, -8.6109),
        ]
        var places: [String: JSONWert] = [:]
        for o in orte {
            places[o.0] = .objekt(["id": .text(o.0), "n": .text(o.1), "c": .text(o.2), "la": .zahl(o.3), "lo": .zahl(o.4),
                                   "list": .text("l_main"), "note": .text(""), "addr": .text("Rua Exemplo 1, Lisboa")])
        }
        places["s1"] = .objekt(["id": .text("s1"), "k": .text("slot"), "n": .text("Abendessen"), "st": .text("ab"), "c": .text("essen"),
                                "alt": .liste([.text("p7"), .text("p2")])])
        let flughafen = { (c: String, n: String, ci: String, la: Double, lo: Double) -> JSONWert in
            .objekt(["c": .text(c), "n": .text(n), "ci": .text(ci), "la": .zahl(la), "lo": .zahl(lo)])
        }
        let roh: JSONWert = .objekt([
            "id": .text("t_lis"), "name": .text("Lissabon und Porto"), "start": .text(d(-2)), "end": .text(d(3)),
            "lists": .liste([.objekt(["id": .text("l_main"), "n": .text("Gemerkt")])]),
            "orte": .liste([
                .objekt(["id": .text("o1"), "n": .text("Lissabon"), "la": .zahl(38.7223), "lo": .zahl(-9.1393), "from": .text(d(-2)), "to": .text(d(1))]),
                .objekt(["id": .text("o2"), "n": .text("Porto"), "la": .zahl(41.1579), "lo": .zahl(-8.6291), "from": .text(d(1)), "to": .text(d(3))]),
            ]),
            "hotels": .liste([.objekt(["id": .text("h1"), "n": .text("Casa do Bairro"), "la": .zahl(38.7131), "lo": .zahl(-9.1430),
                                       "from": .text(d(-2)), "to": .text(d(1)), "ci": .text("15:00"), "co": .text("11:00")])]),
            "flights": .liste([.objekt(["id": .text("f1"), "a": flughafen("MUC", "Munich Airport", "Munich", 48.35, 11.79),
                                        "b": flughafen("LIS", "Humberto Delgado Airport", "Lisbon", 38.78, -9.14),
                                        "dd": .text(d(-2)), "ad": .text(d(-2)), "dt": .text("07:10"), "at": .text("09:25"), "no": .text("LH 1166")])]),
            "places": .objekt(places),
            "order": .objekt([d(0): .liste([.text("p1"), .text("p3"), .text("s1")]), d(-1): .liste([.text("p4"), .text("p5"), .text("p6")])]),
            "done": .objekt(["p4": .zahl(1), "p5": .zahl(1), "p6": .zahl(1)]),
            "times": .objekt(["s1": .text("19:30"), "p1": .text("10:00")]),
        ])
        return Reise(id: "t_lis", roh: roh)
    }
}
