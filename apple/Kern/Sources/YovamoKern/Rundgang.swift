import Foundation

/// Rundgang „Was kann Yovamo?“ (Skript freigegeben von Ferdinand 24.12.2026, nur iPhone-App): Texte, Reihenfolge und Wege.
/// Einzige Quelle für alle Karten; Oberfläche in `Yovamo/Rundgang/`. Bilder heißen `rundgang-<Kennung>` („1.1“ → `rundgang-1-1`).
public enum Rundgang {
    /// Weg nach Anlass (Karte 0.2 „Was hast du als Nächstes vor?“)
    public enum Weg: String, Codable, CaseIterable, Sendable {
        case planen, unterwegs, mitverfolgen, alles

        /// Kapitel in der Reihenfolge des Wegs: erst die passenden, dann die übrigen
        public var kapitel: [Int] {
            switch self {
            case .planen: [1, 2, 4, 6, 3, 5]
            case .unterwegs: [3, 4, 5, 1, 2, 6]
            case .mitverfolgen: [Rundgang.beobachter]
            case .alles: [1, 2, 3, 4, 5, 6]
            }
        }
    }

    /// Echte Stelle der App, die „Selbst ausprobieren“ öffnet
    public enum Ziel: String, CaseIterable, Sendable {
        case neueReise, planer, unterkuenfte, flug
        case karteTag, karteSuche, tagesplan, etappe, platzhalter
        case heute, ortskarte, ortFotos, offline
        case einladen, reisechat, abrechnung, freundeKarte
        case rueckblick, sichtbarkeit, story, bewerten
        case entdecken, ziele, ankuendigen, freunde
        case beobachterStart, beobachterTag, beobachterFoto, beobachterMitteilungen, beobachterMerken
    }

    public struct Karte: Identifiable, Equatable, Sendable {
        /// „1.1“, „B3“
        public let id: String
        public let kapitel: Int
        public let titel: String
        public let text: String
        /// kleine Zeile darunter
        public let hinweis: String?
        /// SF-Symbol, solange es keine Aufnahme gibt
        public let symbol: String
        public let ziel: Ziel?

        public var bild: String { "rundgang-" + id.lowercased().replacingOccurrences(of: ".", with: "-") }

        init(_ id: String, _ kapitel: Int, _ titel: String, _ text: String, _ symbol: String, _ ziel: Ziel?, hinweis: String? = nil) {
            self.id = id; self.kapitel = kapitel; self.titel = titel; self.text = text
            self.symbol = symbol; self.ziel = ziel; self.hinweis = hinweis
        }
    }

    /// Kapitelnummer des Beobachter-Wegs (B1–B6)
    public static let beobachter = 8
    public static let ende = 7

    public static func kapitelName(_ k: Int) -> String {
        switch k {
        case 0: "Willkommen"
        case 1: "Reise anlegen"
        case 2: "Tage planen"
        case 3: "Unterwegs"
        case 4: "Gemeinsam reisen"
        case 5: "Erinnern und teilen"
        case 6: "Entdecken"
        case beobachter: "Mitverfolgen"
        default: "Los geht’s"
        }
    }

    public static let willkommen = "0.1", wahl = "0.2", schluss = "7.1"

    public static let karten: [Karte] = start + reiseKarten + unterwegsKarten + teilenKarten + beobachterKarten + [
        Karte("7.1", ende, "Bereit für deine Reise?",
              "Leg jetzt deine erste Reise an oder schau dich weiter in der Beispielreise um. Bald hilft dir Tavi, unser KI-Assistent, beim Planen, per Text oder Sprache.",
              "globe.europe.africa", nil, hinweis: "Den Rundgang findest du jederzeit unter Profil › Einstellungen › Hilfe und Info."),
    ]

    private static let start: [Karte] = [
        Karte("0.1", 0, "Reisen mit den Tipps deiner Freunde",
              "Yovamo bringt Planen, Unterwegssein und Erinnern zusammen. Statt anonymer Sterne siehst du, was Menschen empfehlen, denen du vertraust.",
              "globe.europe.africa", nil),
        Karte("0.2", 0, "Was hast du als Nächstes vor?", "", "signpost.right.and.left", nil),
    ]

