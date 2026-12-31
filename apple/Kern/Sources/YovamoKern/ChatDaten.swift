import Foundation

// Chat-Daten nach docs/DATENMODELL.md › Chat. Zuständig: Thread „Chat in der iPhone-App bauen“.
// Alles wird aus Firestore-`data()` gelesen ([String: Any]) und tolerant in feste, Sendable-Typen übersetzt.
// Zeitpunkte sind Millisekunden seit 1970 (Int64), wie in der Web-App (`Date.now()`).

/// Hilfen zum Lesen loser Firestore-Werte (NSNumber, Int, Double, String)
enum ChatFeld {
    static func zahl(_ v: Any?) -> Double? {
        if let i = v as? Int { return Double(i) }
        if let i = v as? Int64 { return Double(i) }
        if let d = v as? Double { return d }
        if let n = v as? NSNumber { return n.doubleValue }
        if let s = v as? String, let d = Double(s) { return d }
        return nil
    }
    static func ms(_ v: Any?) -> Int64 { zahl(v).map { Int64(sicher: $0) } ?? 0 }
    static func text(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let d = zahl(v) { return d == d.rounded() ? String(Int64(sicher: d)) : String(d) }
        return ""
    }
    static func wahr(_ v: Any?) -> Bool {
        if let b = v as? Bool { return b }
        if let d = zahl(v) { return d != 0 }
        return false
    }
    static func karte(_ v: Any?) -> [String: Any] { v as? [String: Any] ?? [:] }
    static func liste(_ v: Any?) -> [Any] { v as? [Any] ?? [] }
    static func texte(_ v: Any?) -> [String] { liste(v).compactMap { $0 as? String } }
    /// Map uid → Zeitpunkt (z. B. `dl`, `read`, `typ`)
    static func zeiten(_ v: Any?) -> [String: Int64] {
        var o: [String: Int64] = [:]
        for (k, w) in karte(v) { o[k] = ms(w) }
        return o
    }
}

/// Vorschau der letzten Nachricht im Chat-Dokument (`last`)
public struct ChatLetzte: Sendable, Hashable {
    public let text: String
    public let von: String
    public let at: Int64
    /// Ortsname bzw. Beschriftung eines Anhangs (`place`)
    public let ort: String
    /// Anhang mit Bild (`ph`)
    public let foto: Bool

    init?(_ v: Any?) {
        guard let d = v as? [String: Any] else { return nil }
        text = ChatFeld.text(d["t"])
        von = ChatFeld.text(d["from"])
        at = ChatFeld.ms(d["at"])
        ort = ChatFeld.text(d["place"])
        foto = ChatFeld.wahr(d["ph"])
    }

    public init(text: String, von: String, at: Int64, ort: String = "", foto: Bool = false) {
        self.text = text; self.von = von; self.at = at; self.ort = ort; self.foto = foto
    }
}

/// Fixierte Nachricht im Chat (`pin` im Chat-Dokument)
public struct FixierteNachricht: Sendable, Hashable {
    public let id: String
    public let text: String
    public let von: String
    /// Zeit der Fixierung (0 = alte Fixierung ohne Zeit); vor „Chat leeren“ fixiert = bei mir ausgeblendet (wie Web)
    public var at: Int64 = 0
}

