import Foundation

// Reise ankündigen und Tipps sammeln wie die Web-App (09e-ankuendigen.js, Entscheidungen F1–F7 vom 07.12.2026).
// Daten (docs/DATENMODELL.md, Regeln (6)/(12)):
// - eigene Ankündigung privat `users/{ich}/plans/{id}` (mit Empfängerliste `rcp`),
// - je Empfänger eine Kopie `planIn/{empfänger}/items/{ich}_{id}` = {by, byn, pid, z, o (≤ 5), from, to, msg (≤ 300), until, at, nt?},
// - Tipps an den Reisenden `planTips/{reisender}/items/{id}` = {from, fromN, pid, kind p|t, n, c, la, lo, addr, rate, note, at, st}.

/// Eigene Ankündigung (`users/{ich}/plans/{id}`). Unbekannte Schlüssel bleiben in `roh` erhalten.
public struct Ankuendigung: Sendable, Equatable, Identifiable {
    public let id: String
    public var roh: [String: JSONWert]

    public init(id: String, felder: [String: JSONWert]) {
        self.id = id
        var f = felder
        f["id"] = nil
        roh = f
    }

    /// neue, leere Ankündigung
    public init(id: String, jetzt: Double) {
        self.id = id
        roh = ["at": .zahl(jetzt.rounded(.down)), "rcp": .liste([])]
    }

    private func t(_ k: String) -> String { roh[k]?.text ?? "" }

    /// Reise oder Ziel, aus dem angekündigt wurde
    public var quelle: String { get { t("src") } set { roh["src"] = .text(newValue) } }
    /// „t“ Reise, „z“ Ziel
    public var art: String { get { t("kind") } set { roh["kind"] = .text(newValue) } }
    public var ziel: String { get { t("z") } set { roh["z"] = .text(newValue) } }
    public var orte: [JSONWert] { get { roh["o"]?.liste ?? [] } set { roh["o"] = .liste(newValue) } }
    public var nachricht: String { get { t("msg") } set { roh["msg"] = .text(newValue) } }
    public var von: String { get { t("from") } set { roh["from"] = .text(newValue) } }
    public var bis: String { get { t("to") } set { roh["to"] = .text(newValue) } }
    public var endetAm: String { get { t("until") } set { roh["until"] = .text(newValue) } }
    /// „fr“ alle Freunde, „sel“ Auswahl
    public var wer: String { get { t("aud").isEmpty ? "fr" : t("aud") } set { roh["aud"] = .text(newValue) } }
    public var auswahl: [String] { get { roh["sel"]?.textListe ?? [] } set { roh["sel"] = .liste(newValue.map { .text($0) }) } }
    public var gruppen: [String] { get { roh["grp"]?.textListe ?? [] } set { roh["grp"] = .liste(newValue.map { .text($0) }) } }
    public var abonnenten: Bool { get { roh["subs"]?.istWahr ?? false } set { roh["subs"] = .wahr(newValue) } }
    public var beendet: Bool { get { roh["end"]?.istWahr ?? false } set { roh["end"] = .wahr(newValue) } }
    public var mitteilung: Bool { get { roh["nt"] != .wahr(false) } set { roh["nt"] = .wahr(newValue) } }
    /// „Freunde dürfen teilen“ (Ferdinand 16.12.2026, Standard an; nur `fw:false` wird geschrieben)
    public var teilen: Bool { get { roh["fw"] != .wahr(false) } set { roh["fw"] = .wahr(newValue) } }
    public var empfaenger: [String] { get { roh["rcp"]?.textListe ?? [] } set { roh["rcp"] = .liste(newValue.map { .text($0) }) } }
    /// Story zur Ankündigung (`stid`)
    public var story: String { get { t("stid") } set { roh["stid"] = .text(newValue) } }
    public var um: Double { roh["at"]?.zahl ?? 0 }

    /// läuft noch (nicht beendet, letzter Tag nicht vorbei) – `anActive`
    public func aktiv(heute: String) -> Bool { !beendet && (endetAm.isEmpty || endetAm >= heute) }

    /// Kopie für einen Empfänger (`anPub`): nur Ziel, Zeitraum, Nachricht – nie Plan, Orte der Reise oder Mitreisende
    public func kopie(ich: String, name: String) -> [String: JSONWert] {
        var d: [String: JSONWert] = [
            "by": .text(ich), "byn": .text(String(name.prefix(60))), "pid": .text(id), "z": .text(String(ziel.prefix(200))),
            "o": .liste(Array(orte.prefix(5))), "from": .text(von), "to": .text(bis), "msg": .text(String(nachricht.prefix(300))),
            "until": .text(endetAm), "at": .zahl(um)
        ]
        if !mitteilung { d["nt"] = .wahr(false) }
        if !teilen { d["fw"] = .wahr(false) }
        return d
    }

