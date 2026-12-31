import Foundation

/// Sichtbarkeit eines Orts und seiner Inhalte wie die Web-App (04-konto-freunde.js `visOf4`, `setVis`, `pubPrompt`,
/// `itemVis`, `phShareTo`; 06-kommentare-entdecken.js `cmCol`, `pubCmSync`, `recCollect`, `pubDoc`, `geohash`).
///
/// Vier Stufen je Ort (mit allen Besuchen, `of`): Privat (nur Mitreisende, `privP`) · Reise (Standard) ·
/// Freunde (`pubP[ort] = uid`, wird Freunden vorgeschlagen) · Alle (`pubP` + `pubA`, öffentlich in Entdecken).
/// Freunde/Alle gehen erst nach dem Besuch und sind ein bewusster Schritt mit Auswahl der Fotos und der Notiz (`pubItem`).
/// Fotos und Notizen sind nie sichtbarer als ihr Ort.
public enum Sichtbarkeit {
    public enum Stufe: String, Sendable, CaseIterable, Identifiable {
        case privat = "priv", reise = "trip", freunde = "pub", alle = "all"
        public var id: String { rawValue }
        public var rang: Int {
            switch self { case .privat: 0; case .reise: 1; case .freunde: 2; case .alle: 3 }
        }
        public var name: String {
            switch self { case .privat: "Privat"; case .reise: "Reise"; case .freunde: "Freunde"; case .alle: "Alle" }
        }
        /// Unterzeile wie im Web-Menü „Ort sichtbar für“
        public var unterzeile: String {
            switch self {
            case .privat: "nur Mitreisende"
            case .reise: "Mitreisende + Beobachter"
            case .freunde: "+ Freunde, als Vorschlag"
            case .alle: "+ alle Nutzer, öffentlich"
            }
        }
        /// SF Symbol (Web: lock, trip, friends, globe)
        public var symbol: String {
            switch self { case .privat: "lock"; case .reise: "suitcase"; case .freunde: "person.2"; case .alle: "globe" }
        }
    }

    // MARK: Orte

    static func orte(_ roh: JSONWert) -> [String: JSONWert] { roh["places"]?.objekt ?? [:] }
    static func merker(_ roh: JSONWert, _ k: String) -> [String: JSONWert] { roh[k]?.objekt ?? [:] }

    /// Hauptort eines Besuchs (`rootOf`)
    public static func wurzel(_ roh: JSONWert, _ id: String) -> String {
        let o = orte(roh)
        if let of = o[id]?["of"]?.text, !of.isEmpty, o[of] != nil { return of }
        return id
    }

    /// Ort mit allen Besuchen (`visitIds`), Hauptort zuerst
    public static func besuche(_ roh: JSONWert, _ id: String) -> [String] {
        let r = wurzel(roh, id)
        let weitere = orte(roh).filter { $0.value["of"]?.text == r }.map(\.key).sorted()
        return [r] + weitere
    }

    public static func istPrivat(_ roh: JSONWert, ort: String) -> Bool {
        let p = merker(roh, "privP")
        return (p[ort]?.istWahr ?? false) || (p[wurzel(roh, ort)]?.istWahr ?? false)
    }

    /// Orte für einen Link, den jeder öffnen kann: private bleiben draußen (Web `lkShare`, 31.12.2026)
    public static func fuerLink(_ orte: [Ort], _ roh: JSONWert) -> [Ort] { orte.filter { !istPrivat(roh, ort: $0.id) } }

    public static func stufe(_ roh: JSONWert, ort: String) -> Stufe {
        if istPrivat(roh, ort: ort) { return .privat }
        let r = wurzel(roh, ort)
        guard merker(roh, "pubP")[r]?.istWahr ?? false else { return .reise }
        return (merker(roh, "pubA")[r]?.istWahr ?? false) ? .alle : .freunde
    }

    /// Wer hat veröffentlicht? (`pubP[ort]` = uid; alt: 1 = Besitzer der Reise)
    public static func veroeffentlicher(_ roh: JSONWert, ort: String) -> String? {
        merker(roh, "pubP")[wurzel(roh, ort)]?.text
    }

    /// Schon besucht (irgendein Besuch abgehakt) – Voraussetzung fürs Veröffentlichen
    public static func besucht(_ roh: JSONWert, ort: String) -> Bool {
        let d = merker(roh, "done")
        return besuche(roh, ort).contains { d[$0]?.istWahr ?? false }
    }

