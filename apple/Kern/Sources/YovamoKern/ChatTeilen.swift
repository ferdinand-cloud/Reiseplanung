import Foundation

/// Abstimmungen und geteilte Inhalte im Chat wie die Web-App (`chPollSend`, `chVote`, `pollToggle`, `chPlaceFrom`, `chLastPl`).
public enum ChatTeilen {
    public static let frageMax = 200
    public static let antwortenMax = 10

    /// Abstimmung `{from, t:"", at, poll:{q, o:[{t}], mu}}`; letzte Zeile „Abstimmung: …“
    public static func umfrageNachricht(von: String, frage: String, antworten: [String], mehrere: Bool, at: Int64) -> [String: Any]? {
        let q = String(frage.trimmingCharacters(in: .whitespacesAndNewlines).prefix(frageMax))
        let o = antworten.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }.prefix(antwortenMax)
        guard !q.isEmpty, o.count >= 2 else { return nil }
        return ["from": von, "t": "", "at": at, "poll": ["q": q, "o": o.map { ["t": String($0.prefix(frageMax))] }, "mu": mehrere] as [String: Any]]
    }

    public static func umfrageLetzte(_ frage: String) -> String { "Abstimmung: " + String(frage.prefix(120)) }

    /// geteilter Ort `place` (chPlaceFrom); Fotos/Vorschau liefert der Aufrufer
    public static func ort(name: String, kategorie: String, breite: Double, laenge: Double, adresse: String = "", reise: String = "",
                           ortId: String = "", reiseId: String = "", bewertung: Int? = nil, vorschau: String? = nil, fotos: [String] = []) -> [String: Any] {
        var p: [String: Any] = ["n": name, "c": kategorie, "la": breite, "lo": laenge, "addr": adresse, "trip": reise]
        if let bewertung { p["rating"] = bewertung }
        if !ortId.isEmpty { p["pid"] = ortId }
        if !reiseId.isEmpty { p["gid"] = reiseId }
        if !fotos.isEmpty { p["phs"] = Array(fotos.suffix(30)) }
        if let vorschau, !vorschau.isEmpty { p["ph"] = vorschau }
        return p
    }
}

extension Umfrage {
    /// eigene Stimme umschalten (pollToggle): Mehrfachauswahl an/aus, sonst genau eine oder keine
    public func umschalten(ich: String, _ schluessel: String) -> [String] {
        var a = stimmen[ich] ?? []
        if mehrere {
            if let j = a.firstIndex(of: schluessel) { a.remove(at: j) } else { a.append(schluessel) }
            a.sort()
        } else {
            a = a.contains(schluessel) ? [] : [schluessel]
        }
        return a
    }

    /// Wert für `pv.{uid}`: Platzhalter-Abstimmung Ort-IDs (Text), sonst Antwort-Nummern (Zahl)
    public func speicherWert(_ a: [String]) -> [Any] {
        platzhalter ? a : a.compactMap { Int($0) }
    }
}

/// Online-Status `pres/{uid}` = {t, v} (Web 08d-online.js): „online“ = sichtbar und Lebenszeichen jünger als 90 s
public enum OnlineStatus {
    public static let herzschlag: TimeInterval = 60
    public static let frisch: Int64 = 90_000

    public static func online(t: Int64, sichtbar: Bool, jetzt: Date = Date()) -> Bool {
        sichtbar && ChatLogik.jetztMs(jetzt) - t < frisch
    }

    public static func text(t: Int64, sichtbar: Bool, jetzt: Date = Date(), kalender: Calendar = .deutsch) -> String {
        guard t > 0 else { return "" }
        if online(t: t, sichtbar: sichtbar, jetzt: jetzt) { return "online" }
        let d = Date(timeIntervalSince1970: Double(t) / 1000)
        let hm = d.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone))
        if kalender.isDate(d, inSameDayAs: jetzt) { return "zuletzt online heute um \(hm)" }
        if let g = kalender.date(byAdding: .day, value: -1, to: jetzt), kalender.isDate(d, inSameDayAs: g) { return "zuletzt online gestern um \(hm)" }
        var f = Date.FormatStyle(locale: Locale(identifier: "de_DE"), calendar: kalender, timeZone: kalender.timeZone).day().month(.abbreviated)
        if !kalender.isDate(d, equalTo: jetzt, toGranularity: .year) { f = f.year() }
        return "zuletzt online am \(d.formatted(f)) um \(hm)"
    }
}