    private static let reiseKarten: [Karte] = [
        Karte("1.1", 1, "Eine Reise in Sekunden",
              "Gib Name, Ziele und Zeitraum ein. Noch nicht sicher? Lass den Termin offen, dann wartet die Reise als Option.", "suitcase", .neueReise),
        Karte("1.2", 1, "Der Planer",
              "Deine Reise liegt wie ein Faden vor dir: Ziele mit Nächten, dazwischen die Fahrt. Mit − und + verteilst du die Nächte.", "point.topleft.down.to.point.bottomright.curvepath", .planer),
        Karte("1.3", 1, "Unterkünfte",
              "Für jede Nacht siehst du, wo ihr schlaft. Offene Nächte fallen sofort auf, Kandidaten planst du mit einem Tipp ein.", "bed.double", .unterkuenfte),
        Karte("1.4", 1, "Flüge",
              "Trag Flüge mit Flughafen und Ortszeit ein. Auf der Karte verbindet eine Linie deine Ziele.", "airplane", .flug),
        Karte("2.1", 2, "Dein Tag auf der Karte",
              "Wähle oben den Tag. Links stehen deine Stopps als Linie, die Karte zeigt die Wege dazwischen.", "map", .karteTag),
        Karte("2.2", 2, "Orte sammeln",
              "Mit der Suche findest du Cafés, Museen und mehr. Was dich interessiert, legst du mit dem Lesezeichen unter Gemerkt ab.", "bookmark", .karteSuche),
        Karte("2.3", 2, "Einplanen und ordnen",
              "Mit + legst du einen Ort auf einen Tag. Gedrückt halten und ziehen ändert die Reihenfolge, die Route passt sich an.", "list.bullet", .tagesplan),
        Karte("2.4", 2, "Wege zwischen den Stopps",
              "Tippe auf eine Etappe: zu Fuß, mit Bahn und Bus, Rad oder Auto. Bei Bahn und Bus siehst du Verbindungen mit Umstiegen.", "tram", .etappe),
        Karte("2.5", 2, "Noch unentschieden?",
              "Leg einen Platzhalter wie „Mittagessen“ mit Alternativen an und lasst im Reisechat abstimmen.", "fork.knife", .platzhalter),
    ]

    private static let unterwegsKarten: [Karte] = [
        Karte("3.1", 3, "Heute auf einen Blick",
              "Am Reisetag öffnet Yovamo direkt deinen Tag. Oben steht, was als Nächstes kommt.", "sun.max", .heute),
        Karte("3.2", 3, "Hinführen lassen",
              "Starte die Navigation zum nächsten Stopp direkt in der App, mit Ansagen. Angekommen? Abhaken und weiter.", "figure.walk", .ortskarte),
        Karte("3.3", 3, "Fotos landen am richtigen Ort",
              "Füge Fotos hinzu, Yovamo liest den Aufnahmeort aus dem Foto und legt es zum passenden Stopp.", "photo", .ortFotos),
        Karte("3.4", 3, "Auch ohne Netz",
              "Lade Karte und Bahnnetz vorher herunter. Ohne Netz gehen Plan, Standort und Fotos weiter, hochgeladen wird später.", "arrow.down.circle", .offline),
        Karte("4.1", 4, "Freunde mitnehmen",
              "Lade Freunde ein: Mitreisende planen mit, Beobachter verfolgen die Reise und sehen nur, was ihr freigebt.", "person.badge.plus", .einladen),
        Karte("4.2", 4, "Reisechat",
              "Jede Reise hat ihren eigenen Chat. Orte, Tage und Fotos erscheinen dort als Karten, ein Tipp öffnet sie.", "bubble.left", .reisechat),
        Karte("4.3", 4, "Wer hat was bezahlt?",
              "Trag Ausgaben ein, auch in fremder Währung. Am Ende zeigt Yovamo, wer wem wie viel schuldet.", "creditcard", .abrechnung),
        Karte("4.4", 4, "Wo sind die anderen?",
              "Teile deinen Standort mit Freunden für eine Weile und so genau du willst. Du kannst jederzeit pausieren.", "location", .freundeKarte),
    ]

