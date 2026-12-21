import Foundation

/// Bearbeiten der Reise (iPhone-App, 13.12.2026), Logik wie die Web-App:
/// - Reise: Name, Zeitraum, Nächte je Ziel, Reihenfolge der Ziele (`saveTrip`, `ortInit`/`ortChain`/`ortStep`,
///   `ortMovePlan`/`ortMoveApply` in 17-wunschliste-reise.js; Tagespläne und Unterkünfte wandern mit ihrem Ziel).
/// - Tagesplan: einplanen (`plan`), verschieben (`moveToDay`), Reihenfolge, entfernen (`unplan`), Uhrzeit, Notiz (18-aktionen.js).
/// - Bewerten je Person (`rateSet`, `rateU`/`overU`), Highlight des Tages und Tagebuch (`journal`).
/// - Gesuchten Ort anlegen (`poiAdd` in 14-wege-orte.js).
/// Alles arbeitet auf dem rohen JSON; unbekannte Schlüssel bleiben erhalten.
public enum ReiseBearbeiten {
    typealias O = [String: JSONWert]

    // MARK: Hilfen

    static func ordnung(_ o: O) -> [String: [String]] {
        (o["order"]?.objekt ?? [:]).mapValues(\.textListe)
    }
    static func setzeOrdnung(_ o: inout O, _ k: String, _ ids: [String]) {
        var m = o["order"]?.objekt ?? [:]
        m[k] = .liste(ids.map(JSONWert.text))
        o["order"] = .objekt(m)
    }
    static func ort(_ o: O, _ id: String) -> O? { o["places"]?[id]?.objekt }
    /// Gruppe gleichen Namens (ohne Groß/Klein), wie `groups().filter(n.toLowerCase())` der Web-App
    static func gruppeMitNamen(_ o: O, _ n: String) -> String? {
        let k = n.lowercased()
        return (o["groups"]?.objekt ?? [:]).keys.sorted().first { o["groups"]?[$0]?["n"]?.text?.lowercased() == k }
    }
    /// Hauptort eines weiteren Besuchs (`rootOf`)
    static func wurzel(_ o: O, _ id: String) -> String {
        if let of = ort(o, id)?["of"]?.text, ort(o, of) != nil { return of }
        return id
    }
    static func tagVon(_ o: O, _ id: String) -> String? {
        ordnung(o).filter { $0.value.contains(id) }.keys.sorted().first
    }
    static func istHotelStopp(_ o: O, _ id: String) -> Bool { ort(o, id)?["k"]?.text == "hotel" }
    static func erledigt(_ o: O, _ id: String) -> Bool { o["done"]?[id]?.istWahr ?? false }
    /// Tag mit freiem Start (`hFree`): Liste in `hfree` an diesem Tag
    static func freierTag(_ o: O, _ k: String) -> Bool { o["hfree"]?[k]?.istWahr ?? false }
    /// Einfügestelle wie `insertIdx`: am freien Tag vor das End-Hotel, sonst ans Ende
    static func einfuegeStelle(_ o: O, _ k: String) -> Int {
        let l = ordnung(o)[k] ?? []
        if freierTag(o, k), l.count > 1, let last = l.last, istHotelStopp(o, last), !erledigt(o, last) { return l.count - 1 }
        return l.count
    }
    static func eintragSetzen(_ o: inout O, _ feld: String, _ id: String, _ v: JSONWert?) {
        var m = o[feld]?.objekt ?? [:]
        m[id] = v
        o[feld] = .objekt(m)
    }
    static func gueltig(_ s: String) -> Bool { Tag.datum(s) != nil }
    /// „3.5.“ (`shortD`)
    static func kurz(_ s: String) -> String {
        guard let d = Tag.datum(s) else { return s }
        let t = Tag.utc.dateComponents([.day, .month], from: d)
        return "\(t.day ?? 0).\(t.month ?? 0)."
    }

    /// Neue Orts-ID wie `uid("w")`: Präfix + Zeit (Basis 36) + 4 Zufallszeichen
    public static func neueId(_ praefix: String = "w", jetzt: Date = Date()) -> String {
        let ms = Int64(jetzt.timeIntervalSince1970 * 1000)
        let zeichen = Array("0123456789abcdefghijklmnopqrstuvwxyz")
        let zufall = String((0..<4).map { _ in zeichen[Int.random(in: 0..<36)] })
        return praefix + String(ms, radix: 36) + zufall
    }

    // MARK: Ziele und Nächte (Entwurf wie `tripToDraft`)

    struct Entwurf {
        var start: String
        var ende: String
        var opt: Bool
        var orte: [ZielE]
        var kette: Bool { !opt && Self.ok(start) && Self.ok(ende) && ende >= start && orte.count > 1 }
        var gesamt: Int { max(0, Datum.naechte(start, ende)) }
        var vergeben: Int { orte.reduce(0) { $0 + ($1.nn ?? 0) } }
        static func ok(_ s: String) -> Bool { Tag.datum(s) != nil }
    }
    struct ZielE {
        var roh: O
        var nn: Int?
        var id: String { roh["id"]?.text ?? "" }
        var von: String { get { roh["from"]?.text ?? "" } set { roh["from"] = .text(newValue) } }
        var bis: String { get { roh["to"]?.text ?? "" } set { roh["to"] = .text(newValue) } }
    }

    static func entwurf(_ o: O) -> Entwurf {
        Entwurf(start: o["start"]?.text ?? "", ende: o["end"]?.text ?? "", opt: o["opt"]?.istWahr ?? false,
                orte: (o["orte"]?.liste ?? []).compactMap { $0.objekt.map { ZielE(roh: $0, nn: nil) } })
    }

    /// `ortInit`: Nächte aus den bisherigen Daten ableiten
    static func init_(_ d: inout Entwurf, erzwingen: Bool = false) {
        guard !d.opt, Entwurf.ok(d.start), Entwurf.ok(d.ende), erzwingen || d.kette else { return }
        if d.orte.allSatisfy({ $0.nn != nil }) { return }
        let N = d.gesamt
        if d.orte.allSatisfy({ $0.von.isEmpty && $0.nn == nil }) {
            let k = d.orte.count, q = N / k, r = N - q * k
            for i in d.orte.indices { d.orte[i].nn = q + (i < r ? 1 : 0) }
            kette(&d); return
        }
        d.orte = d.orte.enumerated().sorted { a, b in
            let x = a.element.von.isEmpty ? "~" : a.element.von, y = b.element.von.isEmpty ? "~" : b.element.von
            return x != y ? x < y : a.offset < b.offset
        }.map(\.element)
        var rest = N
        for i in d.orte.indices {
            let z = d.orte[i]
            var n = z.nn ?? (!z.von.isEmpty && !z.bis.isEmpty ? max(0, Datum.naechte(z.von, z.bis))
                             : !z.von.isEmpty ? max(0, Datum.naechte(z.von, d.ende)) : rest)
            n = max(0, min(n, rest))
            d.orte[i].nn = n
            rest -= n
        }
        kette(&d)
    }