extension ChatTeilen {
    static let wochentag = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"]
    static let monat = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"]

    static func kurz(_ s: String) -> String {
        guard let d = Tag.datum(s) else { return "" }
        let t = Tag.utc.dateComponents([.day, .month], from: d)
        return "\(t.day ?? 0).\(t.month ?? 0)."
    }

    /// Zeitraum wie rangeLabel: „3.–7. Dez.“ bzw. „28.11.–2.12.“
    public static func zeitraum(_ a: String, _ b: String) -> String {
        guard let A = Tag.datum(a), let B = Tag.datum(b) else { return "" }
        let x = Tag.utc.dateComponents([.year, .month, .day], from: A), y = Tag.utc.dateComponents([.year, .month, .day], from: B)
        // gleicher Monat nur im selben Jahr; ein einzelner Tag ohne „31.–31.“; „Mai“ ohne Punkt (wie Web 31.12.2026)
        if x.year == y.year, x.month == y.month, let m = y.month {
            return (x.day == y.day ? "" : "\(x.day ?? 0).–") + "\(y.day ?? 0). \(monat[m - 1].prefix(3))" + (m == 5 ? "" : ".")
        }
        return kurz(a) + "–" + kurz(b)
    }

    /// Reise „nur ansehen“ (cxTripObj, role view) aus dem ÖFFENTLICHEN Reise-Dokument (json = pubOf, ohne Privates)
    public static func reiseAnsehen(_ r: Reise, id: String, vorschau: String? = nil, rolle: ReiseTeilenRolle = .ansehen) -> [String: Any] {
        var o: [String: Any] = ["id": id, "n": r.name.isEmpty ? "Reise" : r.name, "role": rolle.rawValue]
        let rg = zeitraum(r.start, r.ende)
        if !rg.isEmpty { o["rg"] = rg }
        o["ot"] = Array(r.ziele.map(\.name).filter { !$0.isEmpty }.prefix(8))
        var dy: [[String: Any]] = []
        for t in r.tage.prefix(40) {
            let wd = t.datum.map { wochentag[Tag.utc.component(.weekday, from: $0) - 1] } ?? ""
            let L = r.stopps(t.schluessel).filter { !$0.name.isEmpty }.prefix(15)
                .map { ["n": String($0.name.prefix(80)), "c": $0.kategorie] as [String: Any] }
            dy.append(["l": "Tag \(t.nummer) · \(wd) \(kurz(t.schluessel))", "p": Array(L)])
        }
        o["nd"] = dy.count
        o["np"] = r.orte.values.filter { $0.art != "hotel" && !$0.istPlatzhalter && $0.unterortVon == nil }.count
        // Tagesplan nur bei „ansehen“ (cxTripObj); Eingeladene sehen die Reise selbst
        if rolle == .ansehen { o["dy"] = dy.filter { !(($0["p"] as? [Any]) ?? []).isEmpty } }
        if let vorschau, !vorschau.isEmpty { o["th"] = vorschau }
        return o
    }

    public static func reiseLetzte(_ name: String) -> String { "Reise · " + name }

