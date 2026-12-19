import Foundation

/// „Neue Story“ › Fotoauswahl (Ferdinand 19.12.2026, Entwurf story-neu/runde3, Memory story-neu-fotoauswahl):
/// Reiter „Kamera · Mediathek“ zeigt die Mediathek als Raster mit Kamera-Kachel oben links; Sortierung über die Kapsel
/// „Zuletzt ⌄“: **Zuletzt** (wie die Fotos-App, Neueste zuerst, keine Abschnitte, keine Ortsnamen),
/// **Nach Tagen** (Abschnitte je Reisetag, Fotos außerhalb der Reise unter „Ältere Fotos“ bzw. „Neuere Fotos“),
/// **Nach Tagen und Orten** (zusätzlich Ortsname im Foto, nur wenn das Foto Ortsdaten hat und ein Ort der Reise nah ist).
/// Reiter „Aus meinen Reisen“: Fotos der Reise je Tag, Tageskapseln filtern auf einen Tag.
/// Zuordnung: Tag = Aufnahmedatum (Kalendertag des Geräts) im Reisezeitraum, Ort = GPS des Fotos ≤ `ortRadius` m
/// vom nächsten Ort der Reise. Bildschirmfotos und Fotos ohne Ortsdaten bekommen keinen Ortsnamen.
public enum StorySortierung: String, CaseIterable, Sendable, Identifiable {
    case zuletzt, tage, tageOrte
    public var id: String { rawValue }

    /// Eintrag im Menü
    public var titel: String {
        switch self {
        case .zuletzt: "Zuletzt"
        case .tage: "Nach Tagen"
        case .tageOrte: "Nach Tagen und Orten"
        }
    }

    /// Text der Kapsel über dem Raster
    public var kurz: String {
        switch self {
        case .zuletzt: "Zuletzt"
        case .tage: "Tage"
        case .tageOrte: "Tage und Orte"
        }
    }

    /// Erklärung unter dem Eintrag im Menü
    public var erklaerung: String {
        switch self {
        case .zuletzt: "wie in der Fotos-App, Neueste zuerst"
        case .tage: "Reisetage, danach ältere Fotos"
        case .tageOrte: "zusätzlich Ortsname im Foto"
        }
    }
}

/// Ein Foto der Mediathek (Kennung von PhotoKit, Aufnahmezeit, Aufnahmeort)
public struct StoryMediathekFoto: Sendable, Hashable, Identifiable {
    public let kennung: String
    public let datum: Date?
    public let breite: Double?
    public let laenge: Double?
    public var id: String { kennung }
    public init(kennung: String, datum: Date?, breite: Double? = nil, laenge: Double? = nil) {
        self.kennung = kennung; self.datum = datum; self.breite = breite; self.laenge = laenge
    }
}

/// Foto im Raster mit optionalem Ortsnamen (nur bei „Nach Tagen und Orten“)
public struct StoryRasterFoto: Sendable, Hashable, Identifiable {
    public let foto: StoryMediathekFoto
    public let ortName: String?
    public var id: String { foto.kennung }
}

/// Abschnitt im Raster: „Heute · Tag 3 · Lissabon“, „Ältere Fotos · nicht von dieser Reise“ …
public struct StoryFotoAbschnitt: Sendable, Hashable, Identifiable {
    public let id: String
    /// Nummer des Reisetags (Tageskreis), nil = außerhalb der Reise oder ohne Reise
    public let tagNummer: Int?
    /// leer = ohne Überschrift (Sortierung „Zuletzt“)
    public let titel: String
    public let unter: String
    public var fotos: [StoryRasterFoto]
}

/// Reise, nach der gruppiert wird (laufende oder zuletzt beendete eigene Reise)
public struct StoryReiseRahmen: Sendable, Equatable {
    public struct OrtLage: Sendable, Equatable {
        public let name: String, breite: Double, laenge: Double
        public init(name: String, breite: Double, laenge: Double) { self.name = name; self.breite = breite; self.laenge = laenge }
    }
    public let name: String
    public let tage: [Tag]
    /// Ziele mit Zeitraum (`orte[].from/to`) für die Unterzeile „Tag 2 · Sintra“
    public let ziele: [(name: String, von: String, bis: String)]
    public let orte: [OrtLage]

    public init(name: String, tage: [Tag], ziele: [(name: String, von: String, bis: String)], orte: [OrtLage]) {
        self.name = name; self.tage = tage; self.ziele = ziele; self.orte = orte
    }

    public init(_ r: Reise) {
        var o: [OrtLage] = []
        for (_, p) in r.orte.sorted(by: { $0.key < $1.key }) {
            guard !p.istPlatzhalter, !p.name.isEmpty, let la = p.breite, let lo = p.laenge else { continue }
            o.append(OrtLage(name: p.name, breite: la, laenge: lo))
        }
        self.init(name: r.name, tage: r.tage, ziele: r.ziele.map { ($0.name, $0.von, $0.bis) }, orte: o)
    }