/// `chats/{chatId}` – ein Chat (Zweier-Chat, Gruppe oder Reisechat)
public struct Chat: Identifiable, Sendable, Hashable {
    public let id: String
    public let mitglieder: [String]
    /// uid → Name zum Zeitpunkt des Anlegens (Rückfall, wenn das Profil fehlt)
    public let namen: [String: String]
    public let at: Int64
    public private(set) var letzte: ChatLetzte?
    public let gruppe: Bool
    public let name: String
    public let admin: String
    /// Reisechat: geteilte Reise-ID (gid)
    public let reise: String
    /// zugestellt bis (`dl.{uid}`)
    public let zugestellt: [String: Int64]
    /// Zeitpunkte der letzten Zustellungen je Person (`dlh.{uid}`, aufsteigend, seit 19.12.2026): Zustellzeit einer Nachricht
    public let zustellzeiten: [String: [Int64]]
    /// tippt gerade (`typ.{uid}` = Zeitpunkt, gültig 7 s)
    public let tippt: [String: Int64]
    public let fixiert: FixierteNachricht?
    /// Altlasten im Chat-Dokument, nur der eigene Eintrag (vor der Übernahme nach chread/chcfg)
    public let altGelesen: Int64
    public let altEinstellung: ChatEinstellung
    /// Chat-Anfrage (`rq`, Regeln 23, Ferdinand 16.12.2026): Externe schreiben zu einer Reiseankündigung
    public let anfrage: ChatAnfrage?
    /// Letzte Reaktion/Stimme auf eine Nachricht (`ev`, 18.12.2026) – für den Hinweis an die Verfasserin
    public let ereignis: ChatEreignis?
    /// eigenes Gruppenbild (`pic`, 25.12.2026) = Kennung des Dokuments `msgs/{pic}` mit `{from, img}`, leer = ohne
    public let bild: String
    /// zuletzt mit @ erwähnt (`mnt.{uid}` = Zeit der Nachricht, nur Gruppen, 25.12.2026)
    public let erwaehnt: [String: Int64]
    /// für alle gelöschte Nachrichten (`gel.{Nachricht}` = Zeit, höchstens 200, 25.12.2026)
    public let geloeschte: [String: Int64]
    /// später Dazugekommene (`jn.{uid}` = Beitritt, 25.12.2026): zählen für ältere Nachrichten beim Lesestatus nicht mit
    public let beitritt: [String: Int64]

    /// derselbe Chat mit anderer Vorschau (nur für mich gelöschte letzte Nachricht, blockierte Personen)
    public func mit(letzte neu: ChatLetzte?) -> Chat { var c = self; c.letzte = neu; return c }

    public init(id: String, felder d: [String: Any], ich: String) {
        self.id = id
        mitglieder = ChatFeld.texte(d["members"]).filter(Kennung.gueltig)
        var n: [String: String] = [:]
        for (k, v) in ChatFeld.karte(d["names"]) { if let s = v as? String, !s.isEmpty { n[k] = s } }
        namen = n
        at = ChatFeld.ms(d["at"])
        letzte = ChatLetzte(d["last"])
        gruppe = ChatFeld.wahr(d["grp"]) || ChatKennung.istGruppe(id)
        name = ChatFeld.text(d["name"])
        admin = ChatFeld.text(d["admin"])
        reise = ChatFeld.text(d["trip"])
        zugestellt = ChatFeld.zeiten(d["dl"])
        var zz: [String: [Int64]] = [:]
        for (k, v) in ChatFeld.karte(d["dlh"]) { zz[k] = ChatFeld.liste(v).map { ChatFeld.ms($0) }.filter { $0 > 0 }.sorted() }
        zustellzeiten = zz
        // eigener Eintrag weg: das eigene „schreibt …“ (alle 4 s beim Tippen) ändert so den Chat nicht und
        // zeichnet Übersicht und Verlauf nicht neu (Fehlerprotokoll 16.12.2026 „Emojis kommen verzögert an“)
        tippt = ChatFeld.zeiten(d["typ"]).filter { $0.key != ich }
        if let p = d["pin"] as? [String: Any], let pid = Kennung.aus(p["id"]) {
            fixiert = FixierteNachricht(id: pid, text: ChatFeld.text(p["t"]), von: ChatFeld.text(p["from"]), at: ChatFeld.ms(p["at"]))
        } else {
            fixiert = nil
        }
        altGelesen = ChatFeld.zeiten(d["read"])[ich] ?? 0
        var alt = ChatEinstellung()
        if let m = ChatFeld.karte(d["mute"])[ich] { alt.stumm = ChatFeld.wahr(m) }
        alt.geleert = ChatFeld.zeiten(d["clr"])[ich] ?? 0
        alt.geloescht = ChatFeld.zeiten(d["del"])[ich] ?? 0
        alt.verborgen = Set(ChatFeld.karte(ChatFeld.karte(d["hide"])[ich]).compactMap { ChatFeld.wahr($0.value) ? $0.key : nil })
        if let l = ChatFeld.karte(d["look"])[ich] { alt.aussehen = ChatAussehen(felder: l) }
        altEinstellung = alt
        anfrage = ChatAnfrage(d["rq"], ich: ich)
        ereignis = ChatEreignis(d["ev"])
        bild = gruppe ? ChatFeld.text(d["pic"]) : ""
        erwaehnt = ChatFeld.zeiten(d["mnt"])
        geloeschte = ChatFeld.zeiten(d["gel"])
        beitritt = ChatFeld.zeiten(d["jn"])
    }