    /// Weiterleiten (`chFwdTo`): Text, Ort, Foto, Tag, Kontakt und Reise „Nur ansehen“ gehen als neue Nachricht mit
    /// `fwd: true`; nil = so nicht weiterleitbar: Abstimmungen, Sprachnachrichten, Reise-Einladungen (gelten der eingeladenen
    /// Person) sowie Alben und PDFs, deren Dateien erst in den Ziel-Chat kopiert werden (`ChatLoeschen.weiterleitbar`).
    /// `ort` = Zeile `last.place`.
    public static func weiterleitung(_ m: ChatNachricht) -> (nachricht: [String: Any], ort: String)? {
        if !m.album.isEmpty || m.umfrage != nil || m.sprache != nil || m.bild != nil
            || m.dokument != nil || m.system != nil || m.geloescht || m.einmal != nil { return nil }
        var n: [String: Any] = ["t": m.text, "fwd": true]
        var ort = ""
        if let f = m.foto, let roh = m.fotoRoh {
            n["photo"] = foundation(roh)
            ort = fotoLetzte(f.name)
        } else if let o = m.ort {
            var p: [String: Any] = ["n": o.name, "c": o.kategorie, "addr": o.adresse]
            if let la = o.breite, let lo = o.laenge { p["la"] = la; p["lo"] = lo }
            if !o.vorschau.isEmpty { p["ph"] = o.vorschau }
            if !o.bewertung.isEmpty { p["rating"] = o.bewertung }
            n["place"] = p
            ort = o.name
        }
        if let t = m.tag, let roh = m.tagRoh {
            n["day"] = foundation(roh)
            ort = tagLetzte(t)
        }
        if let k = m.kontakt {
            n["ct"] = ["u": k.uid, "n": k.name]
            ort = kontaktLetzte(k.name)
        }
        if let r = m.reise {
            guard r.rolle == "view", let roh = m.reiseRoh else { return nil }
            n["trip"] = foundation(roh)
            ort = reiseLetzte(r.name)
        }
        if ort.isEmpty && m.text.isEmpty { return nil }
        return (n, ort)
    }

    /// höchstens so viele Chats auf einmal (Web `CHFWMAX`)
    public static let weiterleitenMax = 10

    /// Ziele für „Weiterleiten an“ (Web `chFwdZiele`): Chats neueste zuerst (ohne Anfragen und Gesperrte), dann Freunde ohne Chat
    /// nach Name. `suche` trifft den Namen, bei Gruppen auch die Mitglieder.
    public static func weiterleitZiele(chats: [Chat], freunde: [String], ich: String, suche: String,
                                       gesperrt: (String) -> Bool, anfrage: (Chat) -> Bool,
                                       titel: (Chat) -> String, name: (String) -> String) -> (chats: [Chat], freunde: [String]) {
        var da = Set<String>()
        var C: [Chat] = []
        for c in chats.sorted(by: { $0.at != $1.at ? $0.at > $1.at : $0.id < $1.id }) {
            da.insert(c.id)
            if !c.gruppe {
                let u = c.partner(ich: ich)
                if u.isEmpty || gesperrt(u) { continue }
            }
            if anfrage(c) { continue }
            if ChatLogik.passt(titel(c), suche: suche)
                || (c.gruppe && c.mitglieder.contains { $0 != ich && ChatLogik.passt(name($0), suche: suche) }) { C.append(c) }
        }
        let F = freunde.filter { !da.contains(ChatKennung.zweier(ich, $0)) && !gesperrt($0) && ChatLogik.passt(name($0), suche: suche) }
            .sorted { name($0).localizedCaseInsensitiveCompare(name($1)) == .orderedAscending }
        return (C, F)
    }

    /// Meldung nach dem Weiterleiten (Web `chFwdGo`)
    public static func weiterleitMeldung(nachrichten n: Int, ziele: [String], fehler: [String]) -> String {
        if fehler.count == ziele.count { return "Weiterleiten fehlgeschlagen" }
        if !fehler.isEmpty { return "Nicht weitergeleitet an " + fehler.joined(separator: ", ") }
        return (n == 1 ? "An " : "\(n) Nachrichten an ") + (ziele.count == 1 ? ziele[0] : "\(ziele.count) Chats") + " weitergeleitet"
    }

    /// Zeile `last.place` für einen geteilten Tag (chLastPl: „Gruppe · Name“ oder „Tag n · Reise“)
    static func tagLetzte(_ t: GeteilterTag) -> String {
        if !t.gruppenName.isEmpty { return "Gruppe · " + t.gruppenName }
        return "Tag \(t.nummer) · " + t.titel
    }

