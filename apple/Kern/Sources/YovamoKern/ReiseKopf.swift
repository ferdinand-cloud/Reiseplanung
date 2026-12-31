import Foundation

/// Kopfdaten einer Reise für Listen: aus dem Dokument `trips/{id}` (Felder + JSON-Text `json`).
/// Vertrag: docs/DATENMODELL.md › Reisen. Nur lesen – Schreiben kommt erst, wenn der
/// Privatsphäre-Filter (`pubOf`) auf dem Server läuft (Backend-Plan Schritt 4, Phase 2).
public struct ReiseKopf: Identifiable, Hashable, Sendable {
    /// Gemeinsame Reise wie Web `isShared`: mehr als ein Mitglied oder offene Einladungen
    public var gemeinsam: Bool { mitglieder.count > 1 || !einladungen.isEmpty }

    public enum Status: String, Sendable {
        case jetzt      // läuft gerade („now“ in der Web-App)
        case geplant    // „plan“
        case option     // „opt“
        case vorbei     // „done“
    }

    public let id: String
    public let name: String
    /// Zeitraum als `JJJJ-MM-TT` (leer, wenn nicht gesetzt)
    public let start: String
    public let ende: String
    public let besitzer: String
    public let mitglieder: [String]
    public let beobachter: [String]
    /// Offene Einladungen (E-Mails, Feld `invites`) – Web `isShared`
    public let einladungen: [String]
    public let geloescht: Bool
    public let istZiel: Bool
    public let option: Bool
    public let abgeschlossen: Bool
    public let wiedergeoeffnet: Bool
    public let archiviert: Bool
    public let geaendert: Date?
    /// Namen der Ziele (`orte[].n`)
    public let ziele: [String]
    /// Lagen der Ziele (`orte[].la/lo`) – Planer-Thread: „Reise dorthin geplant“ auf der Zielseite (`zTripsIn`)
    public let zielLagen: [Lage]
    /// Orte mit Lage (ohne Teil-Orte `of`), für „In deiner Reise“ im Chat (chMatch) – Chat-Thread
    public let ortPunkte: [OrtPunkt]

    public struct OrtPunkt: Hashable, Sendable {
        public let id: String
        public let name: String
        public let breite: Double
        public let laenge: Double
    }
    /// Nachgetragene Reise: ungefähre Zeit für Listen („ca. Juli 2015“, sonst „Nachgetragen“), nil = keine
    public let ungefaehr: String?
    /// Nachgetragene Reise: Jahr zum Gruppieren (aus `pz`), leer wenn unbekannt
    public let ungefaehrJahr: String
    /// Foto-IDs der Reise (`tripPhotos`, aus `photos` je Ort, ohne Doppelte) – für den Fotostreifen im Profil
    public let fotos: [String]
    /// Titelbild wie `tripCover`: Motiv („mo:<id>“), Mediathek-Foto („st:trips/…/titel/…“), gewähltes Foto (`cover.ph`, wenn noch in der Reise),
    /// Textbild (`cover.txt`) = keins, sonst das neueste Foto,
    /// ohne Foto das passende Motiv
    public let titelbild: String?
    /// Eigene Farbe des Titelbilds (`cover.col`, „#RRGGBB“), sonst nil (dann Farbe aus der ID, `ReiseMenue.farbe`)
    public let titelFarbe: String?
    /// Tage im Zeitraum mit mindestens einem Ort außer Unterkunft (Web `tmPlanned`)
    public let geplanteTage: Int