    /// Anfrage an mich (`anRq`): steht unter „Anfragen“ statt in der Liste, bis ich annehme oder antworte
    public var anfrageAnMich: Bool { anfrage?.anMich ?? false }

    /// Zweier-Chat: die andere Person
    public func partner(ich: String) -> String {
        if gruppe { return "" }
        return mitglieder.first { $0 != ich } ?? id.split(separator: "_").map(String.init).first { $0 != ich } ?? ""
    }

    public var istReisechat: Bool { !reise.isEmpty || id.hasPrefix("gt") }
}

/// `chats/{id}.rq` = {by, p, z, via?, vian?} – Chat als Anfrage zu einer Ankündigung (Web 09e `anRq`)
public struct ChatAnfrage: Sendable, Hashable {
    /// Absender
    public let von: String
    /// Ankündigung
    public let ankuendigung: String
    /// Ziel der Reise
    public let ziel: String
    /// weitergeleitet über (uid, Name)
    public let ueber: String
    public let ueberName: String
    /// Empfänger bin ich (Absender sieht „Anfrage gesendet“)
    public let anMich: Bool

    public init?(_ wert: Any?, ich: String) {
        let d = ChatFeld.karte(wert)
        let by = ChatFeld.text(d["by"])
        guard !by.isEmpty else { return nil }
        von = by
        ankuendigung = ChatFeld.text(d["p"])
        ziel = ChatFeld.text(d["z"])
        ueber = ChatFeld.text(d["via"])
        ueberName = ChatFeld.text(d["vian"])
        anMich = !ich.isEmpty && by != ich
    }
}

/// `chcfg/{uid}/c/{chatId}` – persönliche Einstellungen je Chat (privat)
public struct ChatEinstellung: Sendable, Hashable {
    public var stumm: Bool?
    /// „Chat leeren“: ältere Nachrichten nur für mich aus
    public var geleert: Int64 = 0
    /// „Chat löschen“: aus meiner Liste, bis eine neue Nachricht kommt
    public var geloescht: Int64 = 0
    /// „Für dich löschen“: Nachrichten-IDs
    public var verborgen: Set<String> = []
    public var archiviert = false
    /// Chat oben fixiert (Zeitpunkt = Reihenfolge), 0 = nicht fixiert
    public var fixiertAt: Int64 = 0
    /// „Als ungelesen markieren“ (`unr`), Öffnen nimmt es weg
    public var ungelesenMarkiert = false
    /// Chat-Design (`look`), nil = nicht gesetzt
    public var aussehen: ChatAussehen?
    /// eigenes Hintergrundfoto (`bgph`, data-URL)
    public var hintergrundFoto = ""
    /// Mit Stern markierte Nachrichten (`star`: Nachrichten-ID → true, seit 18.12.2026), wiederzufinden in der Chat-Info
    public var markiert: Set<String> = []
    /// Chat als Favorit markiert (`fav`, Chat-Filter, seit 19.12.2026) – hängt nur am Chat, nicht an der Person
    public var favorit = false
    /// Eigener Mitteilungston für diesen Chat (`ton`, seit 25.12.2026), leer = Ton des Geräts
    public var ton = ""
    /// Vorschau, nachdem die letzte Nachricht nur für mich gelöscht wurde (`hl`, 25.12.2026)
    public var ersatz: LetzteErsatz?

    public init() {}

    public init(felder d: [String: Any]) {
        if d["mute"] != nil { stumm = ChatFeld.wahr(d["mute"]) }
        geleert = ChatFeld.ms(d["clr"])
        geloescht = ChatFeld.ms(d["del"])
        verborgen = Set(ChatFeld.karte(d["hide"]).compactMap { ChatFeld.wahr($0.value) ? $0.key : nil })
        archiviert = ChatFeld.wahr(d["arc"])
        fixiertAt = ChatFeld.ms(d["pin"])
        ungelesenMarkiert = ChatFeld.wahr(d["unr"])
        if d["look"] != nil { aussehen = ChatAussehen(felder: d["look"]) }
        hintergrundFoto = ChatFeld.text(d["bgph"])
        markiert = Set(ChatFeld.karte(d["star"]).compactMap { ChatFeld.wahr($0.value) ? $0.key : nil })
        favorit = ChatFeld.wahr(d["fav"])
        ton = ChatFeld.text(d["ton"])
        ersatz = LetzteErsatz(d["hl"])
    }

