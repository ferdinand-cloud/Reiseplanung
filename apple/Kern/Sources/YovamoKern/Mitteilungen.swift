import Foundation

/// Mitteilungen wie die Web-App (06-kommentare-entdecken.js `NT`, `ntAdd`, `ntSyncTrips`, `ntMembers`; 04 `frNotify`, `vlWatch`;
/// 05 `invWatch`; 09k `tgWatch`; 09e `anWatch`). Sie entstehen auf dem Gerät aus Beobachtern (kein Server-Eingang) und
/// werden je Konto gespeichert (höchstens 100, neueste zuerst). Der Text beginnt immer mit dem Namen der Person (`von`);
/// den Namen setzt die Anzeige ein, so passt er auch nach einer Namensänderung.
public struct Mitteilung: Codable, Sendable, Equatable, Identifiable {
    public enum Art: String, Codable, Sendable {
        case comment, reply, mention, like, friend, invite, join, vreq, tag, plan, tip
    }

    public let id: String
    public let art: Art
    /// Person, mit deren Namen der Text beginnt (leer = „Jemand“ bzw. `ersatz`)
    public let von: String
    /// Name, falls das Profil fehlt (z. B. E-Mail oder gespeicherter Name)
    public let ersatz: String
    /// Text nach dem Namen, z. B. „ hat ein Foto kommentiert“
    public let rest: String
    public let sub: String
    public let at: Double
    public var reise: String?
    public var ort: String?
    public var foto: String?
    /// Schlüssel der Markierung/Ankündigung
    public var schluessel: String?
    public var gelesen: Bool

    public init(id: String, art: Art, von: String, ersatz: String = "", rest: String, sub: String = "", at: Double,
                reise: String? = nil, ort: String? = nil, foto: String? = nil, schluessel: String? = nil, gelesen: Bool = false) {
        self.id = id; self.art = art; self.von = von; self.ersatz = ersatz; self.rest = rest; self.sub = sub; self.at = at
        self.reise = reise; self.ort = ort; self.foto = foto; self.schluessel = schluessel; self.gelesen = gelesen
    }

    /// ganzer Text mit Namen (Web: `atn(name)` = @name)
    public func text(name: String?) -> String {
        let n = (name?.isEmpty == false ? name! : ersatz.isEmpty ? "Jemand" : ersatz)
        return (n.contains("@") || n == "Jemand" || n == "Gelöschter Nutzer" ? n : "@" + n) + rest
    }

    /// Gruppe für Einstellungen/Symbol (`ntGrp`)
    public var gruppe: String {
        switch art {
        case .comment, .reply, .mention: "cmt"
        case .like: "like"
        case .friend: "friend"
        case .invite, .join, .vreq: "trip"
        case .plan, .tip: "plan"
        case .tag: "tag"
        }
    }

    /// SF Symbol je Art (Web: NTIC)
    public var symbol: String {
        switch art {
        case .mention: "at"
        case .reply: "arrowshape.turn.up.left"
        case .comment: "bubble.left"
        case .friend: "person.badge.plus"
        case .invite: "envelope"
        case .like: "heart"
        case .join: "person.2"
        case .vreq: "eye"
        case .tag: "person.crop.square"
        case .plan: "airplane"
        case .tip: "lightbulb"
        }
    }
}

public struct MitteilungenListe: Codable, Sendable, Equatable {
    public private(set) var items: [Mitteilung] = []
    /// Kennungen gelöschter Mitteilungen (Web `NT.del`, höchstens 300): Die Beobachter liefern beim nächsten Start dieselben
    /// Ereignisse noch einmal, ohne diesen Merker kämen gelöschte als ungelesen zurück. Optional, weil ältere Stände ihn nicht haben.
    private var geloescht: [String]?
    public init(items: [Mitteilung] = []) { self.items = items }

    public var ungelesen: Int { items.filter { !$0.gelesen }.count }

    /// neu hinzufügen (`ntAdd`): jede Kennung nur einmal, neueste zuerst, höchstens 100
    @discardableResult
    public mutating func hinzu(_ m: Mitteilung) -> Bool {
        guard !items.contains(where: { $0.id == m.id }), geloescht?.contains(m.id) != true else { return false }
        // älter als die 100 behaltenen: nicht wieder aufnehmen
        if items.count >= 100, let letzte = items.last, m.at < letzte.at { return false }
        items.append(m)
        items.sort { $0.at > $1.at }
        if items.count > 100 { items.removeLast(items.count - 100) }
        return true
    }