    /// Liest ein Firestore-Dokument (`data()`), tolerant gegenüber fehlenden oder falsch getypten Feldern.
    public init(id: String, felder: [String: Any]) {
        self.id = id
        let inhalt = ReiseKopf.inhalt(aus: felder["json"])
        let feldName = felder["name"] as? String
        self.name = (feldName?.isEmpty == false ? feldName : nil) ?? (inhalt["name"] as? String) ?? ""
        self.start = inhalt["start"] as? String ?? ""
        self.ende = inhalt["end"] as? String ?? ""
        self.besitzer = felder["owner"] as? String ?? ""
        self.mitglieder = felder["members"] as? [String] ?? []
        self.beobachter = felder["viewers"] as? [String] ?? []
        self.einladungen = felder["invites"] as? [String] ?? []
        self.geloescht = (felder["deleted"] as? Bool) ?? false
        self.istZiel = ReiseKopf.wahr(inhalt["ziel"])
        self.option = ReiseKopf.wahr(inhalt["opt"])
        self.abgeschlossen = ReiseKopf.wahr(inhalt["fin"])
        self.wiedergeoeffnet = ReiseKopf.wahr(inhalt["reo"])
        self.archiviert = ReiseKopf.wahr(inhalt["arch"])
        if let ms = (felder["updatedAt"] as? NSNumber)?.doubleValue {
            self.geaendert = Date(timeIntervalSince1970: ms / 1000)
        } else {
            self.geaendert = nil
        }
        let orte = inhalt["orte"] as? [[String: Any]] ?? []
        self.ziele = orte.compactMap { ($0["n"] as? String).flatMap { $0.isEmpty ? nil : $0 } }
        self.zielLagen = orte.compactMap { Lage.aus(JSONWert(beliebig: $0)) }
        let roh = JSONWert(beliebig: inhalt)
        var punkte: [OrtPunkt] = []
        for (pid, w) in (roh["places"]?.objekt ?? [:]).sorted(by: { $0.key < $1.key }) {
            guard (w["of"]?.text ?? "").isEmpty, let la = w["la"]?.alsBreite, let lo = w["lo"]?.alsLaenge else { continue }
            punkte.append(OrtPunkt(id: pid, name: w["n"]?.text ?? "", breite: la, laenge: lo))
        }
        self.ortPunkte = punkte
        self.ungefaehr = Nachtragen.listenText(roh)
        let pz = Nachtragen.Zeit(roh["pz"])
        self.ungefaehrJahr = pz?.von.map { String($0.prefix(4)) } ?? pz?.jahr.map(String.init) ?? ""
        var fs: [String] = []
        for (_, l) in (roh["photos"]?.objekt ?? [:]).sorted(by: { $0.key < $1.key }) {
            for f in l.textListe where !fs.contains(f) { fs.append(f) }
        }
        self.fotos = fs
        let cover = roh["cover"]
        self.titelbild = Titelmotive.anzeige(cover: cover, fotos: fs, reise: id,
                                             motiv: istZiel ? nil : Titelmotive.automatisch(name: name, ziele: ziele))
        let col = cover?["col"]?.text ?? ""
        self.titelFarbe = col.isEmpty ? nil : col
        var geplant = 0
        let orteRoh = roh["places"]?.objekt ?? [:]
        let von = inhalt["start"] as? String ?? "", bis = inhalt["end"] as? String ?? ""
        for (k, l) in roh["order"]?.objekt ?? [:] where !von.isEmpty && k >= von && k <= bis {
            if l.textListe.contains(where: { x in orteRoh[x].map { ($0["k"]?.text ?? "") != "hotel" } ?? false }) { geplant += 1 }
        }
        self.geplanteTage = geplant
    }

    /// Wie `tripStatus` in src/teile/03-kategorien-zustand.js.
    /// `heute` als `JJJJ-MM-TT` in Ortszeit des Geräts.
    public func status(heute: String) -> Status {
        if abgeschlossen { return .vorbei }
        if option { return .option }
        guard ReiseKopf.istDatum(start), ReiseKopf.istDatum(ende) else { return .geplant }
        if ende < heute && !wiedergeoeffnet { return .vorbei }
        return start <= heute ? .jetzt : .geplant
    }

    public func istBeobachter(_ uid: String) -> Bool { beobachter.contains(uid) }

    // MARK: Hilfen

    static func inhalt(aus wert: Any?) -> [String: Any] {
        guard let text = wert as? String, !text.isEmpty,
              let daten = text.data(using: .utf8),
              let objekt = try? JSONSerialization.jsonObject(with: daten) as? [String: Any]
        else { return [:] }
        return objekt
    }

    /// JavaScript-Wahrheit für die üblichen Fälle (true, 1, nicht-leerer Text)
    static func wahr(_ wert: Any?) -> Bool {
        switch wert {
        case let b as Bool: return b
        case let n as NSNumber: return n.doubleValue != 0
        case let s as String: return !s.isEmpty
        case .none: return false
        default: return true
        }
    }

    static func istDatum(_ s: String) -> Bool {
        s.count == 10 && s.wholeMatch(of: /\d{4}-\d{2}-\d{2}/) != nil
    }
}

public extension ReiseKopf {
    /// Wie `tripCmp`: laufende Reise zuerst, Optionen ans Ende, sonst nach Beginn.
    static func sortiert(_ reisen: [ReiseKopf], heute: String) -> [ReiseKopf] {
        reisen.sorted { a, b in
            let aj = a.status(heute: heute) == .jetzt, bj = b.status(heute: heute) == .jetzt
            if aj != bj { return aj }
            if a.option != b.option { return !a.option }
            return a.start < b.start
        }
    }

    /// Was die Reisen-Liste zeigt: keine gelöschten, keine Ziel-Einträge, keine archivierten.
    static func sichtbar(_ reisen: [ReiseKopf]) -> [ReiseKopf] {
        reisen.filter { !$0.geloescht && !$0.istZiel && !$0.archiviert }
    }
}

/// Heutiges Datum als `JJJJ-MM-TT` in Ortszeit (wie `todayKey()` der Web-App).
public func heuteSchluessel(_ datum: Date = Date(), kalender: Calendar = .current) -> String {
    let t = kalender.dateComponents([.year, .month, .day], from: datum)
    return String(format: "%04d-%02d-%02d", t.year ?? 0, t.month ?? 0, t.day ?? 0)
}