    /// Neue Einstellung (chcfg) vor der alten im Chat-Dokument, wie `cfgGet`/`cfgOld`
    public static func zusammen(neu: ChatEinstellung?, alt: ChatEinstellung) -> ChatEinstellung {
        var e = neu ?? ChatEinstellung()
        if e.stumm == nil { e.stumm = alt.stumm }
        e.geleert = max(e.geleert, alt.geleert)
        e.geloescht = max(e.geloescht, alt.geloescht)
        e.verborgen.formUnion(alt.verborgen)
        if e.aussehen == nil { e.aussehen = alt.aussehen }
        return e
    }
}

/// `chcfg.hl` = {at, v}: gilt nur, solange die letzte Nachricht des Chats die von `at` ist; `v` = die davor, null = keine
public struct LetzteErsatz: Sendable, Hashable {
    public let at: Int64
    public let vorschau: ChatLetzte?
    public init?(_ v: Any?) {
        guard let d = v as? [String: Any], ChatFeld.ms(d["at"]) > 0 else { return nil }
        at = ChatFeld.ms(d["at"])
        vorschau = ChatLetzte(d["v"])
    }
}

// MARK: - Nachrichten

/// `chats/{chatId}/msgs/{id}` – eine Nachricht. Die Art ergibt sich aus den vorhandenen Feldern.
public struct ChatNachricht: Identifiable, Sendable, Hashable {
    public let id: String
    public let von: String
    public let at: Int64
    public let text: String
    public let album: [AlbumBild]
    /// alte Einzelbild-Nachricht (`img` als data-URL mit `at`)
    public let bild: String?
    public let foto: GeteiltesFoto?
    public let ort: GeteilterOrt?
    public let tag: GeteilterTag?
    public let umfrage: Umfrage?
    public let sprache: Sprachnachricht?
    public let ankunft: Ankunft?
    public let reise: GeteilteReise?
    public let kontakt: GeteilterKontakt?
    public let dokument: ChatDokument?
    /// Foto zur Einmalansicht (`eo`, 25.12.2026, ChatEinmal.swift)
    public let einmal: EinmalFoto?
    public let system: SystemNachricht?
    public let antwortAuf: Zitat?
    public let story: StoryAntwort?
    public let weitergeleitet: Bool
    /// für alle gelöscht (`del`, 19.12.2026): nur noch `{from, at, del:true}`, die Blase zeigt den Hinweis
    public let geloescht: Bool
    /// mit @ erwähnte Mitglieder (`mn`: uid → Name, wie er im Text steht, 25.12.2026)
    public let erwaehnungen: [String: String]
    /// uid → Emoji
    public let reaktionen: [String: String]
    /// Rohdaten von `photo`, `day` und `trip` (Weiterleiten schickt sie unverändert wie chFwdTo)
    public let fotoRoh: JSONWert?
    public let tagRoh: JSONWert?
    public let reiseRoh: JSONWert?

    public init(id: String, felder d: [String: Any]) {
        self.id = id
        von = ChatFeld.text(d["from"])
        at = ChatFeld.ms(d["at"])
        text = ChatFeld.text(d["t"])
        album = ChatFeld.liste(d["al"]).compactMap { AlbumBild($0) }
        bild = (d["img"] as? String).flatMap { $0.isEmpty ? nil : $0 }
        // wie chNorm: als Foto gespeicherte Orte (Vorschaubild als data-URL) wieder als Ort behandeln
        let roh = ChatFeld.karte(d["photo"])
        if !roh.isEmpty, !GeteiltesFoto.istFoto(roh) {
            foto = nil
            ort = GeteilterOrt(d["place"] ?? roh)
        } else {
            foto = roh.isEmpty ? nil : GeteiltesFoto(roh)
            ort = GeteilterOrt(d["place"])
        }
        tag = GeteilterTag(d["day"])
        fotoRoh = foto == nil ? nil : JSONWert(beliebig: d["photo"])
        tagRoh = tag == nil ? nil : JSONWert(beliebig: d["day"])
        umfrage = Umfrage(d["poll"], stimmen: d["pv"])
        sprache = Sprachnachricht(d["vo"])
        ankunft = Ankunft(d["eta"])
        reise = GeteilteReise(d["trip"])
        reiseRoh = reise == nil ? nil : JSONWert(beliebig: d["trip"])
        kontakt = GeteilterKontakt(d["ct"])
        dokument = ChatDokument(d["doc"])
        einmal = EinmalFoto(d["eo"], geoeffnet: d["ev"])
        system = SystemNachricht(d["sys"])
        antwortAuf = Zitat(d["re"])
        story = StoryAntwort(d["sr"])
        weitergeleitet = ChatFeld.wahr(d["fwd"])
        geloescht = ChatFeld.wahr(d["del"])
        var mn: [String: String] = [:]
        for (u, n) in ChatFeld.karte(d["mn"]) { if let s = n as? String, !s.isEmpty { mn[u] = s } }
        erwaehnungen = mn
        var rx: [String: String] = [:]
        for (u, e) in ChatFeld.karte(d["rx"]) { if let s = e as? String, !s.isEmpty { rx[u] = s } }
        reaktionen = rx
    }