    private static let teilenKarten: [Karte] = [
        Karte("5.1", 5, "Jeder Tag als Rückblick",
              "Aus Stopps, Fotos und Notizen entsteht für jeden Tag ein Rückblick mit animierter Route.", "clock.arrow.circlepath", .rueckblick),
        Karte("5.2", 5, "Du entscheidest, wer was sieht",
              "Für jedes Foto und jeden Ort wählst du: Privat, Reise, Freunde oder Alle. Privat bleibt privat.", "eye", .sichtbarkeit),
        Karte("5.3", 5, "Stories und Highlights",
              "Teile Momente als Story für 24 Stunden. Was bleiben soll, sammelst du als Highlight in deinem Profil.", "camera.circle", .story),
        Karte("5.4", 5, "Bewerten",
              "Bewerte besuchte Orte von Outstanding bis Bad. So werden deine Erfahrungen zu Tipps für Freunde.", "star", .bewerten),
        Karte("6.1", 6, "Tipps zum Durchwischen",
              "Wische durch Fotos und Bewertungen von Freunden und der Community, passend zu deinem Ziel. Ein Tipp aufs Lesezeichen merkt den Ort.", "safari", .entdecken),
        Karte("6.2", 6, "Ziele für irgendwann",
              "Sammle Orte für später in Zielen, auch ohne geplante Reise. Links aus Google Maps oder Instagram kannst du einfügen.", "mappin.and.ellipse", .ziele),
        Karte("6.3", 6, "Freunde nach Tipps fragen",
              "Kündige deine Reise an, und Freunde schicken dir ihre Tipps direkt in die Reise.", "megaphone", .ankuendigen),
        Karte("6.4", 6, "Freunde, Abos, Gruppen",
              "Freunde können mitreisen und sehen Freunde-Inhalte. Creator abonnierst du auch ohne Freundschaft. Gruppen wie „Familie“ siehst nur du.", "person.2", .freunde),
    ]

    private static let beobachterKarten: [Karte] = [
        Karte("B1", beobachter, "Willkommen an Bord",
              "{Name} nimmt dich mit nach {Ziel}. Du siehst Plan, Karte, Fotos und Rückblicke. Ändern können nur die Mitreisenden.", "eye", nil),
        Karte("B2", beobachter, "Was gerade passiert",
              "Beim Öffnen siehst du Ortszeit und Wetter am Ziel und was seit deinem letzten Besuch neu ist.", "clock", .beobachterStart),
        Karte("B3", beobachter, "Den Tag verfolgen",
              "Im Tagesplan stehen alle Stopps, abgehakte sind schon besucht. Auf der Karte erscheinen die Orte mit ihren Fotos.", "list.bullet", .beobachterTag,
              hinweis: "Private Orte, Notizen und Fotos der Reisenden bleiben unsichtbar, Herunterladen nur für Mitreisende."),
        Karte("B4", beobachter, "Mitfiebern",
              "Zeig mit dem Herz, was dir gefällt, und kommentiere Fotos. Die Reisenden sehen es sofort.", "heart", .beobachterFoto),
        Karte("B5", beobachter, "Nichts verpassen",
              "Neue Fotos und abgeschlossene Tage meldet dir Yovamo als Mitteilung. Ein Tipp bringt dich direkt dorthin.", "bell", .beobachterMitteilungen),
        Karte("B6", beobachter, "Selbst losreisen?",
              "Merke dir Orte aus dieser Reise für deine eigene. Mit einem Konto planst du deine nächste Reise selbst.", "bookmark", .beobachterMerken),
    ]

    public static func karte(_ id: String) -> Karte? { karten.first { $0.id == id } }

    /// Weitere Karten hinter „Mehr dazu“ (nur an der ersten Karte eines Kapitels 1–6)
    public static func mehr(_ k: Karte) -> Int {
        guard (1...6).contains(k.kapitel), k.id.hasSuffix(".1") else { return 0 }
        return karten.filter { $0.kapitel == k.kapitel }.count - 1
    }

    /// Einladung, aus der jemand kommt: Name der Reisenden und Ziel für Karte B1, Reise zum Ansehen
    public struct Einladung: Codable, Equatable, Sendable {
        public var reise: String
        public var name: String
        public var ziel: String
        public init(reise: String, name: String, ziel: String) { self.reise = reise; self.name = name; self.ziel = ziel }
        /// ohne echte Einladung zeigt der Weg die Beispielreise von Hannah
        public static let beispiel = Einladung(reise: "", name: "Hannah", ziel: "New York")
    }

    public static func text(_ k: Karte, einladung: Einladung?) -> String {
        let e = einladung ?? .beispiel
        return k.text.replacingOccurrences(of: "{Name}", with: e.name.isEmpty ? "Jemand" : e.name)
            .replacingOccurrences(of: "nach {Ziel}", with: e.ziel.isEmpty ? "auf die Reise" : "nach " + e.ziel)
    }