    /// `ortChain`: Ziele lückenlos hintereinander, Daten aus den Nächten
    static func kette(_ d: inout Entwurf) {
        guard d.kette else { return }
        var k = d.start, rest = d.gesamt
        for i in d.orte.indices {
            let n = max(0, min(d.orte[i].nn ?? 0, rest))
            d.orte[i].nn = n
            rest -= n
            d.orte[i].von = k
            d.orte[i].bis = Datum.plus(k, n)
            k = d.orte[i].bis
        }
    }

    /// Ergebnis der Planung, wohin Tagespläne wandern (`ortMovePlan`)
    struct Umzug {
        var M: [String: String]
        var zielTage: Set<String>
        var start: String
        var ende: String
        var verloren: [String]
        var hotels: [(id: String, n: String, von: String, bis: String)]
        func bleibt(_ k: String) -> Bool { M[k] == nil && !zielTage.contains(k) && k >= start && k <= ende }
    }

    /// `ortOwn`: Tag → Ziel, in dem man übernachtet; der Abreisetag gehört dem letzten Ziel
    static func eigen(_ orte: [(id: String, von: String, bis: String)], _ start: String, _ ende: String) -> [String: String] {
        var m: [String: String] = [:]
        for z in orte where !z.id.isEmpty && !z.von.isEmpty {
            var k = z.von
            let bis = z.bis.isEmpty ? ende : z.bis
            var n = 0
            while k < bis && k <= ende && n < 400 { if m[k] == nil { m[k] = z.id }; k = Datum.plus(k, 1); n += 1 }
        }
        if let last = orte.last(where: { !$0.id.isEmpty && !$0.von.isEmpty }), m[ende] == nil,
           (last.bis.isEmpty ? ende : last.bis) == ende { m[ende] = last.id }
        return m
    }

    static func umzugPlanen(alt o: O, neu d: Entwurf) -> Umzug? {
        let ts = o["start"]?.text ?? "", te = o["end"]?.text ?? ""
        guard !(o["opt"]?.istWahr ?? false), d.kette else { return nil }
        let alt = (o["orte"]?.liste ?? []).compactMap(\.objekt).map { z in
            (id: z["id"]?.text ?? "", von: (z["from"]?.text).flatMap { $0.isEmpty ? nil : $0 } ?? ts,
             bis: (z["to"]?.text).flatMap { $0.isEmpty ? nil : $0 } ?? te)
        }.sorted { $0.von < $1.von }
        let nw = d.orte.filter { !$0.id.isEmpty }.map { (id: $0.id, von: $0.von, bis: $0.bis) }
        let oE = eigen(alt, ts, te), nE = eigen(nw, d.start, d.ende)
        var byO: [String: (id: String, von: String, bis: String)] = [:], byN = byO
        for z in alt { byO[z.id] = z }
        for z in nw { byN[z.id] = z }
        var M: [String: String] = [:], bewegt = false
        for (k, id) in oE {
            guard let a = byO[id], let b = byN[id] else { continue }
            let nk = Datum.plus(b.von, Datum.naechte(a.von, k))
            if nE[nk] == id { M[k] = nk; if nk != k { bewegt = true } }
        }
        var u = Umzug(M: M, zielTage: Set(M.values), start: d.start, ende: d.ende, verloren: [], hotels: [])
        u.verloren = ordnung(o).filter { !$0.value.isEmpty && M[$0.key] == nil && !u.bleibt($0.key) }.keys.sorted()
        for h in (o["hotels"]?.liste ?? []).compactMap(\.objekt) {
            guard let hv = h["from"]?.text, let hb = h["to"]?.text, !hv.isEmpty, !hb.isEmpty,
                  let id = oE[hv], let a = byO[id], let b = byN[id] else { continue }
            var k = hv, ok = true, n = 0
            while k < hb && n < 400 { if oE[k] != id { ok = false; break }; k = Datum.plus(k, 1); n += 1 }
            guard ok else { continue }
            let s = Datum.naechte(a.von, b.von)
            var f = Datum.plus(hv, s), t = Datum.plus(hb, s)
            if f < b.von { f = b.von }
            if t > b.bis { t = b.bis }
            if t <= f || (f == hv && t == hb) { continue }
            u.hotels.append((h["id"]?.text ?? "", h["n"]?.text ?? "", f, t))
        }
        if !bewegt && u.verloren.isEmpty && u.hotels.isEmpty { return nil }
        return u
    }

    static let tagFelder = ["order", "journal", "hfree", "hsIn", "dg"]

    /// `ortMoveApply`
    static func umziehen(_ o: inout O, _ u: Umzug) {
        for f in tagFelder {
            guard let src = o[f]?.objekt else { continue }
            var out: O = [:]
            let schluessel = src.keys.sorted()
            for k in schluessel {
                if let nk = u.M[k] { out[nk] = src[k] } else if u.bleibt(k) { out[k] = src[k] }
            }
            if f == "journal" {
                // Tagebuchtext nie verlieren: an den letzten Tag davor anhängen, der mitwandert
                for k in schluessel where u.M[k] == nil && !u.bleibt(k) {
                    guard let text = src[k]?["text"]?.text, !text.isEmpty,
                          let vk = u.M.keys.filter({ $0 < k }).sorted().last, let tk = u.M[vk] else { continue }
                    var J = out[tk]?.objekt ?? src[tk]?.objekt ?? [:]
                    let alt = J["text"]?.text ?? ""
                    J["text"] = .text(alt.isEmpty ? text : alt + "\n\n" + text)
                    out[tk] = .objekt(J)
                }
            }
            o[f] = .objekt(out)
        }
        if let via = o["via"]?.objekt {
            var v2: O = [:]
            for (k, v) in via {
                let dk = k.split(separator: "|", maxSplits: 1).first.map(String.init) ?? k
                if let nk = u.M[dk] { v2[nk + k.dropFirst(dk.count)] = v } else if u.bleibt(dk) { v2[k] = v }
            }
            o["via"] = .objekt(v2)
        }
        if !u.hotels.isEmpty, var hs = o["hotels"]?.liste {
            for (i, h) in hs.enumerated() {
                guard var ho = h.objekt, let x = u.hotels.first(where: { $0.id == ho["id"]?.text }) else { continue }
                ho["from"] = .text(x.von); ho["to"] = .text(x.bis)
                hs[i] = .objekt(ho)
            }
            o["hotels"] = .liste(hs)
        }
    }