    /// Fotos aller Besuche (`photosAll`), ohne doppelte
    public static func fotosAlle(_ roh: JSONWert, ort: String) -> [String] {
        let ph = merker(roh, "photos")
        var r: [String] = []
        for k in besuche(roh, ort) { for f in ph[k]?.textListe ?? [] where !r.contains(f) { r.append(f) } }
        return r
    }

    /// eine Notiz je Ort (`noteOf`)
    public static func notiz(_ roh: JSONWert, ort: String) -> String {
        let n = merker(roh, "notes")
        return n[wurzel(roh, ort)]?.text ?? n[ort]?.text ?? ""
    }

    // MARK: Ändern

    /// Was vor dem Umstellen nötig ist (Texte wie in der Web-App)
    public enum Nachfrage: Sendable, Equatable {
        case keine
        /// Freunde/Alle erst nach dem Besuch
        case nichtBesucht
        case bestaetigen(titel: String, text: String, knopf: String)
        /// Auswahl der Fotos/Notiz/Kommentare (`pubPrompt`), `alle` = öffentlich teilen
        case auswaehlen(alle: Bool)
    }

    public static func nachfrage(_ roh: JSONWert, ort: String, neu: Stufe) -> Nachfrage {
        let alt = stufe(roh, ort: ort)
        if neu == alt { return .keine }
        if neu == .freunde || neu == .alle {
            if !besucht(roh, ort: ort) { return .nichtBesucht }
            if neu == .alle && alt == .freunde {
                return .bestaetigen(titel: "Öffentlich zeigen?", text: "Alle Nutzer der App sehen den Ort dann mit deiner Bewertung und den für Freunde freigegebenen Notizen und Fotos. Du kannst das jederzeit zurücknehmen.", knopf: "Öffentlich zeigen")
            }
            if neu == .freunde && alt == .alle {
                return .bestaetigen(titel: "Nicht mehr öffentlich?", text: "Nur noch deine Freunde sehen den Ort.", knopf: "Nur Freunde")
            }
            return .auswaehlen(alle: neu == .alle)
        }
        switch alt {
        case .alle:
            return .bestaetigen(titel: neu == .privat ? "Privat machen?" : "Veröffentlichung zurücknehmen?", text: "Weder deine Freunde noch andere Nutzer sehen den Ort dann.", knopf: neu == .privat ? "Privat machen" : "Zurücknehmen")
        case .freunde:
            return .bestaetigen(titel: neu == .privat ? "Privat machen?" : "Veröffentlichung zurücknehmen?", text: "Deine Freunde sehen den Ort dann nicht mehr.", knopf: neu == .privat ? "Privat machen" : "Zurücknehmen")
        case .privat:
            return .bestaetigen(titel: "Privat aufheben?", text: "Beobachter der Reise sehen den Ort dann mit Notizen, Fotos und Kommentaren.", knopf: "Aufheben")
        case .reise:
            return .keine
        }
    }

    /// Ausgangslage der Auswahl beim Veröffentlichen
    public struct Auswahl: Sendable, Equatable {
        /// Fotos, die zur Wahl stehen (private ausgeblendet)
        public let fotos: [String]
        public var gewaehlt: Set<String>
        /// Notiz (nur wenn vorhanden und nicht privat)
        public let notiz: String?
        public var notizAn: Bool
        public let privateAusgeblendet: Bool
        public init(fotos: [String], gewaehlt: Set<String>, notiz: String?, notizAn: Bool, privateAusgeblendet: Bool) {
            self.fotos = fotos; self.gewaehlt = gewaehlt; self.notiz = notiz; self.notizAn = notizAn
            self.privateAusgeblendet = privateAusgeblendet
        }
    }

    public static func auswahl(_ roh: JSONWert, ort: String) -> Auswahl {
        let r = wurzel(roh, ort)
        let pp = merker(roh, "privPh"), pi = merker(roh, "pubItem"), pn = merker(roh, "privN")
        let alle = fotosAlle(roh, ort: r)
        let fotos = alle.filter { !(pp[$0]?.istWahr ?? false) }
        let n = notiz(roh, ort: r)
        let notizOk = !n.isEmpty && !(pn[r]?.istWahr ?? false)
        return Auswahl(fotos: fotos, gewaehlt: Set(fotos.filter { pi["ph:" + $0]?.istWahr ?? false }),
                       notiz: notizOk ? n : nil, notizAn: notizOk && (pi["n:" + r]?.istWahr ?? false),
                       privateAusgeblendet: alle.count > fotos.count)
    }