    /// JSONWert zurück in Foundation-Werte für Firestore (ganze Zahlen bleiben Int)
    static func foundation(_ w: JSONWert) -> Any {
        switch w {
        case .objekt(let o): return o.mapValues { foundation($0) }
        case .liste(let l): return l.map { foundation($0) }
        case .text(let s): return s
        case .zahl(let z): return z == z.rounded() && abs(z) < 9e15 ? Int64(z) as Any : z as Any
        case .wahr(let b): return b
        case .null: return NSNull()
        }
    }

    /// Fixieren (`chPinSet`): `chats/{cid}.pin = {id, t, from, by, at}`
    public static func fixierung(_ m: ChatNachricht, ich: String, at: Int64) -> [String: Any] {
        ["id": m.id, "t": ChatSenden.zitatText(m), "from": m.von, "by": ich, "at": at]
    }

    /// Kontakt teilen (`cxCtSend`): `ct {u, n}`, letzte Zeile „Kontakt · Name“
    public static func kontakt(uid: String, name: String) -> [String: Any] { ["t": "", "ct": ["u": uid, "n": String(name.prefix(80))]] }
    public static func kontaktLetzte(_ name: String) -> String { "Kontakt · " + String(name.prefix(80)) }

    /// „In deiner Reise“ (chMatch): eigener Ort in einer Reise (kein Ziel), höchstens 120 m entfernt, Name beginnt gleich (6 Zeichen)
    public static func inReise(name: String, breite: Double?, laenge: Double?, reisen: [ReiseKopf]) -> (reise: String, ort: String)? {
        guard let la = breite, let lo = laenge else { return nil }
        let n = String(name.lowercased().prefix(6))
        for r in reisen where !r.istZiel && !r.geloescht {
            for p in r.ortPunkte where String(p.name.lowercased().prefix(6)) == n && abstand(la, lo, p.breite, p.laenge) < 120 {
                return (r.id, p.id)
            }
        }
        return nil
    }
    /// Stopp eines geteilten Tags als Ort (chdystop → Ortskarte)
    public static func stoppOrt(_ tagRoh: JSONWert?, _ i: Int) -> GeteilterOrt? {
        guard let l = tagRoh?["st"]?.liste, l.indices.contains(i) else { return nil }
        return GeteilterOrt(foundation(l[i]))
    }

    /// Platzhalter im Reisechat abstimmbar (rcSlots): offen an einem Tag oder gewählt und noch nicht erledigt, mit ≥ 2 Alternativen
    public struct PlatzhalterWahl: Sendable, Equatable, Identifiable {
        public let id: String
        public let name: String
        public let tag: String
        public let tagText: String
    }

    public static func abstimmbarePlatzhalter(_ r: Reise) -> [PlatzhalterWahl] {
        var l: [(String, String)] = []
        for t in r.tage {
            for id in r.roh["order"]?[t.schluessel]?.textListe ?? [] where r.orte[id]?.istPlatzhalter == true { l.append((id, t.schluessel)) }
        }
        for (id, o) in r.orte.sorted(by: { $0.key < $1.key }) where o.istPlatzhalter {
            guard let p = o.roh["pick"]?.text, let k = r.tag(von: p), !r.erledigt(p) else { continue }
            l.append((id, k))
        }
        return l.compactMap { id, k in
            guard r.alternativen(id).count >= 2, let o = r.orte[id], let t = r.tage.first(where: { $0.schluessel == k }) else { return nil }
            return PlatzhalterWahl(id: id, name: o.name, tag: k, tagText: tagKurz(t))
        }
    }

    /// „Mo 1.12.“ wie `lbl` der Web-App
    static func tagKurz(_ t: Tag) -> String {
        guard let d = t.datum else { return t.schluessel }
        let wd = ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"][(Tag.utc.component(.weekday, from: d) - 1) % 7]
        let c = Tag.utc.dateComponents([.day, .month], from: d)
        return "\(wd) \(c.day ?? 0).\(c.month ?? 0)."
    }