    /// `plMoveText`: Rückfrage, wenn Pläne wegfallen oder Unterkünfte mitziehen
    static func umzugText(_ u: Umzug) -> String? {
        guard !u.verloren.isEmpty || !u.hotels.isEmpty else { return nil }
        var tx = "Tagespläne wandern mit ihren Zielen."
        if !u.verloren.isEmpty {
            tx += " An " + (u.verloren.count == 1 ? "einem Tag" : "\(u.verloren.count) Tagen") + " ("
                + u.verloren.map(kurz).joined(separator: ", ") + ") fallen Pläne weg – die Orte kommen zurück zu Gemerkt."
        }
        if !u.hotels.isEmpty {
            let eins = u.hotels.count == 1
            tx += " " + (eins ? "Die Unterkunft" : "Die Unterkünfte") + " " + u.hotels.map { "„\($0.n)“" }.joined(separator: ", ")
                + " " + (eins ? "zieht" : "ziehen") + " mit (" + u.hotels.map { "\(kurz($0.von))–\(kurz($0.bis))" }.joined(separator: ", ")
                + "). Deine echte Buchung ändert sich dadurch nicht."
        }
        return tx
    }

    /// Übernehmen wie `saveTrip` (Bearbeiten): Ziele, Zeitraum, Umzug, Unterkünfte begrenzen, Tage außerhalb räumen
    static func uebernehmen(_ o: inout O, _ d: Entwurf) {
        let u = umzugPlanen(alt: o, neu: d)
        o["start"] = .text(d.start)
        o["end"] = .text(d.ende)
        o["orte"] = .liste(d.orte.map { z in
            var r = z.roh
            if !gueltig(r["from"]?.text ?? "") { r["from"] = .text("") }
            if !gueltig(r["to"]?.text ?? "") { r["to"] = .text("") }
            if (r["id"]?.text ?? "").isEmpty { r["id"] = .text(neueId("o")) }
            return .objekt(r)
        })
        if let u { umziehen(&o, u) }
        if var hs = o["hotels"]?.liste {
            for (i, h) in hs.enumerated() {
                guard var ho = h.objekt else { continue }
                if let f = ho["from"]?.text, f < d.start { ho["from"] = .text(d.start) }
                if let t = ho["to"]?.text, t > d.ende { ho["to"] = .text(d.ende) }
                hs[i] = .objekt(ho)
            }
            o["hotels"] = .liste(hs)
        }
        if var ord = o["order"]?.objekt {
            for k in ord.keys where k < d.start || k > d.ende { ord[k] = nil }
            o["order"] = .objekt(ord)
        }
    }
}

// MARK: - Änderungen anwenden

