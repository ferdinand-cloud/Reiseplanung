import SwiftUI
import YovamoKern

/// Füllt die Modelle der App für die Beispielreise (nur solange `Beispielschutz.an`; die meisten Modelle haben dafür eine
/// eigene Fassung, gemeinsame Speicher bekommen nur Kennungen mit `bsp_` dazu).
enum BeispielDaten {
    static let ich = BeispielNewYork.ich
    private static var jetzt: Double { Date().timeIntervalSince1970 * 1000 }

    static var reise: Reise { BeispielNewYork.reise(heute: heuteSchluessel()) }

    static func kopf(beobachter: Bool) -> ReiseKopf {
        let b = BeispielNewYork.self
        let besitzer = beobachter ? b.hannah : ich
        let felder: [String: Any] = [
            "json": (try? reise.roh.jsonText()) ?? "{}", "owner": besitzer,
            "members": beobachter ? [b.hannah, b.jonas, ich] : [ich, b.hannah, b.jonas, b.mira],
            "viewers": beobachter ? [ich] : [b.mira],
        ]
        return ReiseKopf(id: b.reiseId, felder: felder)
    }

    static func einrichten(beobachter: Bool) {
        let b = BeispielNewYork.self
        for (u, n) in b.namen {
            var p = Profil(); p.name = n; p.nameKlein = n.lowercased(); p.freunde = 3
            ProfilLader.shared.vorschau(u, p)
        }
        let freunde = [b.hannah, b.jonas, b.mira, b.ben]
        FreundeModell.shared.vorschau(ich: ich, freunde: freunde, mails: [b.ben: "ben@example.com"])
        AnkuendigenModell.shared.vorschau(ich: ich, eigene: [], eingang: [], tipps: [],
                                          gruppen: [Freundesgruppe(id: "bsp_g", name: "Familie", mitglieder: [b.mira])])
        standort()
        chat()
        entdecken()
        TeilenVorschau.reisen = [b.reiseId: reise.roh]
        if let bild = UIImage(named: "beispiel-skyline") {
            TeilenVorschau.story = (bild, "Was für ein Blick!",
                                    StoryOrt(name: "Manhattan Bridge", kategorie: "sight", breite: 40.7075, laenge: -73.9908, adresse: "", reise: reise.name))
        }
    }

    /// vor dem Ausschalten des Schutzes: Vorschau-Werte zurücknehmen, sonst zeigte die App weiter Beispiele
    static func aufraeumen() {
        EntdeckenModell.vorschau = nil
        TeilenVorschau.reisen = nil
        TeilenVorschau.story = nil
        ProfilVorschau.beitraege = nil
        for k in GespraechModell.vorschau.keys where k.contains("bsp") { GespraechModell.vorschau[k] = nil }
        UserDefaults().removePersistentDomain(forName: ablage)
    }

    /// Karteneinstellungen im Beispiel landen in einer eigenen Ablage, die danach gelöscht wird
    static let ablage = "rundgang.beispiel"

    private static func standort() {
        let j = jetzt, b = BeispielNewYork.self
        let e = StandortEinstellung(felder: ["on": true, "dur": "1h", "bis": NSNumber(value: j + 3_600_000), "nf": "off",
                                             "je": [b.hannah: "e", b.jonas: "e"], "show": true])
        let liste = [
            FreundPosition(uid: b.hannah, breite: 40.7484, laenge: -73.9967, genauigkeit: .genau, stadt: "New York, Chelsea", um: j - 4 * 60_000, ablauf: j + 86_400_000),
            FreundPosition(uid: b.jonas, breite: 40.7359, laenge: -73.9911, genauigkeit: .genau, stadt: "New York, Union Square", um: j - 9 * 60_000, ablauf: j + 86_400_000),
        ]
        FreundeStandort.shared.offen = nil
        FreundeStandort.shared.vorschau(uid: ich, einstellung: e, liste: liste, ich: nil)
    }

    static let chatId = ChatKennung.reisechat(BeispielNewYork.reiseId)