    /// Abstimmung über die Alternativen (rcSlotPoll, v2): Stimmen = Ort-IDs, höchstens 12 Antworten
    public static func platzhalterUmfrage(_ r: Reise, platzhalter sid: String, reise gid: String, mehrere: Bool) -> [String: Any]? {
        guard let ph = r.orte[sid], ph.istPlatzhalter else { return nil }
        let w = abstimmbarePlatzhalter(r).first { $0.id == sid } ?? PlatzhalterWahl(id: sid, name: ph.name, tag: "", tagText: "")
        let alts = r.alternativen(sid)
        guard alts.count >= 2 else { return nil }
        let o: [[String: Any]] = alts.prefix(12).map { a in
            var x: [String: Any] = ["t": a.name, "pid": a.id]
            if let la = a.breite, let lo = a.laenge {
                x["pl"] = ["n": a.name, "c": a.roh["c"]?.text ?? "", "la": la, "lo": lo, "addr": a.roh["addr"]?.text ?? ""] as [String: Any]
            }
            return x
        }
        let q = w.name + (w.tagText.isEmpty ? "" : " · " + w.tagText) + ": was nehmen wir?"
        return ["q": q, "o": o, "mu": mehrere, "trip": gid, "ph": sid, "v": 2]
    }

    /// Tage einer Reise aus Kopfdaten (für „Tag übernehmen“, ohne die ganze Reise zu laden)
    public static func tage(start: String, ende: String) -> [Tag] {
        guard let a = Tag.datum(start), let b = Tag.datum(ende), a <= b else { return [] }
        var r: [Tag] = []
        var d = a
        while d <= b && r.count < 60 {
            r.append(Tag(schluessel: Tag.schluessel(d), nummer: r.count + 1))
            guard let n = Tag.utc.date(byAdding: .day, value: 1, to: d) else { break }
            d = n
        }
        return r
    }

    /// „Tag übernehmen“ (chDayTake): Stopps eines geteilten Tags in einen eigenen Tag einplanen.
    /// Vorhandener Ort (chMatchCur: kein Unterort, keine Unterkunft, < 120 m, gleicher Namensanfang) wird eingeplant,
    /// schon eingeplante werden übersprungen, neue Orte entstehen mit Hinweis „Aus dem Tag von @Name im Chat“.
    public static func tagUebernehmen(_ tagRoh: JSONWert, in reise: JSONWert, tag: String, von: String, vonName: String,
                                      neueId: () -> String = { ReiseBearbeiten.neueId() })
        -> (aenderungen: [ReiseAenderung], neu: Int, schon: Int) {
        let orte = reise["places"]?.objekt ?? [:]
        var a: [ReiseAenderung] = []
        var neu = 0, schon = 0
        var vergeben = Set<String>()
        for s in tagRoh["st"]?.liste ?? [] {
            let n = s["n"]?.text ?? ""
            guard !n.isEmpty, let la = s["la"]?.zahl, let lo = s["lo"]?.zahl else { continue }
            let kurz = String(n.lowercased().prefix(6))
            let treffer = orte.keys.sorted().first { id in
                guard !vergeben.contains(id), let p = orte[id], p["of"]?.text?.isEmpty ?? true, p["k"]?.text != "hotel",
                      let pla = p["la"]?.zahl, let plo = p["lo"]?.zahl else { return false }
                return String((p["n"]?.text ?? "").lowercased().prefix(6)) == kurz && abstand(la, lo, pla, plo) < 120
            }
            if let id = treffer {
                vergeben.insert(id)
                if ReiseBearbeiten.fehler(.einplanen(ort: id, tag: tag), in: reise) != nil { schon += 1; continue }
                a.append(.einplanen(ort: id, tag: tag))
            } else {
                let id = neueId()
                let c = s["c"]?.text ?? ""
                let e: [String: JSONWert] = ["n": .text(n), "c": .text(c.isEmpty ? "sight" : c), "la": .zahl(la), "lo": .zahl(lo),
                                             "addr": .text(s["addr"]?.text ?? ""), "note": .text("Aus dem Tag von @\(vonName) im Chat"),
                                             "rec": .objekt(["by": .text(von), "name": .text(vonName)])]
                a.append(.ortAnlegen(id: id, eintrag: .objekt(e), tag: tag))
            }
            neu += 1
        }
        return (a, neu, schon)
    }