extension ReiseBearbeiten {
    /// Fehlertext, wenn die Änderung so nicht geht (vor dem Speichern zeigen); nil = in Ordnung
    public static func fehler(_ a: ReiseAenderung, in roh: JSONWert) -> String? {
        guard let o = roh.objekt else { return "Reise nicht lesbar." }
        switch a {
        case .name(let n):
            return n.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Bitte gib der Reise einen Namen." : nil
        case .nachtragBearbeiten(let n, _, _, _):
            return Nachtragen.fehler(name: n)
        case .nochmalBesuchen(let id, let k, _):
            let r = wurzel(o, id)
            guard ort(o, r) != nil else { return "Ort nicht gefunden." }
            return besuchtAm(o, r, k) ? "\(ort(o, r)?["n"]?.text ?? "Der Ort") ist am \(kurz(k)) schon eingeplant." : nil
        case .gruppeNeu(_, let n, _), .gruppeBearbeiten(_, let n, _):
            return n.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Gib der Gruppe einen Namen." : nil
        case .gruppenVorschlag(_, let ids, let n, _, _, let annehmen):
            guard annehmen else { return nil }
            if ids.count < 2 { return "Wähle mindestens zwei Orte." }
            return n.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Gib der Gruppe einen Namen." : nil
        case .hotelDanach(let k, _, _):
            return Reise(id: "", roh: roh).unterkunftEnde(k)?.lage == nil ? "Für diesen Tag ist kein Hotel mit Adresse hinterlegt." : nil
        case .tagesGruppe(_, _, let n, _, let ids):
            if ids.count < 2 { return "Wähle mindestens zwei Spots." }
            return n.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "Gib der Gruppe einen Namen." : nil
        case .zeitraum(let s, let e):
            if !gueltig(s) || !gueltig(e) { return "Bitte trage An- und Abreise ein." }
            if e < s { return "Die Abreise liegt vor der Anreise." }
            if Datum.naechte(s, e) > 59 { return "Eine Reise kann höchstens 60 Tage haben." }
            return nil
        case .naechte(let i, let dlt):
            var d = entwurf(o)
            guard d.kette else { return "Nächte verteilen geht erst mit Zeitraum und mindestens zwei Zielen." }
            init_(&d)
            guard d.orte.indices.contains(i) else { return "Ziel nicht gefunden." }
            if dlt > 0 && d.vergeben >= d.gesamt { return "Alle Nächte sind vergeben. Erst bei einem anderen Ziel eine Nacht abziehen." }
            if dlt < 0 && (d.orte[i].nn ?? 0) == 0 { return "Dieses Ziel hat keine Nacht mehr." }
            return nil
        case .stoppAufTag(let id, let k):
            let r = wurzel(o, id)
            guard let von = tagVon(o, id), von != k else { return nil }
            let schonDa = (ordnung(o)[k] ?? []).contains { $0 == r || (ort(o, $0)?["of"]?.text == r && $0 != id) }
            return schonDa ? "\(ort(o, id)?["n"]?.text ?? "Der Ort") ist an diesem Tag schon eingeplant." : nil
        case .einplanen(let id, _):
            return tagVon(o, id) != nil ? "\(ort(o, id)?["n"]?.text ?? "Der Ort") ist schon eingeplant." : nil
        case .zielHinzu(_, _, let n, _, _, let q):
            if n.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return "Bitte wähle ein Reiseziel." }
            if q == .verlaengern, Datum.naechte(o["start"]?.text ?? "", o["end"]?.text ?? "") >= 59 { return "Eine Reise kann höchstens 60 Tage haben." }
            return nil
        case .zielEntfernen(let i):
            return (o["orte"]?.liste ?? []).indices.contains(i) ? nil : "Ziel nicht gefunden."
        case .unterkunftSpeichern(let e):
            return e.fehler
        case .naechteBelegen(_, let b, _, _):
            return naechteBelegenFehler(o, b)
        default:
            return nil
        }
    }

    /// Rückfrage vor dem Speichern (Tagespläne fallen weg / Unterkünfte ziehen mit); nil = ohne Rückfrage
    public static func rueckfrage(_ a: ReiseAenderung, in roh: JSONWert) -> String? {
        guard let o = roh.objekt, let d = neuerEntwurf(a, o) else { return nil }
        return umzugPlanen(alt: o, neu: d).flatMap(umzugText)
    }

    static func neuerEntwurf(_ a: ReiseAenderung, _ o: O) -> Entwurf? {
        var d = entwurf(o)
        switch a {
        case .zeitraum(let s, let e):
            guard gueltig(s), gueltig(e), e >= s else { return nil }
            init_(&d)
            d.start = s; d.ende = e
            if d.orte.count == 1, !d.opt {
                // ein Ziel: gilt für die ganze Reise
                d.orte[0].von = s; d.orte[0].bis = e
            }
            kette(&d)
            d.opt = false
        case .naechte(let i, let dlt):
            guard d.kette else { return nil }
            init_(&d)
            guard d.orte.indices.contains(i) else { return nil }
            if dlt > 0 && d.vergeben >= d.gesamt { return nil }
            d.orte[i].nn = max(0, (d.orte[i].nn ?? 0) + dlt)
            kette(&d)
        case .zielVerschieben(let von, let nach):
            init_(&d)
            guard d.orte.indices.contains(von), d.orte.indices.contains(nach), von != nach else { return nil }
            let z = d.orte.remove(at: von)
            d.orte.insert(z, at: nach)
            kette(&d)
        case .zielHinzu(let i, let id, let name, let la, let lo, let q):
            let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !n.isEmpty else { return nil }
            d.orte = d.orte.filter { !($0.roh["n"]?.text ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
            init_(&d, erzwingen: true)
            var r: O = ["id": .text(id.isEmpty ? neueId("o") : id), "n": .text(String(n.prefix(60))), "from": .text(""), "to": .text("")]
            if let la, let lo { r["la"] = .zahl(la); r["lo"] = .zahl(lo) }
            var z = ZielE(roh: r, nn: nil)
            let mitNaechten = !d.opt && Entwurf.ok(d.start) && Entwurf.ok(d.ende) && d.ende >= d.start && !d.orte.isEmpty
            if mitNaechten {
                switch q {
                case .frei: z.nn = max(0, d.gesamt - d.vergeben)
                case .verlaengern: d.ende = Datum.plus(d.ende, 1); z.nn = 1
                case .abgeben(let g):
                    if d.orte.indices.contains(g), (d.orte[g].nn ?? 0) >= 1 { d.orte[g].nn = (d.orte[g].nn ?? 0) - 1; z.nn = 1 } else { z.nn = 0 }
                case .keine: z.nn = 0
                }
            }
            d.orte.insert(z, at: max(0, min(i, d.orte.count)))
            kette(&d)
        case .zielEntfernen(let i):
            init_(&d)
            guard d.orte.indices.contains(i) else { return nil }
            d.orte.remove(at: i)
            // Verkehrsmittel zum nächsten Ziel gilt nicht mehr (neuer Vorgänger)
            if d.orte.indices.contains(i) { d.orte[i].roh["v"] = nil }
            kette(&d)
        default:
            return nil
        }
        return d
    }

    /// Braucht ein neues Reiseziel eine Rückfrage, woher die Nacht kommt (`plAddOrt`: alle Nächte vergeben)?
    /// `geber` = Ziel, das eine Nacht abgeben kann (Vorgänger, sonst das letzte mit Nächten)
    public static func zielNachtFrage(_ roh: JSONWert, index: Int) -> (frage: Bool, geber: Int?) {
        guard let o = roh.objekt else { return (false, nil) }
        var d = entwurf(o)
        d.orte = d.orte.filter { !($0.roh["n"]?.text ?? "").trimmingCharacters(in: .whitespaces).isEmpty }
        guard !d.opt, Entwurf.ok(d.start), Entwurf.ok(d.ende), d.ende >= d.start, !d.orte.isEmpty else { return (false, nil) }
        init_(&d, erzwingen: true)
        if d.gesamt - d.vergeben > 0 { return (false, nil) }
        let at = max(0, min(index, d.orte.count))
        if at > 0, (d.orte[at - 1].nn ?? 0) >= 1 { return (true, at - 1) }
        return (true, d.orte.indices.last(where: { (d.orte[$0].nn ?? 0) >= 1 }))
    }

    static func anwenden(_ a: ReiseAenderung, _ o: inout O, jetzt: Double) {
        if fehler(a, in: .objekt(o)) != nil { return }
        switch a {
        case .name(let n):
            o["name"] = .text(String(n.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60)))
        case .zeitraum, .naechte, .zielVerschieben, .zielHinzu, .zielEntfernen:
            guard let d = neuerEntwurf(a, o) else { return }
            if case .zeitraum = a { o["opt"] = nil }
            uebernehmen(&o, d)

        case .einplanen(let id, let k):
            guard var p = ort(o, id) else { return }
            p["park"] = nil
            eintragSetzen(&o, "places", id, .objekt(p))
            var l = ordnung(o)[k] ?? []
            l.insert(id, at: min(einfuegeStelle(o, k), l.count))
            setzeOrdnung(&o, k, l)
        case .stoppAufTag(let id, let k):
            guard let von = tagVon(o, id), von != k else { return }
            setzeOrdnung(&o, von, (ordnung(o)[von] ?? []).filter { $0 != id })
            var l = ordnung(o)[k] ?? []
            l.insert(id, at: min(einfuegeStelle(o, k), l.count))
            setzeOrdnung(&o, k, l)
        case .reihenfolge(let k, let ids):
            let alt = ordnung(o)[k] ?? []
            // nur umsortieren: gleiche Menge, sonst nichts ändern
            guard Set(alt) == Set(ids), alt.count == ids.count else { return }
            setzeOrdnung(&o, k, ids)
        case .stoppEntfernen(let id):
            guard let k = tagVon(o, id) else { return }
            setzeOrdnung(&o, k, (ordnung(o)[k] ?? []).filter { $0 != id })
            eintragSetzen(&o, "done", id, nil)
            if ort(o, id)?["of"]?.text != nil {
                // weiterer Besuch: Kopie ganz entfernen
                eintragSetzen(&o, "places", id, nil)
                for f in ["times", "rating", "notes", "photos", "legMode", "legAlt", "legOpt", "legLine"] where o[f]?.objekt != nil {
                    eintragSetzen(&o, f, id, nil)
                }
            }
        case .uhrzeit(let id, let z):
            let t = (z ?? "").trimmingCharacters(in: .whitespaces)
            eintragSetzen(&o, "times", id, t.isEmpty ? nil : .text(t))
        case .notiz(let id, let n):
            let t = (n ?? "")
            eintragSetzen(&o, "notes", id, t.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : .text(String(t.prefix(5000))))
        case .bewertung(let id, let uid, let stufe):
            var M = o["rateU"]?.objekt ?? [:], u = M[uid]?.objekt ?? [:]
            u[wurzel(o, id)] = .zahl(Double(stufe))
            M[uid] = .objekt(u); o["rateU"] = .objekt(M)
        case .overrated(let id, let uid, let an):
            var M = o["overU"]?.objekt ?? [:], u = M[uid]?.objekt ?? [:]
            u[wurzel(o, id)] = .zahl(an ? 1 : 0)
            M[uid] = .objekt(u); o["overU"] = .objekt(M)
        case .tagesHighlight(let k, let name):
            var J = o["journal"]?[k]?.objekt ?? [:]
            J["hl"] = .text(J["hl"]?.text == name ? "" : name)
            J["at"] = .zahl(jetzt.rounded(.down))
            eintragSetzen(&o, "journal", k, .objekt(J))
        case .tagebuch(let k, let text):
            var J = o["journal"]?[k]?.objekt ?? [:]
            J["text"] = .text(text)
            J["at"] = .zahl(jetzt.rounded(.down))
            eintragSetzen(&o, "journal", k, .objekt(J))
        case .ortAnlegen(let id, let eintrag, let tag):
            guard ort(o, id) == nil else { return }
            var p = eintrag.objekt ?? [:]
            p["id"] = .text(id)
            if p["list"] == nil { p["list"] = o["lists"]?.liste?.first?["id"] ?? .null }
            if p["note"] == nil { p["note"] = .text("") }
            if let n = p["n"]?.text { p["n"] = .text(String(n.prefix(80))) }
            if let a = p["addr"]?.text { p["addr"] = .text(String(a.prefix(120))) }
            eintragSetzen(&o, "places", id, .objekt(p))
            if let k = tag {
                var l = ordnung(o)[k] ?? []
                l.insert(id, at: min(einfuegeStelle(o, k), l.count))
                setzeOrdnung(&o, k, l)
            }
        case .platzhalterWaehlen(let sid, let aid, let neu):
            if let pick = ort(o, sid)?["pick"]?.text, tagVon(o, sid) == nil, tagVon(o, pick) != nil { platzhalterZurueck(&o, pick) }
            platzhalterWaehlen(&o, sid, aid, neu)
        case .platzhalterZurueck(let pid):
            platzhalterZurueck(&o, pid)
        case .platzhalterNeu(let sid, let k, let st, let n, let tm, let alts):
            platzhalterNeu(&o, sid, k, st, n, tm, alts)
        case .platzhalterAlternative(let sid, let pid):
            platzhalterAlternative(&o, sid, pid)
        case .platzhalterAbstimmung(let sid, let c, let m, let at):
            guard var sl = ort(o, sid), sl["k"]?.text == "slot" else { return }
            sl["vote"] = .objekt(["m": .text(m), "c": .text(c), "at": .zahl(Double(at))])
            sl["vmu"] = nil
            eintragSetzen(&o, "places", sid, .objekt(sl))
        case .gruppeZuordnen(let ids, let name, let neu):
            let n = String(name.prefix(40))
            guard !n.isEmpty else { return }
            let gid = gruppeMitNamen(o, n) ?? neu
            if gruppeMitNamen(o, n) == nil { eintragSetzen(&o, "groups", gid, .objekt(["n": .text(n)])) }
            for id in ids {
                guard var p = ort(o, id) else { continue }
                var g: [String] = p["g"]?.liste?.compactMap(\.text) ?? (p["g"]?.text.map { [$0] } ?? [])
                guard !g.contains(gid) else { continue }
                g.append(gid)
                p["g"] = g.count == 1 ? .text(g[0]) : .liste(g.map { .text($0) })
                eintragSetzen(&o, "places", id, .objekt(p))
            }
        case .platzhalterLoeschen(let sid):
            guard ort(o, sid)?["k"]?.text == "slot" else { return }
            if let k = tagVon(o, sid) { setzeOrdnung(&o, k, (ordnung(o)[k] ?? []).filter { $0 != sid }) }
            eintragSetzen(&o, "places", sid, nil)
            if o["times"]?.objekt != nil { eintragSetzen(&o, "times", sid, nil) }
        case .statusUmschalten(let heute):
            let warFertig = istAbgeschlossen(o, heute: heute)
            o["fin"] = nil; o["reo"] = nil
            if !warFertig { o["fin"] = .zahl(1) } else if istAbgeschlossen(o, heute: heute) { o["reo"] = .zahl(1) }
        case .beobachterSicht(let k, let w):
            guard ["plan", "akt", "ort", "sum"].contains(k) else { return }
            if k == "plan", !["done", "today", "all"].contains(w.text ?? "") { return }
            var v = o["obsV"]?.objekt ?? [:]
            v[k] = w
            o["obsV"] = .objekt(v)
        case .freigabe(let v, let uid):
            Nachtragen.freigeben(&o, wert: v, uid: uid)
        case .nachtragBearbeiten(let n, let ziele, let ids, let hand):
            let neu = Nachtragen.reise(id: "", name: n, ziele: ziele, handZeit: hand, zielIds: ids)
            o["name"] = neu["name"]
            let alt = Dictionary((o["orte"]?.liste ?? []).compactMap { w -> (String, [String: JSONWert])? in
                guard let x = w.objekt, let id = x["id"]?.text else { return nil }
                return (id, x)
            }, uniquingKeysWith: { a, _ in a })
            o["orte"] = .liste((neu["orte"]?.liste ?? []).map { w in
                guard var x = w.objekt, let id = x["id"]?.text, let a = alt[id] else { return w }
                // wie `rnpEdit`: vorhandenes Ziel behält ty/cc/land und alles Weitere, Name/Lage/Zeit kommen neu
                var m = a
                for k in ["n", "la", "lo", "pz", "from", "to"] { m[k] = x[k] }
                x = m
                return .objekt(x)
            })
            o["pz"] = neu["pz"]
            o["start"] = neu["start"] ?? .text(""); o["end"] = neu["end"] ?? .text("")
        case .nachtragZeit(let z):
            if let z, z.gesetzt { o["pz"] = z.json } else { o["pz"] = nil }
            if let a = z?.von, let b = z?.bis, gueltig(a), gueltig(b), b >= a, Datum.naechte(a, b) <= 59 {
                o["start"] = .text(a); o["end"] = .text(b)
            } else {
                o["start"] = .text(""); o["end"] = .text("")
            }
        case .tagesReihenfolge(let k, let vis, let sid, let eid):
            tagesReihenfolge(&o, k, vis, sid, eid)
        case .imHotelStarten(let k, let an):
            eintragSetzen(&o, "hsIn", k, an ? .zahl(1) : nil)
        case .unterkunftSpeichern(let e):
            unterkunftSpeichern(&o, e)
        case .unterkunftEntfernen(let id, let neu):
            unterkunftEntfernen(&o, id, neu)
        case .naechteBelegen(let naechte, let b, let ziel, let stamm):
            naechteBelegen(&o, naechte, b, ziel, stamm)
        case .flugSpeichern(let f, let bk):
            flugSpeichern(&o, f, bk)
        case .flugLoeschen(let id):
            flugLoeschen(&o, id)
        case .loeschen:
            if !(o["arch"]?.istWahr ?? false) { o["arch"] = .zahl(jetzt.rounded()) }
        case .wiederherstellen:
            o["arch"] = nil
        case .tagesGruppe(let k, let g, let n, let neu, let ids):
            tagesGruppeSpeichern(&o, k, g, n, neu, ids)
        case .tagesGruppeAufloesen(let k, let g):
            tagesGruppeAufloesen(&o, k, g)
        case .nochmalBesuchen(let id, let k, let neu):
            nochmalBesuchen(&o, id, k, neu)
        case .hotelDanach(let k, let nach, let neu):
            hotelZwischenstopp(&o, k, nach, neu)
        case .unterkunftVormerken(let id):
            unterkunftVormerken(&o, id)
        case .gruppenVorschlag(let key, let ids, let n, let art, let neu, let annehmen):
            gruppenVorschlag(&o, key, ids, n, art, neu, annehmen)
        case .gruppeNeu(let id, let n, let art):
            gruppeNeu(&o, id, n, art)
        case .gruppeBearbeiten(let g, let n, let art):
            gruppeBearbeiten(&o, g, n, art)
        case .gruppeLoeschen(let g):
            gruppeLoeschen(&o, g)
        case .ortGruppe(let id, let g, let an):
            let r = wurzel(o, id)
            if g.isEmpty {
                guard var p = ort(o, r) else { return }
                p["g"] = nil
                eintragSetzen(&o, "places", r, .objekt(p))
            } else {
                gruppeSetzen(&o, r, g, an)
            }
        case .terminOffen:
            o["opt"] = .wahr(true)
            for k in ["start", "end", "arr", "dep"] { o[k] = .text("") }
            if let l = o["orte"]?.liste {
                o["orte"] = .liste(l.map { z in
                    guard var w = z.objekt else { return z }
                    w["from"] = .text(""); w["to"] = .text(""); w["nn"] = nil
                    return .objekt(w)
                })
            }
            o["order"] = .objekt([:])
        case .gruppeAufTag(let gid, let k, let ids, let neu):
            gruppeAufTag(&o, gid, k, ids, neu)
        case .titelbild(let f, let b):
            let col = o["cover"]?["col"]
            if let f, !f.isEmpty {
                o["cover"] = .objekt(["ph": .text(f)])
            } else if b {
                var c: O = ["txt": .zahl(1)]
                if let col { c["col"] = col }
                o["cover"] = .objekt(c)
            } else {
                o["cover"] = nil
            }
        case .titelWahl(let w):
            o["cover"] = w.cover
        case .ortUmbenennen(let id, let n):
            let nn = String(n.trimmingCharacters(in: .whitespacesAndNewlines).prefix(80))
            guard !nn.isEmpty, kannUmbenennen(o, id), var p = ort(o, id) else { return }
            p["n"] = .text(nn)
            eintragSetzen(&o, "places", id, .objekt(p))
        case .ortVerschieben(let id, let la, let lo):
            let r = wurzel(o, id)
            guard kannVerschieben(o, r), la.isFinite, lo.isFinite, abs(la) <= 90, abs(lo) <= 180 else { return }
            let nla = (la * 1e6).rounded() / 1e6, nlo = (lo * 1e6).rounded() / 1e6
            for (k, v) in o["places"]?.objekt ?? [:] where k == r || v["of"]?.text == r {
                guard var p = v.objekt else { continue }
                p["la"] = .zahl(nla)
                p["lo"] = .zahl(nlo)
                eintragSetzen(&o, "places", k, .objekt(p))
            }
        case .erledigt, .wegart, .wegpunkte, .wegOptionen, .zielVerkehr, .anAbreiseVerkehr, .gemerkt:
            return
        }
    }

    /// `canMove`: eigener Ort, Fotospot oder Standort mit Lage (nicht gesuchte Orte)
    static func kannVerschieben(_ o: O, _ id: String) -> Bool {
        guard let p = ort(o, id), p["la"]?.zahl != nil, p["lo"]?.zahl != nil else { return false }
        return (p["own"]?.istWahr ?? false) || ["photo", "spot"].contains(p["k"]?.text ?? "")
    }

    /// `tripStatus(t) === "done"`
    public static func istAbgeschlossen(_ o: [String: JSONWert], heute: String) -> Bool {
        if o["fin"]?.istWahr ?? false { return true }
        if o["opt"]?.istWahr ?? false { return false }
        guard let s = o["start"]?.text, let e = o["end"]?.text, gueltig(s), gueltig(e) else { return false }
        return e < heute && !(o["reo"]?.istWahr ?? false)
    }

    /// `slotPick`
    static func platzhalterWaehlen(_ o: inout O, _ sid: String, _ aid: String, _ neu: String) {
        let r = wurzel(o, aid)
        guard var s = ort(o, sid), s["k"]?.text == "slot", let k = tagVon(o, sid), var q = ort(o, r) else { return }
        var use = r
        if tagVon(o, r) != nil {
            // steht schon an einem Tag: weiterer Besuch
            use = neu
            var c: O = ["id": .text(use), "of": .text(r)]
            for f in ["n", "c", "addr", "la", "lo", "note", "list", "g", "web", "tel"] { if let v = q[f] { c[f] = v } }
            eintragSetzen(&o, "places", use, .objekt(c))
        }
        q["park"] = nil
        eintragSetzen(&o, "places", r, .objekt(use == r ? q.merging(["phx": .text(sid)]) { $1 } : q))
        var alt = s["alt"]?.liste ?? []
        if !alt.contains(.text(r)) { alt.append(.text(r)) }
        s["alt"] = .liste(alt)
        s["pick"] = .text(use)
        eintragSetzen(&o, "places", sid, .objekt(s))
        var l = ordnung(o)[k] ?? []
        if let i = l.firstIndex(of: sid) { l[i] = use }
        setzeOrdnung(&o, k, l)
        if let t = o["times"]?[sid] { eintragSetzen(&o, "times", use, t); eintragSetzen(&o, "times", sid, nil) }
        if use != r, var c = ort(o, use) { c["phx"] = .text(sid); eintragSetzen(&o, "places", use, .objekt(c)) }
    }

    /// Start-Unterkunft ohne Rücksicht auf `hfree` (`hStartOf`)
    static func startUnterkunft(_ o: O, _ k: String) -> Hotel? {
        let r = Reise(id: "", roh: .objekt(o))
        if let v = r.unterkunftVornacht(k) { return v }
        return r.startImHotel(k) ? r.unterkunftEnde(k) : nil
    }

    /// `applyOrderH`
    static func tagesReihenfolge(_ o: inout O, _ k: String, _ vis: [String], _ sid: String, _ eid: String) {
        let alt = ordnung(o)[k] ?? []
        let plain = vis.filter { !$0.hasPrefix("@") }
        guard Set(plain) == Set(alt), plain.count == alt.count else { return }
        let r = Reise(id: "", roh: .objekt(o))
        let s0 = vis.firstIndex(of: "@hs") ?? -1, e0 = vis.firstIndex(of: "@he") ?? -1
        guard let h = r.tagesEnde(k), !freierTag(o, k), !(s0 < 1 && (e0 < 0 || e0 == vis.count - 1)) else {
            setzeOrdnung(&o, k, plain)
            unterkunftAufraeumen(&o, k)
            return
        }
        let hs = r.tagesStart(k)
        func neu(_ x: Hotel, _ id: String) -> String {
            var p: O = ["id": .text(id), "of": .text(x.id), "k": .text("hotel"), "n": .text(x.name), "c": .text("hotel"),
                        "addr": .text(x.adresse ?? "")]
            if let l = x.lage { p["la"] = .zahl(l.breite); p["lo"] = .zahl(l.laenge) }
            eintragSetzen(&o, "places", id, .objekt(p))
            return id
        }
        var out: [String] = []
        for x in vis {
            if x == "@hs", let hs { out.append(neu(hs, sid)) }
            else if x == "@he" { out.append(neu(h, eid)) }
            else if !x.hasPrefix("@") { out.append(x) }
        }
        if s0 < 0, let hs { out.insert(neu(hs, sid), at: 0) }
        if e0 < 0 { out.append(neu(h, eid)) }
        setzeOrdnung(&o, k, out)
        eintragSetzen(&o, "hfree", k, .zahl(1))
    }

    /// `hFreeTidy`: Unterkunft wieder vorn und hinten (offen) → zurück zur Vorlage
    static func unterkunftAufraeumen(_ o: inout O, _ k: String) {
        guard freierTag(o, k) else { return }
        let l = ordnung(o)[k] ?? []
        func weg(_ x: String) {
            for f in ["done", "times", "notes", "photos", "privP"] where o[f]?.objekt != nil { eintragSetzen(&o, f, x, nil) }
            eintragSetzen(&o, "places", x, nil)
        }
        if startUnterkunft(o, k) == nil {
            guard let b = l.last, istHotelStopp(o, b), !erledigt(o, b), !l.dropLast().contains(where: { istHotelStopp(o, $0) }) else { return }
            weg(b)
            setzeOrdnung(&o, k, Array(l.dropLast()))
        } else {
            guard l.count >= 2, let a = l.first, let b = l.last, istHotelStopp(o, a), istHotelStopp(o, b), !erledigt(o, a), !erledigt(o, b),
                  !l.dropFirst().dropLast().contains(where: { istHotelStopp(o, $0) }) else { return }
            weg(a); weg(b)
            setzeOrdnung(&o, k, Array(l.dropFirst().dropLast()))
        }
        eintragSetzen(&o, "hfree", k, nil)
    }

    /// `canRename`: nur eigene Orte (gesetzt, Foto-Ort, Spot, Platzhalter), nicht gesuchte
    static func kannUmbenennen(_ o: O, _ id: String) -> Bool {
        guard let p = ort(o, id) else { return false }
        let r = p["of"]?.text.flatMap { ort(o, $0) } ?? p
        return (r["own"]?.istWahr ?? false) || ["photo", "spot", "slot"].contains(r["k"]?.text ?? "")
    }

    /// `slotNew`: eigener Name behält das Symbol der gewählten Vorlage
    static func platzhalterNeu(_ o: inout O, _ sid: String, _ k: String, _ st: String, _ n: String, _ tm: String?, _ alts: [String]) {
        guard gueltig(k), let a = o["start"]?.text, let e = o["end"]?.text, k >= a, k <= e, ort(o, sid) == nil else { return }
        let v = PlatzhalterVorlage.zu(st)
        let name = n.trimmingCharacters(in: .whitespacesAndNewlines)
        var s: O = ["id": .text(sid), "k": .text("slot"),
                    "n": .text(String((name.isEmpty ? v?.name ?? "Platzhalter" : name).prefix(60))),
                    "st": .text(v?.id ?? ""), "c": .text(v?.kategorie ?? "sight")]
        var gesehen = Set<String>()
        s["alt"] = .liste(alts.map { wurzel(o, $0) }.filter { ort(o, $0) != nil && ort(o, $0)?["k"]?.text != "slot" && gesehen.insert($0).inserted }.map(JSONWert.text))
        let at = einfuegeStelle(o, k)
        eintragSetzen(&o, "places", sid, .objekt(s))
        var l = ordnung(o)[k] ?? []
        l.insert(sid, at: min(at, l.count))
        setzeOrdnung(&o, k, l)
        if let tm, !tm.isEmpty { eintragSetzen(&o, "times", sid, .text(tm)) }
    }

    /// `slotToggleAlt`
    static func platzhalterAlternative(_ o: inout O, _ sid: String, _ pid: String) {
        let r = wurzel(o, pid)
        guard var s = ort(o, sid), s["k"]?.text == "slot", let q = ort(o, r), q["k"]?.text != "slot" else { return }
        var alt = (s["alt"]?.textListe ?? []).filter { ort(o, $0) != nil }
        if let i = alt.firstIndex(of: r) { alt.remove(at: i) } else { alt.append(r) }
        s["alt"] = .liste(alt.map(JSONWert.text))
        eintragSetzen(&o, "places", sid, .objekt(s))
    }

    /// `slotBack`
    static func platzhalterZurueck(_ o: inout O, _ pid: String) {
        guard var p = ort(o, pid), let sid = p["phx"]?.text, var s = ort(o, sid), s["k"]?.text == "slot",
              s["pick"]?.text == pid, let k = tagVon(o, pid) else { return }
        var l = ordnung(o)[k] ?? []
        if let i = l.firstIndex(of: pid) { l[i] = sid }
        setzeOrdnung(&o, k, l)
        s["pick"] = nil
        eintragSetzen(&o, "places", sid, .objekt(s))
        if let t = o["times"]?[pid] { eintragSetzen(&o, "times", sid, t); eintragSetzen(&o, "times", pid, nil) }
        if p["of"]?.text != nil {
            eintragSetzen(&o, "places", pid, nil)
            for f in ["rating", "notes", "photos", "legMode", "legAlt", "legOpt", "legLine"] where o[f]?.objekt != nil { eintragSetzen(&o, f, pid, nil) }
        } else {
            p["phx"] = nil
            eintragSetzen(&o, "places", pid, .objekt(p))
        }
    }
}