    /// erster Ortsname für Kreise („Lissabon“ statt „Lissabon · Porto“)
    public var kurzname: String { orte.first?["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? ziel }
}

/// Ankündigung einer anderen Person in meinem Eingang (`planIn/{ich}/items/{by}_{pid}`)
public struct FremdeAnkuendigung: Sendable, Equatable, Identifiable {
    public let schluessel: String
    public let roh: [String: JSONWert]
    public var id: String { schluessel }

    public init(schluessel: String, felder: [String: JSONWert]) {
        self.schluessel = schluessel
        roh = felder
    }

    public var von: String { roh["by"]?.text ?? "" }
    public var name: String { roh["byn"]?.text ?? "" }
    public var pid: String { roh["pid"]?.text ?? "" }
    public var ziel: String { roh["z"]?.text ?? "" }
    public var orte: [JSONWert] { roh["o"]?.liste ?? [] }
    public var start: String { roh["from"]?.text ?? "" }
    public var ende: String { roh["to"]?.text ?? "" }
    public var nachricht: String { roh["msg"]?.text ?? "" }
    public var endetAm: String { roh["until"]?.text ?? "" }
    public var um: Double { roh["at"]?.zahl ?? 0 }
    public var kurzname: String { orte.first?["n"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? ziel }
    /// weitergeleitet von (uid) und dessen Name – leer bei direkter Ankündigung (Regeln 23)
    public var ueber: String { roh["via"]?.text ?? "" }
    public var ueberName: String { roh["vian"]?.text ?? "" }
    /// darf ich sie weiterleiten bzw. in meiner Story teilen? (Reisender erlaubt es, und nur eine Stufe)
    public var teilbar: Bool { roh["fw"] != .wahr(false) && ueber.isEmpty }
    /// Kopie für einen eigenen Freund (`anFwDoc`): Inhalt unverändert (die Regel vergleicht mit der eigenen Kopie), dazu via/vian, fw:false
    public func weiterleitKopie(ich: String, name: String) -> [String: JSONWert] {
        var d: [String: JSONWert] = [:]
        for k in ["by", "byn", "pid", "z", "o", "from", "to", "msg", "until", "at", "nt"] { if let v = roh[k] { d[k] = v } }
        d["via"] = .text(ich); d["vian"] = .text(String(name.prefix(80))); d["fw"] = .wahr(false)
        return d
    }

    public func aktiv(heute: String) -> Bool { !(roh["end"]?.istWahr ?? false) && (endetAm.isEmpty || endetAm >= heute) }
}

/// Tipp an mich (`planTips/{ich}/items/{id}`)
public struct Tipp: Sendable, Equatable, Identifiable {
    public let id: String
    public let roh: [String: JSONWert]

    public init(id: String, felder: [String: JSONWert]) {
        self.id = id
        roh = felder
    }

    public var von: String { roh["from"]?.text ?? "" }
    public var name: String { roh["fromN"]?.text ?? "" }
    public var pid: String { roh["pid"]?.text ?? "" }
    /// reiner Text (kein Ort)
    public var istText: Bool { roh["kind"]?.text == "t" }
    public var ortName: String { roh["n"]?.text ?? "" }
    public var kategorie: String { roh["c"]?.text ?? "sight" }
    public var breite: Double? { roh["la"]?.alsBreite }
    public var laenge: Double? { roh["lo"]?.alsLaenge }
    public var adresse: String { roh["addr"]?.text ?? "" }
    public var bewertung: String { roh["rate"]?.text ?? "" }
    public var notiz: String { roh["note"]?.text ?? "" }
    public var um: Double { roh["at"]?.zahl ?? 0 }
    /// „“ neu, „m“ gemerkt/behalten, „h“ ausgeblendet
    public var stand: String { roh["st"]?.text ?? "" }
    /// über wen die Ankündigung kam (bei Externen, Regeln 23)
    public var ueber: String { roh["via"]?.text ?? "" }
}

/// Ort, den ich als Tipp anbieten kann (eigene besuchte Orte im Gebiet oder Suchtreffer)
public struct TippOrt: Sendable, Equatable, Identifiable, Hashable {
    public let id: String
    public let name: String
    public let kategorie: String
    public let breite: Double
    public let laenge: Double
    public let adresse: String
    /// Name der eigenen Bewertung („Must Have“), leer bei Suchtreffern
    public let bewertung: String
    public let rang: Int

    public init(id: String, name: String, kategorie: String, breite: Double, laenge: Double, adresse: String, bewertung: String = "", rang: Int = 99) {
        self.id = id
        self.name = name
        self.kategorie = kategorie
        self.breite = breite
        self.laenge = laenge
        self.adresse = adresse
        self.bewertung = bewertung
        self.rang = rang
    }
}

public enum Ankuendigen {
    /// Standard-Umkreis eines Ziels ohne Rahmen (`ZR`, 30 km)
    public static let umkreis: Double = 30_000

    /// „3.–7. Dez.“, „ab 3.12.“ oder „ohne Datum“ (`anWhen`)
    public static func wann(_ von: String, _ bis: String) -> String {
        if !von.isEmpty, !bis.isEmpty {
            let z = ChatTeilen.zeitraum(von, bis)
            if !z.isEmpty { return z }
        }
        if !von.isEmpty { return "ab " + ChatTeilen.kurz(von) }
        return "ohne Datum"
    }

    /// Zahl der Tage von a bis b einschließlich (0, wenn ein Datum fehlt)
    public static func tage(_ a: String, _ b: String) -> Int {
        guard let A = Tag.datum(a), let B = Tag.datum(b) else { return 0 }
        return Int((B.timeIntervalSince(A) / 86_400).rounded()) + 1
    }

    /// Jahr/Monat/Tag eines Schlüssels „JJJJ-MM-TT“ (für Datumsauswahl in Ortszeit)
    public static func teile(_ s: String) -> DateComponents? {
        guard let d = Tag.datum(s) else { return nil }
        return Tag.utc.dateComponents([.year, .month, .day], from: d)
    }

    /// kurzes Datum „3.12.“ (`shortD`)
    public static func kurz(_ s: String) -> String { ChatTeilen.kurz(s) }

    /// Empfänger (`anRcp`): alle Freunde oder Auswahl (Gruppen + einzelne, nur aktuelle Freunde), dazu ggf. Abonnenten.
    /// `abonnenten` nil = bisherige Nicht-Freunde unter `bisher` behalten (wenn `mitAbonnenten`).
    public static func empfaenger(wer: String, auswahl: [String], gruppen: [String], mitAbonnenten: Bool,
                                  freunde: [String], gruppenMitglieder: [String: [String]],
                                  abonnenten: [String]?, bisher: [String] = [], ich: String) -> [String] {
        let fr = Set(freunde)
        var aus = Set<String>()
        if wer == "fr" {
            aus.formUnion(fr)
        } else {
            for u in auswahl where fr.contains(u) { aus.insert(u) }
            for g in gruppen { for u in gruppenMitglieder[g] ?? [] where fr.contains(u) { aus.insert(u) } }
        }
        let abos = abonnenten ?? (mitAbonnenten ? bisher.filter { !fr.contains($0) } : [])
        aus.formUnion(abos)
        aus.remove(ich)
        return aus.sorted()
    }

    /// Liegt ein Punkt im Gebiet eines Ziels (`zIn`): Rahmen `bb` [w, s, o, n] mit kleinem Rand, sonst Umkreis `r`
    public static func imGebiet(_ o: JSONWert, breite la: Double, laenge lo: Double) -> Bool {
        if let bb = o["bb"]?.liste?.compactMap(\.zahl), bb.count == 4 {
            let m = 0.02
            return lo >= bb[0] - m && lo <= bb[2] + m && la >= bb[1] - m && la <= bb[3] + m
        }
        guard let ola = o["la"]?.zahl, let olo = o["lo"]?.zahl else { return false }
        return abstand(ola, olo, la, lo) <= (o["r"]?.zahl ?? umkreis)
    }

    /// Entfernung in Metern (Haversine)
    public static func abstand(_ a1: Double, _ o1: Double, _ a2: Double, _ o2: Double) -> Double {
        let r = 6_371_000.0, p = Double.pi / 180
        let da = (a2 - a1) * p, dO = (o2 - o1) * p
        let h = sin(da / 2) * sin(da / 2) + cos(a1 * p) * cos(a2 * p) * sin(dO / 2) * sin(dO / 2)
        return 2 * r * asin(min(1, sqrt(h)))
    }

    /// Gebiete einer Reise oder eines Ziels für die Ankündigung (`anSrcInfo`): Name aus bis zu 3 Orten, je Ort {n, la, lo, bb | r}
    public static func gebiete(_ r: Reise, istZiel: Bool) -> (name: String, orte: [JSONWert]) {
        let os = (r.roh["orte"]?.liste ?? []).filter { o in (o["la"]?.zahl != nil && o["lo"]?.zahl != nil) || o["bb"] != nil }
        let namen = os.compactMap { $0["n"]?.text }.filter { !$0.isEmpty }.prefix(3).joined(separator: " · ")
        let name = namen.isEmpty ? (r.name.isEmpty ? (istZiel ? "Ziel" : "Reise") : r.name) : namen
        let orte: [JSONWert] = os.map { o in
            var x: [String: JSONWert] = ["n": .text(String((o["n"]?.text ?? "").prefix(60)))]
            if let la = o["la"]?.zahl { x["la"] = .zahl(la) }
            if let lo = o["lo"]?.zahl { x["lo"] = .zahl(lo) }
            if let bb = o["bb"] { x["bb"] = bb } else { x["r"] = .zahl(o["r"]?.zahl ?? umkreis) }
            return .objekt(x)
        }
        return (name, orte)
    }

    /// Eigene besuchte, bewertete Orte im Gebiet (`anOwnPlaces`): nur eigene Reisen (keine Ziele, kein Archiv, nicht als Beobachter),
    /// Hauptorte ohne Hotels, abgehakt; beste Bewertung zuerst, gleiche Orte nur einmal.
    public static func eigeneOrte(_ reisen: [(id: String, reise: Reise, besitzer: String)], gebiete: [JSONWert], ich: String) -> [TippOrt] {
        var aus: [TippOrt] = [], gesehen = Set<String>()
        for (tid, r, besitzer) in reisen {
            for (id, p) in r.orte {
                guard p.unterortVon == nil, p.art != "hotel", !p.istPlatzhalter, let la = p.breite, let lo = p.laenge, r.erledigt(id) else { continue }
                guard gebiete.contains(where: { imGebiet($0, breite: la, laenge: lo) }) else { continue }
                let k = p.name.lowercased().trimmingCharacters(in: .whitespaces) + "@" + String(format: "%.3f", la)
                guard gesehen.insert(k).inserted else { continue }
                let b = r.bewertung(id, von: ich, besitzer: besitzer)
                aus.append(TippOrt(id: "o:\(tid):\(id)", name: p.name, kategorie: p.kategorie.isEmpty ? "sight" : p.kategorie,
                                   breite: la, laenge: lo, adresse: p.adresse ?? "",
                                   bewertung: Bewertung.name(b == 0 ? nil : b) ?? "", rang: Bewertung.rang(b == 0 ? nil : b)))
            }
        }
        return aus.sorted { $0.rang != $1.rang ? $0.rang < $1.rang : $0.name.localizedCompare($1.name) == .orderedAscending }
    }

    /// Tipp-Dokument (`anPost`); Ort-Tipp mit Notiz ≤ 400, Text-Tipp ≤ 600
    public static func tippOrt(_ o: TippOrt, notiz: String, ich: String, name: String, pid: String, jetzt: Double) -> [String: JSONWert] {
        [
            "kind": .text("p"), "n": .text(String(o.name.prefix(80))), "c": .text(o.kategorie), "la": .zahl(o.breite), "lo": .zahl(o.laenge),
            "addr": .text(String(o.adresse.prefix(120))), "rate": .text(o.bewertung),
            "note": .text(String(notiz.trimmingCharacters(in: .whitespacesAndNewlines).prefix(400))),
            "from": .text(ich), "fromN": .text(String(name.prefix(60))), "pid": .text(pid), "at": .zahl(jetzt.rounded(.down)), "st": .text("")
        ]
    }

    public static func tippText(_ text: String, ich: String, name: String, pid: String, jetzt: Double) -> [String: JSONWert] {
        [
            "kind": .text("t"), "note": .text(String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(600))),
            "from": .text(ich), "fromN": .text(String(name.prefix(60))), "pid": .text(pid), "at": .zahl(jetzt.rounded(.down)), "st": .text("")
        ]
    }

    /// Ort aus einem Tipp für die Wunschliste der Reise (`anTipSt` „m“): Notiz „Tipp von …“, Herkunft `rec`
    public static func merkEintrag(_ t: Tipp, vonName: String) -> JSONWert? {
        guard !t.istText, let la = t.breite, let lo = t.laenge else { return nil }
        let notiz = "Tipp von " + vonName + (t.notiz.isEmpty ? "" : ": " + String(t.notiz.prefix(300)))
        return .objekt([
            "n": .text(String((t.ortName.isEmpty ? "Ort" : t.ortName).prefix(80))), "c": .text(t.kategorie),
            "la": .zahl((la * 1e6).rounded() / 1e6), "lo": .zahl((lo * 1e6).rounded() / 1e6),
            "addr": .text(String(t.adresse.prefix(120))), "note": .text(String(notiz.prefix(400))),
            "rec": .objekt(["by": .text(t.von), "name": .text(vonName)])
        ])
    }

    /// Ist der Ort schon in der Reise (gleicher Name oder < 60 m entfernt)?
    public static func schonDrin(_ r: Reise, name: String, breite: Double, laenge: Double) -> Bool {
        let n = name.lowercased()
        return r.orte.values.contains { p in
            guard let la = p.breite, let lo = p.laenge else { return false }
            return (p.name.lowercased() == n && abstand(la, lo, breite, laenge) < 500) || abstand(la, lo, breite, laenge) < 60
        }
    }
}