    /// „Gruppe im Chat schicken“ (`chGrpFrom`): Orte der Gruppe mit Lage, ohne private, ab Mitte nach nächstem Nachbarn, höchstens 25.
    /// Liefert die Nachricht (`day` mit `gn`) und die Zeile für die Chat-Liste („Gruppe · Name“); nil, wenn nichts zu teilen ist.
    public static func gruppeNachricht(_ r: Reise, gruppe gid: String) -> (nachricht: [String: Any], vorschau: String)? {
        guard let gn = r.gruppenName(gid), case .objekt(let o) = r.roh else { return nil }
        let priv = r.roh["privP"]?.objekt ?? [:]
        let ps = r.gruppenOrte(gid).filter { $0.hatLage && !(priv[$0.id]?.istWahr ?? false) }
        guard !ps.isEmpty else { return nil }
        let mitte = Lage(breite: ps.compactMap(\.breite).reduce(0, +) / Double(ps.count),
                         laenge: ps.compactMap(\.laenge).reduce(0, +) / Double(ps.count))
        let ids = ReiseBearbeiten.laufReihenfolge(ps.map(\.id), ab: mitte, o).prefix(25)
        let st: [[String: Any]] = ids.compactMap { id in
            guard let p = r.orte[id], let la = p.breite, let lo = p.laenge else { return nil }
            return ["n": p.name, "c": p.kategorie, "la": la, "lo": lo, "addr": p.adresse ?? ""]
        }
        return (["day": ["gn": gn, "trip": r.name, "st": st] as [String: Any]], "Gruppe · " + gn)
    }

    /// „Gruppe übernehmen“ (`chGrpTake`): vorhandene Orte der Reise bekommen die Gruppe, fehlende kommen in die Wunschliste
    public static func gruppeUebernehmen(_ tagRoh: JSONWert, in reise: JSONWert, von: String, vonName: String,
                                         neueId: () -> String = { ReiseBearbeiten.neueId() },
                                         neueGruppe: String = ReiseBearbeiten.neueId("g"))
        -> (aenderungen: [ReiseAenderung], neu: Int, schon: Int)? {
        let gn = String((tagRoh["gn"]?.text ?? "").prefix(40))
        guard !gn.isEmpty else { return nil }
        let orte = reise["places"]?.objekt ?? [:]
        var a: [ReiseAenderung] = [], ids: [String] = []
        var neu = 0, schon = 0
        for s in tagRoh["st"]?.liste ?? [] {
            let n = s["n"]?.text ?? ""
            guard !n.isEmpty, let la = s["la"]?.zahl, let lo = s["lo"]?.zahl else { continue }
            if let id = passenderOrt(orte, name: n, la, lo) { schon += 1; ids.append(id); continue }
            let id = neueId()
            let c = s["c"]?.text ?? ""
            let e: [String: JSONWert] = ["n": .text(n), "c": .text(c.isEmpty ? "sight" : c), "la": .zahl(la), "lo": .zahl(lo),
                                         "addr": .text(s["addr"]?.text ?? ""), "note": .text("Aus der Gruppe von @\(vonName) im Chat"),
                                         "rec": .objekt(["by": .text(von), "name": .text(vonName)])]
            a.append(.ortAnlegen(id: id, eintrag: .objekt(e), tag: nil))
            ids.append(id); neu += 1
        }
        guard !ids.isEmpty else { return nil }
        a.append(.gruppeZuordnen(orte: ids, name: gn, neueGruppe: neueGruppe))
        return (a, neu, schon)
    }