    public static func == (a: StoryReiseRahmen, b: StoryReiseRahmen) -> Bool {
        a.name == b.name && a.tage == b.tage && a.orte == b.orte && a.ziele.map(\.name) == b.ziele.map(\.name)
    }

    /// Ziel an einem Tag (`from` ≤ Tag ≤ `to`), sonst bei nur einem Ziel dieses, sonst der Reisename
    public func ort(am schluessel: String) -> String {
        if let z = ziele.first(where: { !$0.name.isEmpty && ReiseKopf.istDatum($0.von) && $0.von <= schluessel && schluessel <= ($0.bis.isEmpty ? $0.von : $0.bis) }) {
            return z.name
        }
        let mitName = ziele.filter { !$0.name.isEmpty }
        if mitName.count == 1 { return mitName[0].name }
        return name
    }
}

public enum StoryFotoAuswahl {
    /// Höchstabstand Foto ↔ Ort der Reise für den Ortsnamen im Foto
    public static let ortRadius = 300.0

    public static var geraeteKalender: Calendar {
        var k = Calendar(identifier: .gregorian)
        k.locale = Locale(identifier: "de_DE")
        k.timeZone = .current
        return k
    }

    /// Kalendertag `JJJJ-MM-TT` eines Zeitpunkts im Kalender des Geräts (Aufnahme in Lissabon = Tag in Lissabon)
    public static func tagSchluessel(_ d: Date, kalender: Calendar = geraeteKalender) -> String {
        let t = kalender.dateComponents([.year, .month, .day], from: d)
        return String(format: "%04d-%02d-%02d", t.year ?? 0, t.month ?? 0, t.day ?? 0)
    }

    /// „Sa 19. Dez“ (Kapseln und Überschriften)
    public static func kurzDatum(_ schluessel: String) -> String {
        guard let d = Tag.datum(schluessel) else { return schluessel }
        let w = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
        let m = ["Jan", "Feb", "März", "Apr", "Mai", "Juni", "Juli", "Aug", "Sep", "Okt", "Nov", "Dez"]
        let t = Tag.utc.dateComponents([.weekday, .day, .month], from: d)
        return "\(w[((t.weekday ?? 1) - 1) % 7]) \(t.day ?? 1). \(m[((t.month ?? 1) - 1) % 12])"
    }

    /// Kapsel-Text eines Tages: „Sa 19.“
    public static func kapselDatum(_ schluessel: String) -> String {
        let k = kurzDatum(schluessel)
        guard let p = k.lastIndex(of: " ") else { return k }
        return String(k[..<p])
    }

    /// „Heute“, „Gestern“, sonst „Sa 19. Dez“
    public static func relativ(_ schluessel: String, jetzt: Date, kalender: Calendar = geraeteKalender) -> String {
        if schluessel == tagSchluessel(jetzt, kalender: kalender) { return "Heute" }
        if let g = kalender.date(byAdding: .day, value: -1, to: jetzt), schluessel == tagSchluessel(g, kalender: kalender) { return "Gestern" }
        return kurzDatum(schluessel)
    }

    /// Nächster Ort der Reise im Umkreis (`ortRadius`), sonst nil
    public static func naechsterOrt(breite: Double?, laenge: Double?, orte: [StoryReiseRahmen.OrtLage], radius: Double = ortRadius) -> String? {
        guard let breite, let laenge, !(breite == 0 && laenge == 0) else { return nil }
        var best: (String, Double)?
        for o in orte {
            let m = Geo.entfernung((breite, laenge), (o.breite, o.laenge))
            if m <= radius, m < (best?.1 ?? .infinity) { best = (o.name, m) }
        }
        return best?.0
    }