// MARK: - Lesen: Bewertung je Person

public extension Reise {
    /// Bewertung einer Person an einem Ort (`rpGet`): eigene Stufe in `rateU`, sonst die alte gemeinsame (`rating`),
    /// wenn sie dieser Person gehört (Veröffentlicher in `pubP`, sonst Besitzer). 0 = keine.
    func bewertung(_ ortId: String, von uid: String, besitzer: String) -> Int {
        Int(bewertungsWert(ortId, uid: uid, besitzer: besitzer, neu: "rateU", alt: "rating"))
    }
    func overrated(_ ortId: String, von uid: String, besitzer: String) -> Bool {
        bewertungsWert(ortId, uid: uid, besitzer: besitzer, neu: "overU", alt: "overrated") != 0
    }
    private func bewertungsWert(_ id: String, uid: String, besitzer: String, neu: String, alt: String) -> Double {
        guard let o = roh.objekt else { return 0 }
        let ro = ReiseBearbeiten.wurzel(o, id)
        if let v = roh[neu]?[uid]?[ro] { return v.zahl ?? (v.istWahr ? 1 : 0) }
        let a = roh[alt]?[ro] ?? roh[alt]?[id]
        let w = a?.zahl ?? ((a?.istWahr ?? false) ? 1 : 0)
        guard w != 0 else { return 0 }
        let pb = roh["pubP"]?[ro]?.text ?? besitzer
        return pb == uid ? w : 0
    }
    /// Highlight des Tages (Name des Orts in `journal[Tag].hl`)
    func tagesHighlight(_ tag: String) -> String? {
        roh["journal"]?[tag]?["hl"]?.text.flatMap { $0.isEmpty ? nil : $0 }
    }
    /// Nächte je Ziel wie im Planer (`ortInit` ohne Speichern), Reihenfolge wie `orte`
    var naechteJeZiel: [Int?] {
        guard let o = roh.objekt else { return [] }
        var d = ReiseBearbeiten.entwurf(o)
        let ids = d.orte.map(\.id)
        ReiseBearbeiten.init_(&d)
        guard d.kette else { return ids.map { _ in nil } }
        return ids.map { id in d.orte.first { $0.id == id }?.nn }
    }
}