    /// Gleicher Ort in der Reise (`chMatchCur`): gleiche ersten 6 Buchstaben, weniger als 120 m entfernt, kein Hotel/Unterort
    static func passenderOrt(_ orte: [String: JSONWert], name n: String, _ la: Double, _ lo: Double, ausser: Set<String> = []) -> String? {
        let kurz = String(n.lowercased().prefix(6))
        return orte.keys.sorted().first { id in
            guard !ausser.contains(id), let p = orte[id], p["of"]?.text?.isEmpty ?? true, p["k"]?.text != "hotel",
                  let pla = p["la"]?.zahl, let plo = p["lo"]?.zahl else { return false }
            return String((p["n"]?.text ?? "").lowercased().prefix(6)) == kurz && abstand(la, lo, pla, plo) < 120
        }
    }

    /// Abstand in Metern (Haversine, wie dist() der Web-App)
    static func abstand(_ la1: Double, _ lo1: Double, _ la2: Double, _ lo2: Double) -> Double {
        let r = 6_371_000.0, g = Double.pi / 180
        let a = pow(sin((la2 - la1) * g / 2), 2) + cos(la1 * g) * cos(la2 * g) * pow(sin((lo2 - lo1) * g / 2), 2)
        return 2 * r * asin(min(1, sqrt(a)))
    }

    /// Fotos im Plus-Bereich (`cxPhotos`): neueste zuerst, höchstens 120. Die Kennung trägt die Entstehungszeit
    /// („ph“ + Zeit zur Basis 36). Quelle sind die öffentlichen Reise-Dokumente (json = pubOf, private Fotos/Orte fehlen dort).
    public static func fotoZeit(_ ph: String) -> Int64 {
        let s = ph.dropFirst(2).prefix(8)
        return Int64(s, radix: 36) ?? 0
    }
    public static func neuesteFotos(_ reisen: [(reise: String, fotos: [String])], max: Int = 120) -> [(reise: String, foto: String)] {
        var L: [(reise: String, foto: String, at: Int64)] = []
        var gesehen = Set<String>()
        for r in reisen { for f in r.fotos where gesehen.insert(f).inserted { L.append((r.reise, f, fotoZeit(f))) } }
        return L.sorted { $0.at != $1.at ? $0.at > $1.at : $0.foto > $1.foto }.prefix(max).map { ($0.reise, $0.foto) }
    }
    /// Foto teilen (`cxPhotoObj`): `photo {ph, pid, gid, n, c, trip}` (Vorschaubild `th` setzt die App), nil = Foto in keinem Ort
    public static func foto(_ r: Reise, foto ph: String) -> [String: Any]? {
        guard let e = r.orte.sorted(by: { $0.key < $1.key }).first(where: { r.fotos($0.key).contains(ph) }) else { return nil }
        return ["ph": ph, "pid": e.key, "gid": r.id, "n": e.value.name, "c": e.value.kategorie, "trip": r.name]
    }
    public static func fotoLetzte(_ name: String) -> String { "Foto · " + name }

    /// PDF (`cxDocSend`): nur PDF bis 10 MB, Datei in Storage `chats/{cid}/docs/{id}`, Nachricht `doc {id, n, sz}`
    public static let dokumentMax = 10 * 1024 * 1024
    public static func dokumentId(jetzt: Int64, zufall: String = UUID().uuidString) -> String {
        "d" + String(jetzt, radix: 36) + String(zufall.lowercased().filter { $0.isLetter || $0.isNumber }.prefix(6))
    }
    public static func dokument(id: String, name: String, groesse: Int) -> [String: Any] {
        ["t": "", "doc": ["id": id, "n": String((name.isEmpty ? "Dokument.pdf" : name).prefix(120)), "sz": groesse]]
    }
    public static func dokumentLetzte(_ name: String) -> String { "PDF · " + String((name.isEmpty ? "Dokument.pdf" : name).prefix(120)) }
    /// Prüfung vor dem Hochladen; nil = in Ordnung
    public static func dokumentFehler(name: String, typ: String?, groesse: Int) -> String? {
        if typ != "application/pdf" && !name.lowercased().hasSuffix(".pdf") { return "Nur PDF-Dateien können geschickt werden" }
        if groesse > dokumentMax - 1 { return "Das PDF ist größer als 10 MB" }
        return nil
    }
}