    public mutating func gelesen(_ id: String, _ an: Bool) {
        if let i = items.firstIndex(where: { $0.id == id }) { items[i].gelesen = an }
    }

    public mutating func alleGelesen() { for i in items.indices { items[i].gelesen = true } }
    public mutating func entfernen(_ id: String) { merken([id]); items.removeAll { $0.id == id } }
    public mutating func alleEntfernen() { merken(items.map(\.id)); items = [] }
    /// „Rückgängig“ nach dem Löschen
    public mutating func zurueckholen(_ m: Mitteilung) { geloescht?.removeAll { $0 == m.id }; hinzu(m) }
    private mutating func merken(_ ids: [String]) { geloescht = Array(((geloescht ?? []) + ids).suffix(300)) }
}

/// Texte der Mitteilungen (gleiche Wortwahl wie die Web-App)
public enum MitteilungText {
    static func kurz(_ t: String) -> String {
        let x = t.split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return x.count > 90 ? String(x.prefix(88)) + " …" : x
    }

    /// Kommentar/Gefällt mir in einer gemeinsamen Reise aus einem Dokument von comments/pcomments.
    /// `ich` = eigene uid; nil, wenn es keine Mitteilung gibt (eigener Eintrag, Herz an fremdem Kommentar).
    /// `fotoOrt` findet den Ort zu einem Foto, `ortName` den Namen eines Orts.
    public static func kommentar(docId: String, felder v: [String: JSONWert], ich: String, reise: String, reiseName: String,
                                 fotoOrt: (String) -> String, ortName: (String) -> String?) -> Mitteilung? {
        let by = v["by"]?.text ?? "", pid = v["pid"]?.text ?? "", at = v["at"]?.zahl ?? 0
        guard by != ich, !pid.isEmpty else { return nil }
        let mail = v["email"]?.text ?? ""
        if pid.hasPrefix("lc:") {
            guard v["cby"]?.text == ich else { return nil }
            let on = v["on"]?.text ?? ""
            let ph = on.hasPrefix("ph:") ? String(on.dropFirst(3)) : ""
            return Mitteilung(id: "lc:\(docId):\(Int64(at))", art: .like, von: by, ersatz: mail,
                              rest: " gefällt dein Kommentar in „\(reiseName)“", at: at, reise: reise,
                              ort: ph.isEmpty ? on : fotoOrt(ph), foto: ph.isEmpty ? nil : ph)
        }
        let men = (v["mentions"]?.textListe ?? []).contains(ich)
        let rpl = v["replyToUid"]?.text == ich
        let txt = kurz(v["text"]?.text ?? "")
        if pid.hasPrefix("ph:") || pid.hasPrefix("lk:") {
            let like = pid.hasPrefix("lk:"), ph = String(pid.dropFirst(3)), o = fotoOrt(ph)
            let von = ortName(o).map { " von „\($0)“" } ?? ""
            let was = like ? " gefällt ein Foto" : men ? " hat dich in einem Kommentar zu einem Foto erwähnt"
                : rpl ? " hat auf deinen Kommentar zu einem Foto geantwortet" : " hat ein Foto kommentiert"
            return Mitteilung(id: like ? "lk:\(docId):\(Int64(at))" : "cm:\(docId)", art: like ? .like : men ? .mention : rpl ? .reply : .comment,
                              von: by, ersatz: mail, rest: was + von + " in „\(reiseName)“", sub: like ? "" : txt, at: at,
                              reise: reise, ort: o.isEmpty ? nil : o, foto: ph)
        }
        let p = ortName(pid)
        let ortT = p.map { "„\($0)“" }
        let rest = men ? " hat dich bei \(ortT ?? "„einem Punkt“") in „\(reiseName)“ erwähnt"
            : rpl ? " hat auf deinen Kommentar zu \(ortT ?? "„einem Punkt“") geantwortet"
            : " hat \(ortT ?? "einen Punkt") in „\(reiseName)“ kommentiert"
        return Mitteilung(id: "cm:\(docId)", art: men ? .mention : rpl ? .reply : .comment, von: by, ersatz: mail,
                          rest: rest, sub: txt, at: at, reise: reise, ort: pid)
    }