    /// Kurztext für Zitat, Vorschau und Suche
    public var kurztext: String {
        if geloescht { return "Nachricht gelöscht" }
        if !text.isEmpty { return text }
        if einmal != nil { return EinmalFoto.kurztext }
        if !album.isEmpty { return album.count == 1 ? "Foto" : "\(album.count) Fotos" }
        if bild != nil { return "Foto" }
        if let f = foto { return f.name.isEmpty ? "Foto" : f.name }
        if let o = ort { return o.name }
        if let t = tag { return "Tag \(t.nummer) · \(t.titel)" }
        if let u = umfrage { return "Abstimmung: \(u.frage)" }
        if sprache != nil { return "Sprachnachricht" }
        if let a = ankunft { return a.ziel.isEmpty ? "Ankunft" : "Ankunft: \(a.ziel)" }
        if let r = reise { return r.name.isEmpty ? "Reise" : r.name }
        if let k = kontakt { return k.name.isEmpty ? "Kontakt" : k.name }
        if let d = dokument { return d.name.isEmpty ? "Dokument" : d.name }
        return ""
    }
}

public struct AlbumBild: Sendable, Hashable, Identifiable {
    /// ID der Nachricht mit dem großen Bild (`{from, img}` ohne `at`)
    public let id: String
    /// Vorschaubild als data-URL
    public let vorschau: String
    public let breite: Double
    public let hoehe: Double
    /// `st: 1` = großes Bild in Storage `chats/{chatId}/img/{id}`, sonst Dokument `msgs/{id}` mit `img`
    public let imSpeicher: Bool
    /// Blurhash (`bh`, seit 17.12.2026): bleibt, wenn der Server das Foto nach 30 Tagen gelöscht hat
    public let bh: String
    /// Aufnahmeort aus den Metadaten (`la`/`lo`, seit 18.12.2026, nur wenn der Absender „Ort mitsenden“ an hatte)
    public let ortBreite: Double?
    public let ortLaenge: Double?
    /// Foto hat einen Ort: „Auf Karte zeigen“, Kartenknopf und Reise-Zeilen der Fotoansicht
    public var hatOrt: Bool { ortBreite != nil && ortLaenge != nil }

    /// Für die wartende Blase beim Senden (Fotos noch nicht hochgeladen)
    public init(id: String, vorschau: String, breite: Double, hoehe: Double, imSpeicher: Bool, bh: String = "",
                ortBreite: Double? = nil, ortLaenge: Double? = nil) {
        self.id = id; self.vorschau = vorschau; self.breite = breite; self.hoehe = hoehe; self.imSpeicher = imSpeicher; self.bh = bh
        self.ortBreite = ortBreite; self.ortLaenge = ortLaenge
    }

    init?(_ v: Any) {
        guard let d = v as? [String: Any], let id = Kennung.aus(d["id"]) else { return nil }
        self.id = id
        vorschau = ChatFeld.text(d["th"])
        breite = ChatFeld.zahl(d["w"]) ?? 0
        hoehe = ChatFeld.zahl(d["h"]) ?? 0
        imSpeicher = ChatFeld.wahr(d["st"])
        bh = ChatFeld.text(d["bh"])
        // nur gültige Lagen (0/0 = kein GPS, wie FotoDatei.metadaten)
        let la = ChatFeld.zahl(d["la"]), lo = ChatFeld.zahl(d["lo"])
        if let la, let lo, abs(la) <= 90, abs(lo) <= 180, la != 0 || lo != 0 {
            ortBreite = la; ortLaenge = lo
        } else {
            ortBreite = nil; ortLaenge = nil
        }
    }
}