    /// Wo jemand im Rundgang steht; wird auf dem Gerät gemerkt und später fortgesetzt
    public struct Stand: Codable, Equatable, Sendable {
        public private(set) var weg: Weg?
        /// Kapitel, deren weitere Karten mit „Mehr dazu“ geöffnet wurden
        public private(set) var vertieft: Set<Int> = []
        public private(set) var karte: String = Rundgang.willkommen
        public private(set) var einladung: Einladung?

        public init(einladung: Einladung? = nil) {
            self.einladung = einladung
            if einladung != nil { weg = .mitverfolgen }
        }

        /// Karten in der Reihenfolge des Wegs. Ohne gewählten Weg nur Willkommen und Wahl.
        public var reihe: [Karte] {
            var ids = [Rundgang.willkommen]
            if einladung == nil { ids.append(Rundgang.wahl) }
            guard let weg else { return ids.compactMap(Rundgang.karte) }
            for k in weg.kapitel {
                let alle = Rundgang.karten.filter { $0.kapitel == k }
                let ganz = k == Rundgang.beobachter || vertieft.contains(k)
                ids += (ganz ? alle : Array(alle.prefix(1))).map(\.id)
            }
            ids.append(Rundgang.schluss)
            return ids.compactMap(Rundgang.karte)
        }

        public var stelle: Int { reihe.firstIndex { $0.id == karte } ?? 0 }
        public var aktuell: Karte { reihe[stelle] }
        public var amEnde: Bool { karte == Rundgang.schluss }
        public var begonnen: Bool { karte != Rundgang.willkommen && !amEnde }

        /// Fortschrittsbalken je Kapitel: Anteil 0…1 der gesehenen Karten
        public var balken: [Double] {
            let r = reihe, i = stelle
            var kapitel: [Int] = []
            for k in r where kapitel.last != k.kapitel { kapitel.append(k.kapitel) }
            // vor der Wahl stehen die übrigen Kapitel noch leer da, damit der Balken danach nicht umspringt
            var b = kapitel.map { k -> Double in
                let stellen = r.indices.filter { r[$0].kapitel == k }
                return Double(stellen.filter { $0 <= i }.count) / Double(max(1, stellen.count))
            }
            if weg == nil { b += Array(repeating: 0, count: 7) }
            return b
        }

        @discardableResult
        public mutating func weiter() -> Bool {
            let r = reihe, i = stelle
            guard i + 1 < r.count else { return false }
            karte = r[i + 1].id
            return true
        }

        @discardableResult
        public mutating func zurueck() -> Bool {
            let i = stelle
            guard i > 0 else { return false }
            karte = reihe[i - 1].id
            return true
        }

        /// Weg gewählt (Karte 0.2): weiter mit seiner ersten Karte
        public mutating func waehlen(_ w: Weg) {
            weg = w
            vertieft = []
            if let i = reihe.firstIndex(where: { $0.kapitel != 0 }) { karte = reihe[i].id }
        }

        /// „Mehr dazu“: weitere Karten des Kapitels einreihen und zur nächsten gehen
        public mutating func vertiefen() {
            let k = aktuell
            guard Rundgang.mehr(k) > 0 else { return }
            vertieft.insert(k.kapitel)
            weiter()
        }

        /// zu einer Karte springen (nur, wenn sie zum Weg gehört)
        public mutating func springen(_ id: String) {
            if reihe.contains(where: { $0.id == id }) { karte = id }
        }

        /// von vorn, wenn der Rundgang schon zu Ende war
        public mutating func neuWennFertig() { if amEnde { self = Stand(einladung: einladung) } }

        // Ein Stand aus einer älteren Fassung darf nie auf einer Karte stehen, die es nicht mehr gibt
        public static func lesen(_ d: Data?) -> Stand? {
            guard let d, let s = try? JSONDecoder().decode(Stand.self, from: d), s.reihe.contains(where: { $0.id == s.karte }) else { return nil }
            return s
        }
        public var daten: Data? { try? JSONEncoder().encode(self) }
    }

    /// Frage nach der ersten Anmeldung: nur neue Konten (≤ 7 Tage wie die Web-Demo), einmal, nicht wenn der Rundgang schon lief
    public static func fragen(erstellt: Date?, jetzt: Date, schonGefragt: Bool, schonGesehen: Bool) -> Bool {
        guard !schonGefragt, !schonGesehen, let erstellt else { return false }
        return jetzt.timeIntervalSince(erstellt) < 7 * 86_400
    }
}