/// Wie eine Reise im Chat geteilt wird (`CXT_OPT` in 08j-chat-plus.js)
public enum ReiseTeilenRolle: String, CaseIterable, Sendable {
    case ansehen = "view", beobachter = "viewer", mitreisend = "member"

    public var titel: String {
        switch self { case .ansehen: "Nur ansehen"; case .beobachter: "Als Beobachter einladen"; case .mitreisend: "Als Mitreisende einladen" }
    }
    public var unterzeile: String {
        switch self {
        case .ansehen: "Titelbild, Daten, Ziele und Tagesplan, ohne Privates"
        case .beobachter: "Sieht die Reise und kann kommentieren"
        case .mitreisend: "Kann die Reise mitplanen"
        }
    }
    /// Was die Person damit sieht und kann (`CXT_INF`): (ja/nein, Text)
    public var info: [(Bool, String)] {
        switch self {
        case .ansehen: [(true, "Titelbild, Zeitraum und Ziele"), (true, "Tagesplan mit den Orten, Stand jetzt"), (false, "Spätere Änderungen an der Reise"),
                        (false, "Fotos, private Orte und Notizen"), (false, "Kommentieren oder mitplanen")]
        case .beobachter: [(true, "Die Reise laufend, mit Tagesplan und Fotos"), (true, "Fotos und Orte kommentieren"), (false, "Routen, Gemerkt und ÖPNV"),
                           (false, "Private Orte, Fotos und Notizen"), (false, "Etwas ändern oder Fotos laden")]
        case .mitreisend: [(true, "Die ganze Reise, auch Routen und Gemerkt"), (true, "Orte, Tage und Fotos ändern, bewerten"), (true, "Reisechat und Beobachter einladen"),
                           (false, "Andere Mitreisende einladen oder entfernen"), (false, "Die Reise löschen")]
        }
    }
}

/// Wer im Chat wie eingeladen werden darf (`cxTripAsk`, `cxRcpts`, `cxTripSend`)
public struct ReiseTeilenRecht: Sendable {
    /// Empfänger mit Adresse; nil, wenn jemand im Chat kein Freund mit E-Mail ist
    public let empfaenger: [(uid: String, mail: String)]?
    public let rollen: ReiseRollen
    public let ich: String

    public init(rollen: ReiseRollen, ich: String, chatMitglieder: [String], freunde: [String], mails: [String: String]) {
        self.rollen = rollen; self.ich = ich
        let us = chatMitglieder.filter { !$0.isEmpty && $0 != ich }
        let out = us.map { u -> (uid: String, mail: String)? in
            guard freunde.contains(u), let m = mails[u], !m.isEmpty else { return nil }
            return (u, ReiseRollen.normal(m))
        }
        empfaenger = us.isEmpty || out.contains(where: { $0 == nil }) ? nil : out.compactMap { $0 }
    }

    public func erlaubt(_ r: ReiseTeilenRolle) -> Bool {
        switch r {
        case .ansehen: true
        case .beobachter: empfaenger != nil && rollen.darfBeobachterEinladen(ich)
        case .mitreisend: empfaenger != nil && rollen.darfVerwalten(ich)
        }
    }

    /// Erklärung unter den Zeilen, wenn etwas gesperrt ist
    public var grund: String? {
        if empfaenger == nil { return "Einladen geht nur, wenn alle in diesem Chat mit dir befreundet sind." }
        if !rollen.darfVerwalten(ich) { return "Als Mitreisende einladen können nur Admins der Reise." }
        return nil
    }

    /// Adressen, die eingeladen werden (wer schon in der Reise ist, nicht)
    public var einzuladen: [String] {
        (empfaenger ?? []).filter { !rollen.mitglieder.contains($0.uid) }.map(\.mail)
    }
}