/// Geteiltes Reisefoto (`photo`): Kennung + Reise + Ort
public struct GeteiltesFoto: Sendable, Hashable {
    public let foto: String
    public let ortId: String
    /// geteilte Reise-ID
    public let reise: String
    public let name: String
    public let kategorie: String
    public let reiseName: String
    /// Vorschaubild als data-URL (falls mitgeschickt)
    public let vorschau: String

    /// wie chIsPhoto: `ph` ist eine Foto-Kennung (kein Bild, kein Link) und `pid` gesetzt
    static func istFoto(_ d: [String: Any]) -> Bool {
        guard let ph = d["ph"] as? String, !ph.isEmpty, !ph.hasPrefix("data:"), !ph.hasPrefix("http"), !ph.contains("/") else { return false }
        return !(ChatFeld.text(d["pid"]).isEmpty)
    }

    init(_ d: [String: Any]) {
        foto = ChatFeld.text(d["ph"])
        ortId = ChatFeld.text(d["pid"])
        reise = ChatFeld.text(d["gid"])
        name = ChatFeld.text(d["n"])
        kategorie = ChatFeld.text(d["c"])
        reiseName = ChatFeld.text(d["trip"])
        vorschau = ChatFeld.text(d["th"])
    }
}

/// Geteilter Ort (`place`)
public struct GeteilterOrt: Sendable, Hashable, Identifiable {
    public var id: String { "\(name)|\(breite ?? 0)|\(laenge ?? 0)" }
    public let name: String
    public let kategorie: String
    public let adresse: String
    public let breite: Double?
    public let laenge: Double?
    /// Vorschaubild als data-URL
    public let vorschau: String
    /// Bewertung (Schlüssel wie RATES in der Web-App)
    public let bewertung: String

    init?(_ v: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        name = ChatFeld.text(d["n"])
        kategorie = ChatFeld.text(d["c"])
        adresse = ChatFeld.text(d["addr"])
        breite = Lage.gueltig(ChatFeld.zahl(d["la"]), bis: 90)
        laenge = Lage.gueltig(ChatFeld.zahl(d["lo"]), bis: 180)
        let ph = ChatFeld.text(d["ph"])
        vorschau = ph.hasPrefix("data:") ? ph : ""
        bewertung = ChatFeld.text(d["rating"])
    }

    public var hatLage: Bool {
        guard let b = breite, let l = laenge else { return false }
        return !(b == 0 && l == 0) && abs(b) <= 90 && abs(l) <= 180
    }
}

/// Geteilter Tag (`day`)
public struct GeteilterTag: Sendable, Hashable {
    public struct Stopp: Sendable, Hashable {
        public let name: String
        public let kategorie: String
        /// Gruppe am Tag (Spots)
        public let gruppe: String
    }
    public let nummer: Int
    public let titel: String
    public let reiseName: String
    public let km: Double
    public let stopps: [Stopp]
    /// Nachricht aus „Gruppe schicken“ (`gn`)
    public let gruppenName: String

    init?(_ v: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        nummer = Int(sicher: ChatFeld.zahl(d["dn"]) ?? 1)
        titel = ChatFeld.text(d["dt"])
        reiseName = ChatFeld.text(d["trip"])
        km = ChatFeld.zahl(d["km"]) ?? 0
        gruppenName = ChatFeld.text(d["gn"])
        stopps = ChatFeld.liste(d["st"]).compactMap {
            guard let s = $0 as? [String: Any] else { return nil }
            return Stopp(name: ChatFeld.text(s["n"]), kategorie: ChatFeld.text(s["c"]), gruppe: ChatFeld.text(s["g"]))
        }
    }
}