public extension Reise {
    /// Darf der Ort umbenannt werden (`canRename`)? Nur selbst gesetzte, keine gesuchten
    func kannUmbenennen(_ ortId: String) -> Bool { ReiseBearbeiten.kannUmbenennen(roh.objekt ?? [:], ortId) }
    /// Auf der Karte verschiebbar (`canMove`, gilt für den ursprünglichen Ort weiterer Besuche)
    func kannVerschieben(_ ortId: String) -> Bool {
        let o = roh.objekt ?? [:]
        return ReiseBearbeiten.kannVerschieben(o, ReiseBearbeiten.wurzel(o, ortId))
    }
    /// Gelöscht (Papierkorb, `arch`)
    var geloescht: Bool { roh["arch"]?.istWahr ?? false }
}

public extension Reise {
    /// Alle Fotos der Reise in Tagesreihenfolge (`tripPhotos`)
    var alleFotoIds: [String] { ReiseRueckblick.alleFotos(self) }
    /// Titelbild wie `tripCover`: Buchstaben = keins, gewähltes Foto (wenn noch da), sonst das neueste, ohne Foto das passende Motiv
    /// Anzeige-Kennung: Foto-ID, „mo:<motiv>“ oder „st:trips/…/titel/…“ (FotoLader kennt alle drei)
    var titelbildAnzeige: String? { Titelmotive.anzeige(cover: roh["cover"], fotos: alleFotoIds, reise: id, motiv: titelMotivAuto) }
    /// Motiv ohne Foto und ohne eigene Wahl (`tmoAuto`); Ziele der Wunschliste behalten ihre Buchstaben
    var titelMotivAuto: String? {
        (roh["ziel"]?.istWahr ?? false) ? nil : Titelmotive.automatisch(name: name, ziele: planZiele.map { $0.roh["n"]?.text ?? "" })
    }
    /// Titelbild-Art für die Auswahl: "photo", "motif", "library", "letters" oder "auto"
    var titelbildArt: String { Titelmotive.art(cover: roh["cover"]) }
    /// Aktuelle Wahl für das Titelbild-Blatt
    var titelWahl: TitelWahl { TitelWahl(cover: roh["cover"]) }
}
