import Foundation

/// Eine Story auf dem Weg nach oben (Ferdinand 25.12.2026: „man weiß nicht, ob die Story jetzt hochgeladen wurde“).
/// Die Kennung steht schon vor dem ersten Versuch fest und ist zugleich Dokument- und Dateiname: Doppeltipp, erneuter Versuch
/// nach einem Funkloch und Neustart der App treffen immer dieselbe Story, nie eine zweite.
public struct StoryAuftrag: Codable, Sendable, Identifiable, Equatable {
    /// Ort `pl` = {n, c, la, lo, addr}
    public struct Ort: Codable, Sendable, Equatable {
        public var name, kategorie, adresse: String
        public var breite, laenge: Double
        public init(name: String, kategorie: String, breite: Double, laenge: Double, adresse: String) {
            self.name = name; self.kategorie = kategorie; self.breite = breite; self.laenge = laenge; self.adresse = adresse
        }
    }

    /// geteilte Story einer anderen Person `rp` = {o, s, n}
    public struct Quelle: Codable, Sendable, Equatable {
        public var besitzer, story, name: String
        public init(besitzer: String, story: String, name: String) { self.besitzer = besitzer; self.story = story; self.name = name }
    }

    public enum Zustand: String, Codable, Sendable {
        /// wird gerade hochgeladen
        case laeuft
        /// kein Netz oder App im Hintergrund beendet: geht von selbst weiter
        case wartet
        /// fehlgeschlagen, erneuter Versuch von Hand oder sobald wieder Netz da ist
        case fehler
        /// Server lehnt ab (Rechte): nur von Hand erneut
        case abgelehnt
        /// die App endete mitten im Versuch, ohne vorher in den Hintergrund zu gehen (Absturz): nur von Hand erneut,
        /// sonst könnte ein Auftrag die App bei jedem Start wieder abstürzen lassen
        case unterbrochen
        /// beim Server angekommen
        case fertig

        /// „Nicht geteilt“: die Person entscheidet (Erneut versuchen · Verwerfen)
        public var nichtGeteilt: Bool { self == .fehler || self == .abgelehnt || self == .unterbrochen }
    }

    public let id: String
    public let ich: String
    public var name = ""
    public var text = ""
    /// „f“ Freunde, „a“ Freunde + Abonnenten, „g“ Gruppe (`an`)
    public var stufe = "f"
    public var an: [String]?
    public var markiert: [String] = []
    public var stunden = 48
    public var ort: Ort?
    public var reise = ""
    public var teilbar = true
    public var engeFreunde = false
    public var quelle: Quelle?
    /// kleines Bild `th` (data:…)
    public var vorschau = ""
    /// getippt auf „Teilen“ (ms)
    public var um: Double
    public var zustand = Zustand.laeuft

    public init(id: String = StoryPostausgang.kennung(), ich: String, um: Double) {
        self.id = id
        self.ich = ich
        self.um = um
    }

    public var ablauf: Double { um + Double(stunden) * 3_600_000 }
}

/// Liste der Stories auf dem Weg nach oben (reine Regeln, Hochladen und Ablage in der App: Teilen/StoryHochladen)
public struct StoryPostausgang: Sendable, Equatable {
    public private(set) var auftraege: [StoryAuftrag]

    /// Nach dem Start: `laeuft` steht nur dann noch in der Ablage, wenn die App im Vordergrund mitten im Versuch endete
    /// (beim Wechsel in den Hintergrund legt die App `wartet` ab, siehe `ablage`)
    public init(_ gespeichert: [StoryAuftrag] = []) {
        auftraege = gespeichert.filter { $0.zustand != .fertig }.map {
            var a = $0
            if a.zustand == .laeuft { a.zustand = .unterbrochen }
            return a
        }
        .sorted { $0.um < $1.um }
    }

    /// Laufende Aufträge, wie sie auf dem Gerät stehen sollen. Im Hintergrund darf iOS die App jederzeit beenden, das ist kein Absturz.
    public func ablage(imHintergrund: Bool) -> [StoryAuftrag] {
        auftraege.filter { $0.zustand == .laeuft }.map { Self.ablage($0, imHintergrund: imHintergrund) }
    }

    public static func ablage(_ a: StoryAuftrag, imHintergrund: Bool) -> StoryAuftrag {
        guard imHintergrund, a.zustand == .laeuft else { return a }
        var b = a
        b.zustand = .wartet
        return b
    }

    /// Kennung wie Firestore: 20 Zeichen A–Z, a–z, 0–9 (Storage-Regel: [A-Za-z0-9_-])
    public static func kennung() -> String {
        let z = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789")
        return String((0..<20).map { _ in z[Int.random(in: 0..<z.count)] })
    }

    /// Neue Story aufnehmen; dieselbe Kennung noch einmal (Doppeltipp) ändert nichts
    public mutating func aufnehmen(_ a: StoryAuftrag) -> Bool {
        guard !auftraege.contains(where: { $0.id == a.id }) else { return false }
        auftraege.append(a)
        return true
    }

    public subscript(_ id: String) -> StoryAuftrag? { auftraege.first { $0.id == id } }

    public mutating func setzen(_ id: String, _ z: StoryAuftrag.Zustand) {
        guard let i = auftraege.firstIndex(where: { $0.id == id }) else { return }
        auftraege[i].zustand = z
    }

    @discardableResult
    public mutating func entfernen(_ id: String) -> StoryAuftrag? {
        guard let i = auftraege.firstIndex(where: { $0.id == id }) else { return nil }
        return auftraege.remove(at: i)
    }

    /// Versuch beginnen: nur, wenn nicht schon einer läuft. Die Laufzeit (24/48 h) zählt ab dem Versuch, der ankommt.
    public mutating func beginnen(_ id: String, jetzt: Double) -> StoryAuftrag? {
        guard let i = auftraege.firstIndex(where: { $0.id == id }), auftraege[i].zustand != .laeuft, auftraege[i].zustand != .fertig else { return nil }
        auftraege[i].zustand = .laeuft
        auftraege[i].um = jetzt
        return auftraege[i]
    }

    /// Was ohne Zutun weitergeht (Netz wieder da, App wieder vorn): nur eigenes Konto und nur bis 24 h nach dem letzten Versuch,
    /// damit nicht Tage später eine vergessene Story erscheint. Danach entscheidet die Person.
    public func vonSelbst(ich: String, jetzt: Double) -> [String] {
        auftraege.filter { $0.ich == ich && ($0.zustand == .wartet || $0.zustand == .fehler) && jetzt - $0.um < 24 * 3_600_000 }.map(\.id)
    }

    /// Was am eigenen Kreis steht: Fehler zuerst, dann laufendes Hochladen, Warten, zuletzt eben Fertiges
    public func anzeige(ich: String) -> StoryAuftrag? {
        let l = auftraege.filter { $0.ich == ich }
        for z in [StoryAuftrag.Zustand.abgelehnt, .unterbrochen, .fehler, .laeuft, .wartet, .fertig] {
            if let a = l.last(where: { $0.zustand == z }) { return a }
        }
        return nil
    }
}