    /// Freundschaft: neue Anfragen an mich, angenommene eigene Anfragen (`frNotify`).
    /// `gesehen` merkt sich je Konto, was schon gemeldet ist („r:{von}:{at}“, „p:{an}“ = offene eigene Anfrage).
    public static func freunde(rein: [Folgen], raus: [Folgen], gesehen: inout Set<String>, erstesMal: Bool, jetzt: Double) -> [Mitteilung] {
        var r: [Mitteilung] = []
        for f in rein where f.stand == "req" {
            let k = "r:\(f.von):\(Int64(sicher: f.um))"
            if gesehen.insert(k).inserted {
                r.append(Mitteilung(id: "fol:\(f.von):\(Int64(sicher: f.um)):29", art: .friend, von: f.von, rest: " möchte mit dir befreundet sein", at: f.um))
            }
        }
        for f in raus {
            let k = "p:\(f.an)"
            if f.stand == "req" { gesehen.insert(k); continue }
            if gesehen.remove(k) != nil && !erstesMal {
                r.append(Mitteilung(id: "fol:\(f.an):\(Int64(jetzt)):72", art: .friend, von: f.an,
                                    rest: " hat deine Freundschaftsanfrage angenommen – ihr seid jetzt Freunde", at: jetzt))
            }
        }
        let offen = Set(raus.map { "p:\($0.an)" })
        gesehen = gesehen.filter { !$0.hasPrefix("p:") || offen.contains($0) }
        return r
    }

    /// Einladung zu einer Reise (`invWatch`)
    public static func einladung(reise: String, name: String, von: String, ersatz: String, ziel: Bool, nachtraeglich: Bool, beobachter: Bool, at: Double) -> Mitteilung {
        let rest = ziel ? " teilt das Ziel „\(name)“ mit dir"
            : nachtraeglich && !beobachter ? " fragt: Warst du bei „\(name)“ dabei?" : " lädt dich zur Reise „\(name)“ ein"
        return Mitteilung(id: "inv:\(reise)", art: .invite, von: von, ersatz: ersatz, rest: rest + (beobachter ? " (als Beobachter)" : ""), at: at, reise: reise)
    }

    /// neue Mitreisende in meiner Reise (`ntMembers`)
    public static func beigetreten(reise: String, reiseName: String, von: String, ersatz: String, beobachter: Bool, at: Double) -> Mitteilung {
        Mitteilung(id: "mem:\(reise):\(von)", art: .join, von: von, ersatz: ersatz,
                   rest: " ist „\(reiseName)“ beigetreten" + (beobachter ? " (als Beobachter)" : ""), at: at, reise: reise)
    }

    /// Anfrage, eine Reise mitzuverfolgen (`vlWatch`)
    public static func mitverfolgen(id: String, reise: String, reiseName: String, von: String, name: String, at: Double) -> Mitteilung {
        Mitteilung(id: "vreq:\(id)", art: .vreq, von: von, ersatz: name, rest: " möchte „\(reiseName)“ mitverfolgen", at: at, reise: reise)
    }

    /// Markierung auf Foto oder Story (`tgWatch`, tagIn/{ich}/items)
    public static func markierung(id: String, felder v: [String: JSONWert]) -> Mitteilung {
        let at = v["at"]?.zahl ?? 0
        return Mitteilung(id: "tg:\(id):\(Int64(at))", art: .tag, von: v["by"]?.text ?? "", ersatz: v["byn"]?.text ?? "",
                          rest: " hat dich " + (v["k"]?.text == "s" ? "in einer Story" : "auf einem Foto") + " markiert",
                          sub: v["pl"]?.text ?? "", at: at, schluessel: id)
    }

    /// Herz an meiner Story (`stories/{ich}/items/{sid}/v/{von}.lk`), wie Web `stLkWatch`: eine Mitteilung je Person und Story
    public static func storyHerz(sid: String, von: String, felder v: [String: JSONWert]) -> Mitteilung {
        Mitteilung(id: "stlk:\(sid):\(von)", art: .like, von: von, ersatz: v["name"]?.text ?? "",
                   rest: " gefällt deine Story", at: v["at"]?.zahl ?? 0, schluessel: sid)
    }

    /// Ankündigung einer Reise im Eingang (planIn) bzw. Tipp an mich (planTips)
    public static func ankuendigung(id: String, felder v: [String: JSONWert], wann: String) -> Mitteilung {
        let at = v["at"]?.zahl ?? 0
        return Mitteilung(id: "an:\(id):\(Int64(at))", art: .plan, von: v["by"]?.text ?? "", ersatz: v["byn"]?.text ?? "",
                          rest: " fährt nach \(v["z"]?.text ?? "…")", sub: wann + " · Hast du Tipps?", at: at, schluessel: id)
    }