    /// Abschnitte des Mediathek-Rasters. `fotos` kommen schon in Mediathek-Reihenfolge (Neueste zuerst).
    public static func abschnitte(_ fotos: [StoryMediathekFoto], sortierung: StorySortierung, reise: StoryReiseRahmen?,
                                  jetzt: Date = Date(), kalender: Calendar = geraeteKalender) -> [StoryFotoAbschnitt] {
        if sortierung == .zuletzt {
            return fotos.isEmpty ? [] : [StoryFotoAbschnitt(id: "alle", tagNummer: nil, titel: "", unter: "",
                                                             fotos: fotos.map { StoryRasterFoto(foto: $0, ortName: nil) })]
        }
        let mitOrt = sortierung == .tageOrte
        let reiseTage = Dictionary((reise?.tage ?? []).map { ($0.schluessel, $0.nummer) }, uniquingKeysWith: { a, _ in a })
        let erster = reise?.tage.first?.schluessel ?? "", letzter = reise?.tage.last?.schluessel ?? ""
        var aus: [StoryFotoAbschnitt] = []
        var stelle: [String: Int] = [:]

        func hinzu(_ id: String, _ nr: Int?, _ titel: String, _ unter: String, _ f: StoryRasterFoto) {
            if let i = stelle[id] { aus[i].fotos.append(f); return }
            stelle[id] = aus.count
            aus.append(StoryFotoAbschnitt(id: id, tagNummer: nr, titel: titel, unter: unter, fotos: [f]))
        }

        // Fotos ohne Datum ans Ende (Reihenfolge der Mediathek bleibt innerhalb jedes Abschnitts)
        let sortiert = fotos.enumerated().sorted { a, b in
            switch (a.element.datum, b.element.datum) {
            case let (x?, y?): return x != y ? x > y : a.offset < b.offset
            case (nil, nil): return a.offset < b.offset
            case (_?, nil): return true
            case (nil, _?): return false
            }
        }.map(\.element)

        for f in sortiert {
            guard let d = f.datum else {
                hinzu("ohne", nil, "Ohne Datum", "", StoryRasterFoto(foto: f, ortName: nil))
                continue
            }
            let k = tagSchluessel(d, kalender: kalender)
            if let reise, let nr = reiseTage[k] {
                let name = mitOrt ? naechsterOrt(breite: f.breite, laenge: f.laenge, orte: reise.orte) : nil
                hinzu(k, nr, relativ(k, jetzt: jetzt, kalender: kalender), "Tag \(nr) · \(reise.ort(am: k))", StoryRasterFoto(foto: f, ortName: name))
            } else if reise != nil {
                let neuer = k > letzter
                hinzu(neuer ? "neuer" : "aelter", nil, neuer ? "Neuere Fotos" : (k < erster ? "Ältere Fotos" : "Weitere Fotos"),
                      "nicht von dieser Reise", StoryRasterFoto(foto: f, ortName: nil))
            } else {
                hinzu(k, nil, relativ(k, jetzt: jetzt, kalender: kalender), "", StoryRasterFoto(foto: f, ortName: nil))
            }
        }
        return aus
    }

    // MARK: Aus meinen Reisen

    /// Fotos einer Reise an einem Tag (Abschnitt im Reiter „Aus meinen Reisen“)
    public struct ReiseTag: Sendable, Hashable, Identifiable {
        /// Tag der Reise, nil = Fotos an Orten, die keinem Tag zugeordnet sind
        public let tag: Tag?
        /// „Sintra“ (Ziel des Tages) bzw. „Ohne Tag“
        public let titel: String
        /// „Fr 18. Dez“
        public let datum: String
        public let fotos: [Sichtbarkeit.ReiseFoto]
        public var id: String { tag?.schluessel ?? "ohne" }
    }

    /// Fotos der Reise je Tag, neuester Tag zuerst (wie Kapseln „3 Sa 19.“ · „2 Fr 18.“); ein Foto zählt zum ersten Tag,
    /// an dem sein Ort (oder dessen Oberort) im Tagesplan steht. Nur Tage mit Fotos.
    public static func reiseTage(_ r: Reise, fotos: [Sichtbarkeit.ReiseFoto]) -> [ReiseTag] {
        var tagVon: [String: Tag] = [:]
        for t in r.tage {
            for o in r.roh["order"]?[t.schluessel]?.textListe ?? [] where tagVon[o] == nil { tagVon[o] = t }
        }
        let rahmen = StoryReiseRahmen(r)
        var je: [String: [Sichtbarkeit.ReiseFoto]] = [:]
        var ohne: [Sichtbarkeit.ReiseFoto] = []
        for f in fotos {
            if let t = tagVon[f.ort] ?? tagVon[Sichtbarkeit.wurzel(r.roh, f.ort)] { je[t.schluessel, default: []].append(f) } else { ohne.append(f) }
        }
        var aus: [ReiseTag] = r.tage.reversed().compactMap { t in
            guard let l = je[t.schluessel], !l.isEmpty else { return nil }
            return ReiseTag(tag: t, titel: rahmen.ort(am: t.schluessel), datum: kurzDatum(t.schluessel), fotos: l)
        }
        if !ohne.isEmpty { aus.append(ReiseTag(tag: nil, titel: "Ohne Tag", datum: "", fotos: ohne)) }
        return aus
    }

    /// Reise läuft am Tag `heute` (JJJJ-MM-TT)
    public static func laeuft(_ r: ReiseKopf, heute: String) -> Bool {
        ReiseKopf.istDatum(r.start) && r.start <= heute && heute <= (r.ende.isEmpty ? r.start : r.ende)
    }

    /// Laufende Reise zuerst, sonst die zuletzt begonnene (Vorauswahl im Reiter „Aus meinen Reisen“ und Rahmen fürs Raster)
    public static func vorauswahl(_ reisen: [ReiseKopf], heute: String) -> ReiseKopf? {
        let mitDatum = reisen.filter { ReiseKopf.istDatum($0.start) }
        if let l = mitDatum.filter({ laeuft($0, heute: heute) }).max(by: { $0.start < $1.start }) { return l }
        if let v = mitDatum.filter({ $0.start <= heute }).max(by: { $0.start < $1.start }) { return v }
        return reisen.first
    }
}