    private static func chat() {
        let n = Int64(jetzt), b = BeispielNewYork.self
        let namen = Dictionary(uniqueKeysWithValues: b.namen.map { ($0.id, $0.name) })
        let felder: [String: Any] = ["grp": true, "trip": b.reiseId, "members": [ich, b.hannah, b.jonas], "names": namen, "at": n - 60_000,
                                     "last": ["t": "Ich bin für Joe’s Pizza", "from": b.hannah, "at": n - 60_000] as [String: Any]]
        let m = ChatModell.shared
        m.vorschauFuellen(ich: ich, chats: [Chat(id: chatId, felder: felder, ich: ich)], gelesen: [chatId: n])
        m.personen.vorschau(namen)
        GespraechModell.vorschau[chatId] = nachrichten(n)
        m.geladen = GespraechModell.vorschau.filter { $0.key == chatId }
    }

    private static func nachrichten(_ n: Int64) -> [ChatNachricht] {
        let b = BeispielNewYork.self
        let katz: [String: Any] = ["n": "Katz’s Delicatessen", "c": "essen", "la": 40.7223, "lo": -73.9874, "addr": "205 E Houston St"]
        let stopps: [[String: Any]] = [["n": "Washington Square Park", "c": "park"], ["n": "High Line", "c": "sight"], ["n": "Museum of Modern Art", "c": "kultur"]]
        let tag: [String: Any] = ["dn": 2, "dt": "Heute", "trip": "New York und Boston", "km": 7.4, "st": stopps]
        let umfrage: [String: Any] = ["q": "Wo essen wir zu Mittag?", "o": [["t": "Katz’s Delicatessen"], ["t": "Joe’s Pizza"], ["t": "Chelsea Market"]]]
        let l: [(String, [String: Any])] = [
            ("bsp_m1", ["from": b.jonas, "t": "Guten Morgen! Was steht heute an?", "at": n - 7_200_000]),
            ("bsp_m2", ["from": ich, "t": "", "at": n - 7_100_000, "day": tag]),
            ("bsp_m3", ["from": b.hannah, "t": "", "at": n - 3_600_000, "place": katz]),
            ("bsp_m4", ["from": ich, "at": n - 1_800_000, "poll": umfrage, "pv": [b.hannah: [1], b.jonas: [0]]]),
            ("bsp_m5", ["from": b.hannah, "t": "Ich bin für Joe’s Pizza", "at": n - 60_000]),
        ]
        return l.map { ChatNachricht(id: $0.0, felder: $0.1) }
    }

    private static func beitrag(_ id: String, _ von: String, _ n: String, _ c: String, _ la: Double, _ lo: Double, _ foto: String,
                                _ note: String, _ wert: Double) -> Beitrag {
        let roh: [String: JSONWert] = ["n": .text(n), "c": .text(c), "la": .zahl(la), "lo": .zahl(lo), "trip": .text("New York"),
                                       "note": .text(note), "rating": .zahl(wert), "at": .zahl(jetzt - 86_400_000),
                                       "photos": .liste([.text(BeispielNewYork.foto(foto))]),
                                       "cr": .liste(BeispielNewYork.nachweis[foto].map { [.text($0)] } ?? [])]
        return Beitrag(id: id, von: von, roh: .objekt(roh))
    }

    private static func entdecken() {
        let b = BeispielNewYork.self
        let hannah = [
            beitrag("bsp_b1", b.hannah, "Brooklyn Bridge", "sight", 40.7061, -73.9969, "bruecke", "Früh am Morgen ist kaum jemand da.", 1),
            beitrag("bsp_b2", b.hannah, "High Line", "sight", 40.7480, -74.0048, "highline", "Vom Norden nach Süden laufen.", 1),
        ]
        let jonas = [beitrag("bsp_b3", b.jonas, "Manhattan Bridge", "aussicht", 40.7075, -73.9908, "skyline", "Zu Fuß rüber, kurz vor Sonnenuntergang.", 2)]
        EntdeckenModell.vorschau = [b.hannah: hannah, b.jonas: jonas]
        EntdeckenModell.shared.beispielFuellen()
    }
}