    /// Stufe setzen (`setVis` › apply). `von` = eigene uid (merkt sich, wer veröffentlicht hat).
    /// `auswahl` nur bei Freunde/Alle aus `.auswaehlen`: übernimmt die Fotos/Notiz nach `pubItem`.
    public static func setzen(_ roh: JSONWert, ort: String, neu: Stufe, von: String, auswahl: Auswahl? = nil) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        let r = wurzel(roh, ort)
        var privP = merker(roh, "privP"), pubP = merker(roh, "pubP"), pubA = merker(roh, "pubA")
        for k in besuche(roh, r) { privP[k] = nil; pubP[k] = nil; pubA[k] = nil }
        let pb: JSONWert = von.isEmpty ? .zahl(1) : .text(von)
        switch neu {
        case .privat: privP[r] = .zahl(1)
        case .reise: break
        case .freunde: pubP[r] = pb
        case .alle: pubP[r] = pb; pubA[r] = .zahl(1)
        }
        o["privP"] = .objekt(privP); o["pubP"] = .objekt(pubP); o["pubA"] = .objekt(pubA)
        if let a = auswahl, neu == .freunde || neu == .alle {
            var pi = merker(roh, "pubItem")
            for f in a.fotos { pi["ph:" + f] = a.gewaehlt.contains(f) ? .zahl(1) : nil }
            if a.notiz != nil { pi["n:" + r] = a.notizAn ? .zahl(1) : nil }
            o["pubItem"] = .objekt(pi)
        }
        return .objekt(o)
    }

    // MARK: Fotos und Notizen einzeln (`itemVis`, `setItemVis`)

    public enum Inhalt: Sendable, Equatable {
        case foto(String), notiz
        var praefix: String { if case .foto = self { return "ph" }; return "n" }
    }

    public static func inhaltStufe(_ roh: JSONWert, _ inhalt: Inhalt, ort: String) -> Stufe {
        let r = wurzel(roh, ort)
        let eigen: Stufe
        switch inhalt {
        case .foto(let f):
            eigen = (merker(roh, "privPh")[f]?.istWahr ?? false) ? .privat : (merker(roh, "pubItem")["ph:" + f]?.istWahr ?? false) ? .freunde : .reise
        case .notiz:
            eigen = (merker(roh, "privN")[r]?.istWahr ?? false) ? .privat : (merker(roh, "pubItem")["n:" + r]?.istWahr ?? false) ? .freunde : .reise
        }
        let s = stufe(roh, ort: r)
        let deckel: Stufe = s == .alle ? .freunde : s
        return eigen.rang < deckel.rang ? eigen : deckel
    }

    /// nil = nicht erlaubt (höher als der Ort); Text für den Hinweis
    public static func inhaltSperre(_ roh: JSONWert, ort: String, neu: Stufe) -> String? {
        let s = stufe(roh, ort: ort)
        let deckel: Stufe = s == .alle ? .freunde : s
        guard neu.rang > deckel.rang else { return nil }
        return neu == .freunde ? "Erst den Ort unter „Sichtbarkeit“ für Freunde veröffentlichen" : "Der ganze Ort ist privat"
    }

    public static func inhaltSetzen(_ roh: JSONWert, _ inhalt: Inhalt, ort: String, neu: Stufe) -> JSONWert {
        guard inhaltSperre(roh, ort: ort, neu: neu) == nil, case .objekt(var o) = roh else { return roh }
        let schluessel: String, pk: String
        switch inhalt {
        case .foto(let f): schluessel = f; pk = "privPh"
        case .notiz: schluessel = wurzel(roh, ort); pk = "privN"
        }
        var priv = merker(roh, pk), pi = merker(roh, "pubItem")
        priv[schluessel] = neu == .privat ? .zahl(1) : nil
        pi[inhalt.praefix + ":" + schluessel] = neu == .freunde || neu == .alle ? .zahl(1) : nil
        o[pk] = .objekt(priv); o["pubItem"] = .objekt(pi)
        return .objekt(o)
    }

    // MARK: Foto-Dokumente und Kommentare nachziehen

    /// Ort eines Fotos (`phPlace`)
    public static func fotoOrt(_ roh: JSONWert, foto: String) -> String {
        merker(roh, "photos").first { $0.value.textListe.contains(foto) }?.key ?? ""
    }

    /// Foto privat (eigene Markierung oder privater Ort) – Feld `priv` im Foto-Dokument
    public static func fotoPrivat(_ roh: JSONWert, foto: String) -> Bool {
        if merker(roh, "privPh")[foto]?.istWahr ?? false { return true }
        let o = fotoOrt(roh, foto: foto)
        return !o.isEmpty && istPrivat(roh, ort: o)
    }

    /// Beobachter, für die ein privates Foto freigegeben ist – Feld `shareTo` (`phShareTo`)
    public static func fotoTeilenMit(_ roh: JSONWert, foto: String) -> [String] {
        let pt = merker(roh, "privTo")
        if merker(roh, "privPh")[foto]?.istWahr ?? false { return pt["ph:" + foto]?.textListe ?? [] }
        let o = fotoOrt(roh, foto: foto)
        if !o.isEmpty && istPrivat(roh, ort: o) { return pt["p:" + wurzel(roh, o)]?.textListe ?? [] }
        return []
    }

    /// Sammlung eines Kommentars (`cmCol` ohne `lc:`): `pcomments` bei privatem Ort/Foto, sonst `comments`
    public static func kommentarSammlung(_ roh: JSONWert, pid: String) -> String {
        for p in ["ph:", "lk:"] where pid.hasPrefix(p) {
            return fotoPrivat(roh, foto: String(pid.dropFirst(p.count))) ? "pcomments" : "comments"
        }
        return istPrivat(roh, ort: pid) ? "pcomments" : "comments"
    }

    /// Kommentar-Kennungen (`pid`) eines Orts: alle Besuche + deren Fotos (für das Verschieben)
    public static func kommentarPids(_ roh: JSONWert, ort: String) -> [String] {
        besuche(roh, ort) + fotosAlle(roh, ort: ort).flatMap { ["ph:" + $0, "lk:" + $0] }
    }

    public struct Kommentar: Sendable, Equatable {
        public let id: String, pid: String, text: String, by: String, sammlung: String
        public let at: Double
        public let teilen: Bool?
        public init(id: String, pid: String, text: String, at: Double, by: String, sammlung: String, teilen: Bool?) {
            self.id = id; self.pid = pid; self.text = text; self.at = at; self.by = by; self.sammlung = sammlung; self.teilen = teilen
        }
    }

    /// darf ein Kommentar für Freunde freigegeben werden? (`cmShareable`)
    public static func kommentarTeilbar(_ roh: JSONWert, _ k: Kommentar) -> Bool {
        k.sammlung == "comments" && !k.pid.hasPrefix("ph:") && !k.pid.hasPrefix("lk:") && !k.pid.hasPrefix("lc:")
            && (merker(roh, "pubP")[wurzel(roh, k.pid)]?.istWahr ?? false)
    }

    /// Kopien freigegebener Kommentare am Ort (`pubCm`), aus allen Kommentaren der Reise
    public static func pubCm(_ roh: JSONWert, kommentare: [Kommentar], name: (String) -> String) -> JSONWert {
        var want: [String: [Kommentar]] = [:]
        for k in kommentare where k.teilen == true && kommentarTeilbar(roh, k) {
            want[wurzel(roh, k.pid), default: []].append(k)
        }
        return .objekt(want.mapValues { l in
            .liste(l.sorted { $0.at < $1.at }.map {
                .objekt(["id": .text($0.id), "text": .text(String($0.text.prefix(1000))), "at": .zahl($0.at),
                         "by": .text($0.by), "name": .text(name($0.by))])
            })
        })
    }

    public static func mitPubCm(_ roh: JSONWert, _ cm: JSONWert) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        if (o["pubCm"] ?? .objekt([:])) == cm { return roh }
        o["pubCm"] = cm
        return .objekt(o)
    }

    // MARK: Empfehlungen (recs/{ich}/items, pub/{ich}_{schluessel})

    public struct Empfehlung: Sendable, Equatable {
        public let schluessel: String
        public let n: String, c: String, addr: String, note: String, trip: String
        public let la: Double, lo: Double
        public let rating: JSONWert
        public let hl: Bool
        public let alle: Bool
        /// Fotos (höchstens 12, die neuesten), daraus werden verkleinerte Bilder
        public let fotos: [String]
        /// Kopien freigegebener Kommentare `[{text, at, name}]`
        public let cm: JSONWert
    }

    /// Schlüssel einer Empfehlung: `{Reise ohne Sonderzeichen}_{Ort}`
    public static func schluessel(reise: String, ort: String) -> String {
        reise.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") } + "_" + ort
    }

    /// eigene Bewertung (`rateOfT` mit `rpGet`): `rateU[ich][ort]`, sonst alte `rating`, wenn ich veröffentlicht habe bzw. Besitzer bin
    public static func bewertung(_ roh: JSONWert, ort: String, ich: String, besitzer: String) -> JSONWert {
        let r = wurzel(roh, ort)
        if let v = roh["rateU"]?[ich]?[r], v != .null { return v }
        let alt = roh["rating"]?[r] ?? roh["rating"]?[ort]
        guard let v = alt, v.istWahr else { return .zahl(0) }
        let wer = veroeffentlicher(roh, ort: r) ?? besitzer
        return wer == ich ? v : .zahl(0)
    }

    /// Empfehlung für einen Ort (`recCollect`) oder nil, wenn der Ort keine (mehr) ist.
    /// Nur besuchte, bewusst und von mir selbst veröffentlichte Hauptorte mit Koordinaten.
    public static func empfehlung(_ roh: JSONWert, reise: String, ort: String, ich: String, besitzer: String) -> Empfehlung? {
        let r = wurzel(roh, ort)
        guard roh["ziel"] == nil || !(roh["ziel"]?.istWahr ?? false),
              let p = orte(roh)[r], p["k"]?.text != "hotel", let la = p["la"]?.zahl, let lo = p["lo"]?.zahl, la != 0,
              !(p["nl"]?.istWahr ?? false), !istPrivat(roh, ort: r), besucht(roh, ort: r) else { return nil }
        guard let pb = merker(roh, "pubP")[r], pb.istWahr else { return nil }
        let mein = pb.text.map { $0 == ich } ?? (besitzer.isEmpty || besitzer == ich)
        guard mein else { return nil }
        let name = p["n"]?.text ?? ""
        let hl = (roh["journal"]?.objekt ?? [:]).values.contains { $0["hl"]?.text == name && !name.isEmpty }
        let pi = merker(roh, "pubItem")
        let note = (!(merker(roh, "privN")[r]?.istWahr ?? false) && (pi["n:" + r]?.istWahr ?? false)) ? (merker(roh, "notes")[r]?.text ?? "") : ""
        let pp = merker(roh, "privPh")
        let fotos = besuche(roh, r).flatMap { merker(roh, "photos")[$0]?.textListe ?? [] }
            .filter { !(pp[$0]?.istWahr ?? false) && (pi["ph:" + $0]?.istWahr ?? false) }
        let cm = (merker(roh, "pubCm")[r]?.liste ?? []).prefix(20).map {
            JSONWert.objekt(["text": $0["text"] ?? .text(""), "at": $0["at"] ?? .zahl(0), "name": $0["name"] ?? .text("")])
        }
        return Empfehlung(schluessel: schluessel(reise: reise, ort: r), n: name, c: p["c"]?.text ?? "",
                          addr: p["addr"]?.text ?? "", note: String(note.prefix(3000)), trip: roh["name"]?.text ?? "",
                          la: la, lo: lo, rating: bewertung(roh, ort: r, ich: ich, besitzer: besitzer), hl: hl,
                          alle: merker(roh, "pubA")[r]?.istWahr ?? false, fotos: Array(fotos.suffix(12)), cm: .liste(cm))
    }

    /// Dokument `recs/{ich}/items/{schluessel}`
    public static func empfehlungDok(_ e: Empfehlung, ich: String, name: String, bilder: [String], jetzt: Double) -> [String: JSONWert] {
        ["by": .text(ich), "n": .text(e.n), "c": .text(e.c), "la": .zahl(e.la), "lo": .zahl(e.lo), "addr": .text(e.addr),
         "rating": e.rating, "hl": .wahr(e.hl), "note": .text(e.note), "cm": e.cm, "trip": .text(e.trip),
         "photos": .liste(bilder.map(JSONWert.text)), "at": .zahl(jetzt), "name": .text(name)]
    }

    /// Dokument `pub/{ich}_{schluessel}` (öffentlich, höchstens 4 Bilder; Felder laut Regeln)
    public static func oeffentlichDok(_ e: Empfehlung, ich: String, name: String, bilder: [String], jetzt: Double) -> [String: JSONWert] {
        ["by": .text(ich), "name": .text(name), "n": .text(String(e.n.prefix(200))), "c": .text(e.c), "la": .zahl(e.la), "lo": .zahl(e.lo),
         "gh": .text(geohash(e.la, e.lo, 7)), "addr": .text(e.addr), "rating": e.rating, "hl": .wahr(e.hl), "note": .text(e.note),
         "photos": .liste(bilder.suffix(4).map(JSONWert.text)), "at": .zahl(jetzt)]
    }

    /// Storage-Ordner der Empfehlungsbilder: `recs/{ich}/{schluessel}_` bzw. `pub/{ich}/…` (Dateiname + 32 Zeichen SHA-256)
    public static func bildOrdner(ich: String, schluessel: String, alle: Bool) -> String {
        let s = String(schluessel.filter { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_" || $0 == "-") }.prefix(80))
        return (alle ? "pub/" : "recs/") + ich + "/" + s + "_"
    }

    // MARK: Highlights (`hlLv`, `hlAll`)

    /// Wie sichtbar darf ein Foto in einem Highlight werden? 0 = nur ich, 1 = Freunde, 2 = alle.
    /// Nie sichtbarer als im Original: Foto für Freunde freigegeben, Ort besucht und von mir veröffentlicht.
    public static func highlightStufe(_ roh: JSONWert, ort: String, foto: String, ich: String, besitzer: String) -> Int {
        guard let p = orte(roh)[ort] else { return 0 }
        let r = wurzel(roh, ort)
        if merker(roh, "privPh")[foto]?.istWahr ?? false { return 0 }
        guard merker(roh, "pubItem")["ph:" + foto]?.istWahr ?? false else { return 0 }
        if istPrivat(roh, ort: ort) || (orte(roh)[r] ?? p)["k"]?.text == "hotel" { return 0 }
        guard let pb = merker(roh, "pubP")[r], pb.istWahr else { return 0 }
        let mein = pb.text.map { $0 == ich } ?? (besitzer.isEmpty || besitzer == ich)
        guard mein, besucht(roh, ort: r) else { return 0 }
        return (merker(roh, "pubA")[r]?.istWahr ?? false) ? 2 : 1
    }

    public struct ReiseFoto: Sendable, Hashable, Identifiable {
        public let ort: String, foto: String, name: String, kategorie: String
        /// gut bewertet (Outstanding/Must Have) oder Tages-Highlight
        public let top: Bool
        public var id: String { ort + "|" + foto }
    }

    /// alle Fotos einer Reise für die Highlight-Auswahl (`hlAll`)
    public static func reiseFotos(_ roh: JSONWert, ich: String, besitzer: String) -> [ReiseFoto] {
        let o = orte(roh)
        var hl: Set<String> = []
        for (_, j) in roh["journal"]?.objekt ?? [:] { if let n = j["hl"]?.text, !n.isEmpty { hl.insert(n) } }
        var r: [ReiseFoto] = []
        for (ort, l) in merker(roh, "photos").sorted(by: { $0.key < $1.key }) {
            guard o[ort] != nil else { continue }
            let w = wurzel(roh, ort), q = o[w] ?? o[ort]!
            let b = bewertung(roh, ort: w, ich: ich, besitzer: besitzer)
            let code = b.text ?? b.zahl.map { String(Int(sicher: $0)) } ?? ""
            let name = q["n"]?.text ?? "Ort"
            for f in l.textListe {
                r.append(ReiseFoto(ort: ort, foto: f, name: name, kategorie: q["c"]?.text ?? "sight",
                                   top: code == "1" || code == "2" || hl.contains(name)))
            }
        }
        return r
    }

    static let gh32 = Array("0123456789bcdefghjkmnpqrstuvwxyz")

    /// Geohash wie `geohash()` der Web-App (für die Suche nach Gebiet)
    public static func geohash(_ la: Double, _ lo: Double, _ genauigkeit: Int = 7) -> String {
        var lat = (-90.0, 90.0), lon = (-180.0, 180.0)
        var bit = 0, ch = 0, gerade = true, out = ""
        while out.count < genauigkeit {
            if gerade {
                let m = (lon.0 + lon.1) / 2
                if lo >= m { ch = ch * 2 + 1; lon.0 = m } else { ch *= 2; lon.1 = m }
            } else {
                let m = (lat.0 + lat.1) / 2
                if la >= m { ch = ch * 2 + 1; lat.0 = m } else { ch *= 2; lat.1 = m }
            }
            gerade.toggle()
            bit += 1
            if bit == 5 { out.append(gh32[ch]); bit = 0; ch = 0 }
        }
        return out
    }
}