/// Abstimmung (`poll`, Stimmen in `pv`)
public struct Umfrage: Sendable, Hashable {
    public struct Antwort: Sendable, Hashable {
        /// Schlüssel der Stimme: Nummer (als Text) oder bei Platzhalter-Abstimmungen die Ort-ID
        public let schluessel: String
        public let text: String
    }
    public let frage: String
    public let antworten: [Antwort]
    public let mehrere: Bool
    public let beendet: Bool
    /// Platzhalter-Abstimmung im Reisechat (`v: 2`)
    public let platzhalter: Bool
    /// uid → gewählte Schlüssel
    public let stimmen: [String: [String]]
    /// Platzhalter-Abstimmung: Reise (`trip`) und Platzhalter-Ort (`ph`)
    public let reise: String
    public let platzhalterId: String

    init?(_ v: Any?, stimmen roh: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        frage = ChatFeld.text(d["q"])
        reise = ChatFeld.text(d["trip"])
        platzhalterId = ChatFeld.text(d["ph"])
        mehrere = ChatFeld.wahr(d["mu"])
        beendet = ChatFeld.wahr(d["end"])
        platzhalter = ChatFeld.zahl(d["v"]) == 2
        var a: [Antwort] = []
        var gesehen = Set<String>()
        for (i, o) in ChatFeld.liste(d["o"]).enumerated() {
            let k: String
            let t: String
            if let m = o as? [String: Any] {
                t = ChatFeld.text(m["t"])
                k = platzhalter ? ChatFeld.text(m["pid"]) : String(i)
            } else {
                t = ChatFeld.text(o)
                k = String(i)
            }
            if k.isEmpty || gesehen.contains(k) { continue }
            gesehen.insert(k)
            a.append(Antwort(schluessel: k, text: t))
        }
        antworten = a
        var s: [String: [String]] = [:]
        for (u, w) in ChatFeld.karte(roh) {
            let l = ChatFeld.liste(w).map { ChatFeld.text($0) }.filter { gesehen.contains($0) }
            if !l.isEmpty { s[u] = l }
        }
        stimmen = s
    }

    /// Stimmen je Antwort (gleiche Reihenfolge wie `antworten`)
    public var zaehlung: [Int] {
        antworten.map { a in stimmen.values.filter { $0.contains(a.schluessel) }.count }
    }
    public var teilnehmer: Int { stimmen.count }

    /// Antworten nach Stimmen, vorn die führende (bei Gleichstand die Reihenfolge der Abstimmung)
    public var nachStimmen: [Antwort] {
        let z = zaehlung
        return antworten.indices.sorted { (z[$0], -$0) > (z[$1], -$1) }.map { antworten[$0] }
    }
}

/// Sprachnachricht (`vo`); Ton in Teilen unter `{id}`, `{id}_1` …
public struct Sprachnachricht: Sendable, Hashable {
    public let id: String
    public let teile: Int
    public let dauer: Double
    public let mime: String
    /// Wellenform als Ziffern 0–9
    public let welle: [Int]
    /// `st: 1` = Ton als Datei in Storage `chats/{chatId}/vo/{id}`, sonst Teile in `msgs`
    public let imSpeicher: Bool

    init?(_ v: Any?) {
        guard let d = v as? [String: Any], let id = Kennung.aus(d["id"]) else { return nil }
        self.id = id
        imSpeicher = ChatFeld.wahr(d["st"])
        teile = min(200, max(1, Int(sicher: ChatFeld.zahl(d["n"]) ?? 1)))
        dauer = ChatFeld.zahl(d["d"]) ?? 0
        mime = ChatFeld.text(d["mt"])
        let w = ChatFeld.text(d["wv"]).compactMap { $0.wholeNumberValue }
        welle = w.isEmpty ? Array(repeating: 3, count: 18) : w
    }

    /// Kennungen der Nachrichten mit den Tonteilen
    public var teilIds: [String] { (0..<teile).map { $0 == 0 ? id : "\(id)_\($0)" } }
}

/// Geteilte Ankunft aus der Navigation (`eta`)
public struct Ankunft: Sendable, Hashable {
    public let ziel: String
    public let at: Int64
    /// walk, bike, oepnv, ferry, car
    public let art: String
    /// go, arr, end
    public let zustand: String

    init?(_ v: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        ziel = ChatFeld.text(d["n"]); at = ChatFeld.ms(d["at"]); art = ChatFeld.text(d["mode"]); zustand = ChatFeld.text(d["st"])
    }

    /// Zustand für die Anzeige: Eine Stunde nach der Ankunftszeit gilt „unterwegs“ als beendet – die App des Absenders meldet
    /// das Ende nicht, wenn sie vorher geschlossen wurde (Ferdinand 25.12.2026, wie Web)
    public func anzeige(jetzt: Int64) -> String { zustand == "go" && at > 0 && jetzt > at + 3_600_000 ? "end" : zustand }
}