    public static func tipp(id: String, felder v: [String: JSONWert], ziel: String?) -> Mitteilung {
        let sub = v["kind"]?.text == "t" ? String((v["note"]?.text ?? "").prefix(90)) : (v["n"]?.text ?? "")
        return Mitteilung(id: "tip:\(id)", art: .tip, von: v["from"]?.text ?? "", ersatz: v["fromN"]?.text ?? "",
                          rest: " hat dir einen Tipp" + (ziel.map { " für \($0)" } ?? "") + " geschickt", sub: sub,
                          at: v["at"]?.zahl ?? 0, schluessel: v["pid"]?.text)
    }

    /// Zeit wie `ntAgo`
    public static func vor(_ at: Double, jetzt: Double) -> String {
        let d = Int(sicher: ((jetzt - at) / 60000).rounded())
        if d < 1 { return "gerade eben" }
        if d < 60 { return "vor \(d) Min." }
        if d < 1440 { return "vor \(Int((Double(d) / 60).rounded())) Std." }
        let f = DateFormatter()
        f.locale = Locale(identifier: "de_DE"); f.dateFormat = "dd.MM. HH:mm"
        return f.string(from: Date(timeIntervalSince1970: at / 1000))
    }
}

/// Reiter nach Art wie die Web-App (`NTKINDS`/`renderNt`): „Alle“ plus jede vorhandene Art, erst ab zwei Arten;
/// Zahl = ungelesene dieser Art. Arten ohne eigenen Reiter (Mitverfolgen, Markiert, Ankündigung, Tipp) stehen nur unter „Alle“.
public enum MitteilungReiter {
    public static let arten: [(Mitteilung.Art, String)] = [
        (.mention, "Erwähnungen"), (.reply, "Antworten"), (.comment, "Kommentare"), (.like, "Gefällt mir"),
        (.friend, "Freunde"), (.invite, "Einladungen"), (.join, "Mitreisende"),
    ]

    public struct Eintrag: Equatable, Sendable {
        public let art: Mitteilung.Art?   // nil = Alle
        public let titel: String
        public let ungelesen: Int
    }

    /// Reiter für die Liste; leer, wenn es weniger als zwei Arten gibt
    public static func reiter(_ items: [Mitteilung]) -> [Eintrag] {
        let da = Set(items.map(\.art))
        let vorhanden = arten.filter { da.contains($0.0) }
        guard vorhanden.count >= 2 else { return [] }
        let neu = items.filter { !$0.gelesen }
        return [Eintrag(art: nil, titel: "Alle", ungelesen: neu.count)]
            + vorhanden.map { a in Eintrag(art: a.0, titel: a.1, ungelesen: neu.filter { $0.art == a.0 }.count) }
    }

    /// gefilterte Liste; eine Art ohne Reiter fällt auf „Alle“ zurück
    public static func filtern(_ items: [Mitteilung], art: Mitteilung.Art?) -> [Mitteilung] {
        guard let art, reiter(items).contains(where: { $0.art == art }) else { return items }
        return items.filter { $0.art == art }
    }
}

/// Abschnitte nach Zeit wie `renderNt` (.nt-sec): Heute · Gestern · Diese Woche · Früher, Reihenfolge der Liste bleibt
public enum MitteilungAbschnitte {
    public struct Abschnitt: Equatable, Sendable {
        public let titel: String
        public let items: [Mitteilung]
    }

    /// `jetzt` in ms; Grenzen nach Mitternacht des Kalenders (Web: today.setHours(0,0,0,0), t1 = −1 Tag, t7 = −6 Tage)
    public static func teilen(_ items: [Mitteilung], jetzt: Double, kalender: Calendar = .current) -> [Abschnitt] {
        let heute = kalender.startOfDay(for: Date(timeIntervalSince1970: jetzt / 1000)).timeIntervalSince1970 * 1000
        let t1 = heute - 86_400_000, t7 = heute - 6 * 86_400_000
        var r: [Abschnitt] = []
        for m in items {
            let g = m.at >= heute ? "Heute" : m.at >= t1 ? "Gestern" : m.at >= t7 ? "Diese Woche" : "Früher"
            if let l = r.last, l.titel == g {
                r[r.count - 1] = Abschnitt(titel: g, items: l.items + [m])
            } else {
                r.append(Abschnitt(titel: g, items: [m]))
            }
        }
        return r
    }
}