/// Geteilte Reise (`trip`)
public struct GeteilteReise: Sendable, Hashable {
    public let id: String
    public let name: String
    /// view, viewer, member
    public let rolle: String
    public let zeitraum: String
    public let tage: Int
    public let ziele: [String]
    public let vorschau: String
    /// Zahl der Orte (`np`) und Momentaufnahme der Tage (`dy`: l = Beschriftung, p = Orte {n, c}) für „Nur ansehen“
    public let orteAnzahl: Int
    public let momentTage: [MomentTag]

    public struct MomentTag: Sendable, Hashable {
        public let titel: String
        public let orte: [MomentOrt]
    }
    public struct MomentOrt: Sendable, Hashable {
        public let name: String
        public let kategorie: String
    }

    /// Einladung (Mitreisende/Beobachter) statt Momentaufnahme
    public var istEinladung: Bool { rolle == "member" || rolle == "viewer" }

    init?(_ v: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        id = Kennung.aus(d["id"]) ?? ""; name = ChatFeld.text(d["n"]); rolle = ChatFeld.text(d["role"]); zeitraum = ChatFeld.text(d["rg"])
        tage = Int(sicher: ChatFeld.zahl(d["nd"]) ?? 0); ziele = ChatFeld.texte(d["ot"]); vorschau = ChatFeld.text(d["th"])
        orteAnzahl = Int(sicher: ChatFeld.zahl(d["np"]) ?? 0)
        momentTage = ((d["dy"] as? [Any]) ?? []).compactMap { x in
            guard let t = x as? [String: Any] else { return nil }
            let orte = ((t["p"] as? [Any]) ?? []).compactMap { p -> MomentOrt? in
                guard let o = p as? [String: Any] else { return nil }
                return MomentOrt(name: ChatFeld.text(o["n"]), kategorie: ChatFeld.text(o["c"]))
            }
            return MomentTag(titel: ChatFeld.text(t["l"]), orte: orte)
        }
    }
}

public struct GeteilterKontakt: Sendable, Hashable {
    public let uid: String
    public let name: String
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], let u = d["u"] as? String, !u.isEmpty else { return nil }
        uid = u; name = ChatFeld.text(d["n"])
    }
}

/// PDF in Storage `chats/{chatId}/docs/{id}`
public struct ChatDokument: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let groesse: Int
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], let id = Kennung.aus(d["id"]) else { return nil }
        self.id = id; name = ChatFeld.text(d["n"]); groesse = Int(sicher: ChatFeld.zahl(d["sz"]) ?? 0)
    }
}

public struct SystemNachricht: Sendable, Hashable {
    public let art: String
    public let name: String
    public let auswahl: String
    public let personen: [String]
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        art = ChatFeld.text(d["k"]); name = ChatFeld.text(d["n"]); auswahl = ChatFeld.text(d["a"]); personen = ChatFeld.texte(d["u"])
    }
}

/// Antwort auf eine Nachricht (`re`)
public struct Zitat: Sendable, Hashable {
    public let id: String
    public let von: String
    public let text: String
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], let id = Kennung.aus(d["id"]) else { return nil }
        self.id = id; von = ChatFeld.text(d["from"]); text = ChatFeld.text(d["t"])
    }
}

/// Antwort auf eine Story (`sr`)
public struct StoryAntwort: Sendable, Hashable {
    public let besitzer: String
    public let vorschau: String
    init?(_ v: Any?) {
        guard let d = v as? [String: Any], !d.isEmpty else { return nil }
        besitzer = ChatFeld.text(d["o"]); vorschau = ChatFeld.text(d["th"])
    }
}

/// Bilder kommen im Chat noch als data-URL (Base64) aus Firestore
public enum DatenURL {
    /// „data:image/jpeg;base64,…“ oder reines Base64 → Bytes
    public static func daten(_ s: String) -> Data? {
        guard !s.isEmpty else { return nil }
        let teil: Substring
        if s.hasPrefix("data:"), let k = s.firstIndex(of: ",") { teil = s[s.index(after: k)...] } else { teil = Substring(s) }
        return Data(base64Encoded: String(teil), options: .ignoreUnknownCharacters)
    }
}
