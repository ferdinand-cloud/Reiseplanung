import Foundation

/// Reise schreiben (iPhone-App, seit 13.12.2026): nur `trips/{id}/priv/data`, der Server filtert (`pubSchreiben`).
/// Vertrag: docs/DATENMODELL.md › „Reise schreiben ohne eigenen Filter“.
/// Hier die reine Logik ohne Firebase: Dreiwege-Abgleich wie `merge3`/`mergeOrder` (04-konto-freunde.js),
/// Zeitstempel, Ortszeit `tzo` und die einzelnen Änderungen. Unbekannte Schlüssel bleiben immer erhalten.
public enum ReiseAbgleich {
    /// Schlüssel, die je Eintrag zusammengeführt werden (`MAPK`)
    public static let jeEintrag: Set<String> = [
        "hfree", "hsIn", "dg", "places", "done", "times", "journal", "order", "legMode", "legAlt", "legOpt", "legLine", "via",
        "rating", "rateU", "overU", "notes", "photos", "groups", "privP", "privN", "privPh", "privTo", "capt", "tickets",
        "stayB", "stayU", "flB", "akt",
        "pubP", "pubA", "pubCm", "overrated", "obsV"   // `MAPX`
    ]
    /// Einträge, die Feld für Feld zusammengeführt werden (`FELDK`, wie Web v1260): eine Person ändert die Adresse,
    /// die andere gleichzeitig die Art desselben Orts – beides bleibt
    static let jeFeld: Set<String> = ["places", "journal", "dg", "rateU", "overU", "stayB", "flB"]
    /// Listen mit Kennung (`LISTK`): zwei gleichzeitig angelegte Unterkünfte oder Flüge bleiben beide
    static let listen: Set<String> = ["hotels", "flights", "lists"]

    /// Fehlend und `null` gelten als gleich (wie `jeq` mit JSON.stringify)
    static func gleich(_ a: JSONWert?, _ b: JSONWert?) -> Bool { (a ?? .null) == (b ?? .null) }

    /// Dreiwege-Abgleich: `basis` = Stand, auf dem die Änderung beruht; `lokal` = geändert; `fern` = aktueller Server-Stand
    public static func dreiwege(basis: JSONWert, lokal: JSONWert, fern: JSONWert) -> JSONWert {
        let B = basis.objekt ?? [:], L = lokal.objekt ?? [:], R = fern.objekt ?? [:]
        let lokalVorrang = (L["updatedAt"]?.zahl ?? 0) >= (R["updatedAt"]?.zahl ?? 0)
        var out: [String: JSONWert] = [:]
        for k in Set(B.keys).union(L.keys).union(R.keys) where k != "updatedAt" {
            let b = B[k], l = L[k], r = R[k]
            if jeEintrag.contains(k) {
                let bo = b?.objekt ?? [:], lo = l?.objekt ?? [:], ro = r?.objekt ?? [:]
                var m: [String: JSONWert] = [:]
                for x in Set(bo.keys).union(lo.keys).union(ro.keys) {
                    let bv = bo[x], lv = lo[x], rv = ro[x]
                    let v: JSONWert?
                    if gleich(lv, bv) { v = rv }
                    else if gleich(rv, bv) { v = lv }
                    else if gleich(lv, rv) { v = lv }
                    else if k == "order" { v = .liste(reihenfolge(bv, lv, rv, lokalVorrang: lokalVorrang)) }
                    // zwei fügen gleichzeitig Fotos am selben Ort hinzu: beide bleiben, Gelöschtes bleibt weg
                    else if k == "photos", lv?.liste != nil, rv?.liste != nil { v = .liste(reihenfolge(bv, lv, rv, lokalVorrang: lokalVorrang)) }
                    else if jeFeld.contains(k), let lv, let rv { v = felder(bv, lv, rv, lokalVorrang: lokalVorrang) }
                    else { v = lokalVorrang ? lv : rv }
                    if let v { m[x] = v }
                }
                out[k] = .objekt(m)
            } else {
                let v: JSONWert?
                if gleich(l, b) { v = r }
                else if gleich(r, b) { v = l }
                else if listen.contains(k), let m = liste(b, l, r, lokalVorrang: lokalVorrang) { v = m }
                else if k == "pubItem", let lo = l?.objekt, let ro = r?.objekt {
                    // {n: {Ort: 1}, ph: {Foto: 1}}: je Art Feld für Feld (`pubItemM`)
                    var m: [String: JSONWert] = [:]
                    for x in Set(lo.keys).union(ro.keys) {
                        m[x] = felder(b?.objekt?[x], lo[x] ?? .objekt([:]), ro[x] ?? .objekt([:]), lokalVorrang: lokalVorrang)
                    }
                    v = .objekt(m)
                }
                else { v = lokalVorrang ? l : r }
                if let v { out[k] = v }
            }
        }
        out["updatedAt"] = .zahl(max(L["updatedAt"]?.zahl ?? 0, R["updatedAt"]?.zahl ?? 0))
        return .objekt(out)
    }

    /// Zwei Fassungen desselben Eintrags Feld für Feld (`mergeFeld`); am selben Feld gewinnt der jüngere Stand
    static func felder(_ b: JSONWert?, _ l: JSONWert, _ r: JSONWert, lokalVorrang: Bool) -> JSONWert {
        guard let lo = l.objekt, let ro = r.objekt else { return lokalVorrang ? l : r }
        let bo = b?.objekt ?? [:]
        var m: [String: JSONWert] = [:]
        for x in Set(bo.keys).union(lo.keys).union(ro.keys) {
            let v = gleich(lo[x], bo[x]) ? ro[x] : gleich(ro[x], bo[x]) ? lo[x] : (lokalVorrang ? lo[x] : ro[x])
            if let v { m[x] = v }
        }
        return .objekt(m)
    }

    /// Listen aus Einträgen mit `id` je Kennung (`mergeListe`); nil = so nicht zusammenführbar (fehlende oder doppelte Kennung)
    static func liste(_ b: JSONWert?, _ l: JSONWert?, _ r: JSONWert?, lokalVorrang: Bool) -> JSONWert? {
        func je(_ w: JSONWert?) -> (ids: [String], nach: [String: JSONWert])? {
            guard let a = w?.liste else { return nil }
            var ids: [String] = [], nach: [String: JSONWert] = [:]
            for x in a {
                guard x.objekt != nil, let id = x["id"]?.text, !id.isEmpty, nach[id] == nil else { return nil }
                ids.append(id); nach[id] = x
            }
            return (ids, nach)
        }
        guard let B = je(b ?? .liste([])), let L = je(l), let R = je(r) else { return nil }
        let vorn = lokalVorrang ? L : R, hinten = lokalVorrang ? R : L
        return .liste((vorn.ids + hinten.ids.filter { vorn.nach[$0] == nil }).compactMap { id in
            let bv = B.nach[id], lv = L.nach[id], rv = R.nach[id]
            if gleich(lv, bv) { return rv }
            if gleich(rv, bv) { return lv }
            if let lv, let rv { return felder(bv, lv, rv, lokalVorrang: lokalVorrang) }
            return lokalVorrang ? lv : rv
        })
    }

    /// Reihenfolge eines Tages (`mergeOrder`): Gewinner-Liste, dort Neues anhängen, dort Entferntes weglassen
    static func reihenfolge(_ b: JSONWert?, _ l: JSONWert?, _ r: JSONWert?, lokalVorrang: Bool) -> [JSONWert] {
        let bl = b?.liste ?? [], ll = l?.liste ?? [], rl = r?.liste ?? []
        var sieger = lokalVorrang ? ll : rl
        let andere = lokalVorrang ? rl : ll
        for id in andere where !bl.contains(id) && !sieger.contains(id) { sieger.append(id) }
        return sieger.filter { !(bl.contains($0) && !andere.contains($0)) }
    }

    /// `updatedAt` für `priv/data`: muss größer sein als Reise und bisheriges `priv/data`, sonst übernimmt der Server nicht
    public static func zeitstempel(jetzt: Double, reise: Double, privat: Double) -> Double {
        max(jetzt.rounded(.down), reise + 1, privat + 1)
    }

    /// Ortszeit `tzo` (Minuten östlich von UTC) setzen, wenn heute in der Reise liegt (wie die Web-App)
    public static func mitOrtszeit(_ roh: JSONWert, heute: String, minutenOst: Int) -> JSONWert {
        guard case .objekt(var o) = roh, let s = o["start"]?.text, let e = o["end"]?.text,
              !s.isEmpty, !e.isEmpty, s <= heute, heute <= e, o["tzo"]?.zahl != Double(minutenOst) else { return roh }
        o["tzo"] = .zahl(Double(minutenOst))
        return .objekt(o)
    }

    /// Welche Fassung beim Schreiben als Server-Stand gilt: `priv/data`, wenn vorhanden und mindestens so neu
    /// wie die Reise; ohne `priv/data` die Reise selbst (dann hat sie keine privaten Teile).
    /// `nil` = Stand unklar (nur der öffentliche Teil ist neuer) → nicht schreiben, sonst gingen private Teile verloren.
    public static func fernStand(oeffentlich: JSONWert?, oeffentlichZeit: Double,
                                 privat: JSONWert?, privatZeit: Double, privatDa: Bool) -> JSONWert? {
        if privatDa {
            guard let privat, privat.objekt != nil, privatZeit >= oeffentlichZeit else { return nil }
            return privat
        }
        guard let oeffentlich, oeffentlich.objekt != nil else { return nil }
        return oeffentlich
    }
}

/// Eine Änderung an der Reise (eine Stelle für alle Schreibvorgänge der App)
public enum ReiseAenderung: Sendable, Equatable {
    /// Stopp abhaken oder zurücknehmen (`done`, erledigt rückt hinter die Erledigten wie `doneMove`)
    case erledigt(ort: String, an: Bool)
    /// Verkehrsmittel eines Wegs im Tag (`legMode`, Schlüssel „Tag|>Ziel-Ort“, alte Schlüssel fallen weg)
    case wegart(tag: String, nach: String, art: Wegart)
    /// Wegpunkte eines Wegs im Tag (`via`, Schlüssel „Tag|>Ziel-Ort“, Liste [Breite, Länge] auf 6 Stellen wie `addVia`);
    /// leere Liste löscht (alte Schlüssel fallen weg wie `setLegVia`)
    case wegpunkte(tag: String, nach: String, punkte: [Lage])
    /// Routenoptionen eines Wegs (`legOpt`, wie `loptSave`): leer löscht; mit „Bevorzugen“ wird ein Fußweg zu ÖPNV;
    /// gemerkte Verbindung (`legAlt`) fällt weg
    case wegOptionen(tag: String, nach: String, optionen: WegOptionen)
    /// Verkehrsmittel zwischen zwei Zielen der Reise (`orte[i].v`)
    case zielVerkehr(index: Int, verkehr: ZielVerkehr)
    /// Verkehrsmittel der Hinreise (`hinv`) bzw. Abreise (`abv`) der Reise (Web `plmode` mit `hin`/`ab`)
    case anAbreiseVerkehr(abreise: Bool, verkehr: ZielVerkehr)

    // Reise (ReiseBearbeiten.swift)
    /// Name der Reise (nur Besitzer und Admins, wie `saveTrip`)
    case name(String)
    /// An- und Abreise; Nächte der Ziele werden neu verkettet, Tagespläne wandern mit
    case zeitraum(start: String, ende: String)
    /// Nächte eines Ziels ± (`ortStep`)
    case naechte(index: Int, delta: Int)
    /// Ziel in der Route verschieben (Nächte bleiben, Daten rechnen neu)
    case zielVerschieben(von: Int, nach: Int)
    /// Reiseziel an Stelle `index` einfügen (`plAddOrt`); woher die Nächte kommen, sagt `naechte`
    case zielHinzu(index: Int, id: String, name: String, breite: Double?, laenge: Double?, naechte: NachtQuelle)
    /// Reiseziel entfernen (Planer-Menü „Ziel entfernen“): Nächte werden frei, Tagespläne wandern mit
    case zielEntfernen(index: Int)

    // Tagesplan
    /// Gemerkten Ort an einem Tag einplanen (`plan`)
    case einplanen(ort: String, tag: String)
    /// Stopp auf einen anderen Tag (`moveToDay`)
    case stoppAufTag(ort: String, tag: String)
    /// Reihenfolge eines Tages (gleiche Stopps, neue Folge)
    case reihenfolge(tag: String, ids: [String])
    /// Stopp aus dem Tag nehmen, Ort bleibt gemerkt (`unplan`)
    case stoppEntfernen(ort: String)
    case uhrzeit(ort: String, zeit: String?)
    case notiz(ort: String, text: String?)

    // Bewerten und Tagebuch
    /// Stufe je Person (`rateU[uid][Ort]`, 0 = bewusst keine)
    case bewertung(ort: String, uid: String, stufe: Int)
    case overrated(ort: String, uid: String, an: Bool)
    /// Highlight des Tages umschalten (`journal[Tag].hl` = Ortsname)
    case tagesHighlight(tag: String, name: String)
    case tagebuch(tag: String, text: String)
    /// Gesuchten Ort anlegen (Eintrag wie `placesEintrag` der Suche), optional gleich an einem Tag einplanen
    case ortAnlegen(id: String, eintrag: JSONWert, tag: String?)

    /// Abschließen bzw. wieder öffnen (`pfdone`: `fin`, nach dem Enddatum `reo`)
    case statusUmschalten(heute: String)
    /// Was Beobachter sehen (`obsV`): `plan` = "done"/"today"/"all", `akt`/`ort`/`sum` = an/aus
    case beobachterSicht(schluessel: String, wert: JSONWert)
    /// Flug speichern (neu oder ändern; `FlugEntwurf.eintrag()`), Buchungscode/Sitz privat in `flB`
    case flugSpeichern(flug: JSONWert, buchung: JSONWert?)
    case flugLoeschen(id: String)
    /// Reihenfolge eines Tages samt Unterkunft (`applyOrderH`/`hFreeTidy`): `sichtbar` = alle Stopps in neuer Reihenfolge,
    /// dazu "@hs"/"@he" für Start-/End-Unterkunft; steht eine nicht mehr am Rand, wird sie zum Stopp (`hfree`).
    /// `startId`/`endeId` = IDs für die neuen Unterkunft-Stopps.
    case tagesReihenfolge(tag: String, sichtbar: [String], startId: String, endeId: String)
    /// Anreisetag trotzdem in der Unterkunft starten (`hsIn`)
    case imHotelStarten(tag: String, an: Bool)
    /// Unterkunft einplanen oder ändern (`staySave`)
    case unterkunftSpeichern(UnterkunftEntwurf)
    /// Nicht mehr gebucht, bleibt Kandidat (`stayUnbook`); `neueOrtId` falls kein Quell-Ort da ist
    case unterkunftEntfernen(id: String, neueOrtId: String)
    /// Unterkunft je Ziel „Nacht für Nacht“ (`stayZAssign`): gewählte Nächte bekommen eine Unterkunft, werden „Unterwegs“ (`stayU`)
    /// oder wieder offen; `ziel` = ID des Ziels, `idStamm` = Grundlage neuer IDs (siehe `UnterkunftNaechte.swift`)
    case naechteBelegen(naechte: [String], belegung: NachtBelegung, ziel: String?, idStamm: String)
    /// Reise löschen = Papierkorb für alle (`pfdel`: `arch` = Zeitpunkt, wiederherstellbar unter „Gelöschte Reisen“)
    case loeschen
    /// Gelöschte Reise wiederherstellen (`triprestore`: `arch` entfernen) – erscheint wieder für alle Mitreisenden
    case wiederherstellen
    /// Termin wieder offen = Option (`topt` + saveOptTrip im Bearbeiten): Zeitraum, An-/Abreise und Ziel-Zeiträume leeren,
    /// geplante Tage wandern zurück zu Gemerkt (`order` leer). Rückweg: `.zeitraum` beendet die Option.
    case terminOffen
    /// Weiterer Besuch an einem Tag (`revisit`), `neueId` für die Kopie mit `of`
    case nochmalBesuchen(ort: String, tag: String, neueId: String)
    /// Zwischenstopp im Hotel des Tages nach einem Stopp (`hotelStop`, Menü „Danach ins Hotel“)
    case hotelDanach(tag: String, nach: String, neueId: String)
    /// „Als Unterkunft vormerken“ bzw. „Keine Unterkunft“ (`stayMark`, umschalten)
    case unterkunftVormerken(ort: String)
    /// Spots am Tag gruppieren / Gruppe am Tag speichern (`dgSave`); `gruppe` nil = neu, `neueGruppe` = Id, falls keine gleichnamige da ist
    case tagesGruppe(tag: String, gruppe: String?, name: String, neueGruppe: String, orte: [String])
    /// Gruppe am Tag auflösen (`dgDel`): Spots bleiben, nur die Zusammenfassung fällt weg
    case tagesGruppeAufloesen(tag: String, gruppe: String)
    /// Ganze Gruppe auf einen Tag legen (`gtSave`, 17c-gruppen.js): gewählte Gruppenorte, `neueIds` für weitere Besuche
    case gruppeAufTag(gruppe: String, tag: String, orte: [String], neueIds: [String])
    /// Titelbild (`coverSave`): Foto-ID, Buchstaben (Farbe bleibt) oder nil = automatisch (neuestes Foto)
    case titelbild(foto: String?, buchstaben: Bool)
    /// Titelbild-Blatt Entwurf A (20.12.2026): Foto, Motiv, Mediathek-Foto (schon hochgeladen), Buchstaben mit Farbe oder automatisch
    case titelWahl(TitelWahl)
    /// Selbst gesetzten Ort umbenennen (`rename`, nur wenn `canRename`)
    case ortUmbenennen(ort: String, name: String)
    /// Selbst gesetzten Ort auf der Karte verschieben (`mvEnd`, nur wenn `canMove`): neue Lage für den Ort und alle weiteren Besuche (`of`)
    case ortVerschieben(ort: String, breite: Double, laenge: Double)
    /// Wer sieht die (nachgetragene) Reise (`rnFreiApply`): "p" nur ich, "f" Freunde, "a" alle
    case freigabe(wert: String, uid: String)
    /// Nachgetragene Reise: Zeit der ganzen Reise ändern (`rnpEditSave`): `pz` setzen oder entfernen; Start/Ende nur bei
    /// genauem Zeitraum bis 59 Tage, sonst leer
    case nachtragZeit(Nachtragen.Zeit?)
    /// Nachgetragene Reise bearbeiten (`rnpEdit` → `rnpEditSave`): Name, Städte (Reihenfolge, je Stadt Zeit) und Zeit;
    /// `zielIds` parallel zu `ziele` (vorhandene Ziele behalten ihre id und weitere Felder wie Land/Art)
    case nachtragBearbeiten(name: String, ziele: [Nachtragen.Ziel], zielIds: [String], handZeit: Nachtragen.Zeit?)

    // Platzhalter (17b-platzhalter.js)
    /// Alternative wählen (`slotPick`, ist schon eine gewählt: erst zurück wie `slotSwap`); `neueId` für einen weiteren Besuch
    case platzhalterWaehlen(platzhalter: String, ort: String, neueId: String)
    /// Gewählten Stopp wieder zum Platzhalter machen (`slotBack`)
    case platzhalterZurueck(ort: String)
    /// Neuer Platzhalter am Tag (`slotNew`): Vorlage (`SLOTT`-Schlüssel, z. B. "mi") und/oder eigener Name, Uhrzeit "HH:MM", erste Alternativen
    case platzhalterNeu(id: String, tag: String, vorlage: String, name: String, uhrzeit: String?, alternativen: [String])
    /// Alternative hinzufügen bzw. wieder entfernen (`slotToggleAlt`)
    case platzhalterAlternative(platzhalter: String, ort: String)
    /// Platzhalter löschen, die Orte bleiben gemerkt (`slotDel`)
    case platzhalterLoeschen(platzhalter: String)
    /// Platzhalter merkt sich seine Abstimmung im Reisechat (`rcSlotPoll`: vote = {m, c, at}, vmu weg)
    case platzhalterAbstimmung(platzhalter: String, chat: String, nachricht: String, at: Int64)
    /// Orte einer Gruppe zuordnen (`dgSetIn`); gibt es keine Gruppe dieses Namens, entsteht sie mit `neueGruppe` (`chGrpTake`)
    case gruppeZuordnen(orte: [String], name: String, neueGruppe: String)
    /// Ort einer Gruppe an-/abwählen (`grpset` › `setGroup`); `gruppe` leer = aus allen Gruppen nehmen. Besuche zählen für ihren Ort.
    case ortGruppe(ort: String, gruppe: String, an: Bool)
    /// Gruppen-Vorschlag annehmen (`gsSave`: Art "o"/"t", gleichnamige Gruppe wird genutzt) oder ablehnen (`gsNo`, `gsugNo[key]`)
    case gruppenVorschlag(key: String, orte: [String], name: String, art: String, neueGruppe: String, annehmen: Bool)
    /// Neue Gruppe ohne Orte (`grpNew`; gleichnamige wird nicht doppelt angelegt), Art "o"/"t"
    case gruppeNeu(id: String, name: String, art: String)
    /// Gruppe umbenennen und Art setzen (`grpRen`/`grpKindSet`)
    case gruppeBearbeiten(gruppe: String, name: String, art: String)
    /// Gruppe löschen (`grpdel`): die Orte bleiben gemerkt, nur ohne diese Gruppe
    case gruppeLoeschen(gruppe: String)

    // Gemerkt (Gemerkt.swift): zurückstellen, löschen, auf Tage verteilen, mehrere anlegen
    case gemerkt(GemerktAenderung)

    public func anwenden(auf roh: JSONWert, jetzt: Double = Date().timeIntervalSince1970 * 1000) -> JSONWert {
        guard case .objekt(var o) = roh else { return roh }
        switch self {
        case .erledigt(let id, let an):
            var done = o["done"]?.objekt ?? [:]
            if an {
                done[id] = .wahr(true)
                o["done"] = .objekt(done)
                // im Tagesplan hinter die schon erledigten Stopps rücken
                var order = o["order"]?.objekt ?? [:]
                for (k, l) in order {
                    var liste = l.textListe
                    guard l.liste?.count == liste.count, let i = liste.firstIndex(of: id) else { continue }
                    liste.remove(at: i)
                    var j = -1
                    for (n, x) in liste.enumerated() where done[x]?.istWahr ?? false { j = n }
                    liste.insert(id, at: j + 1)
                    order[k] = .liste(liste.map(JSONWert.text))
                }
                o["order"] = .objekt(order)
            } else {
                done[id] = nil
                o["done"] = .objekt(done)
            }
        case .wegart(let tag, let nach, let art):
            var m = o["legMode"]?.objekt ?? [:]
            for k in m.keys where k.hasPrefix("\(tag)|") && !k.contains("|>") && k.hasSuffix(">\(nach)") { m[k] = nil }
            m["\(tag)|>\(nach)"] = .text(art.rawValue)
            o["legMode"] = .objekt(m)
        case .wegOptionen(let tag, let nach, let w):
            let k = "\(tag)|>\(nach)"
            let alt = { (k2: String) in k2.hasPrefix("\(tag)|") && !k2.contains("|>") && k2.hasSuffix(">\(nach)") }
            var m = o["legOpt"]?.objekt ?? [:]
            for x in m.keys where alt(x) { m[x] = nil }
            m[k] = w.json
            o["legOpt"] = .objekt(m)
            if !w.bevorzugt.isEmpty {
                var lm = o["legMode"]?.objekt ?? [:]
                let alte = lm.keys.sorted().first(where: alt)
                if (lm[k] ?? alte.flatMap { lm[$0] })?.text == "walk" {
                    for x in lm.keys where alt(x) { lm[x] = nil }
                    lm[k] = .text("oepnv")
                    o["legMode"] = .objekt(lm)
                }
            }
            if var la = o["legAlt"]?.objekt {
                for x in la.keys where alt(x) || x == k { la[x] = nil }
                o["legAlt"] = .objekt(la)
            }
        case .wegpunkte(let tag, let nach, let punkte):
            var m = o["via"]?.objekt ?? [:]
            for k in m.keys where k.hasPrefix("\(tag)|") && !k.contains("|>") && k.hasSuffix(">\(nach)") { m[k] = nil }
            let k = "\(tag)|>\(nach)"
            if punkte.isEmpty { m[k] = nil } else {
                m[k] = .liste(punkte.map { p in
                    .liste([.zahl((p.breite * 1e6).rounded() / 1e6), .zahl((p.laenge * 1e6).rounded() / 1e6)])
                })
            }
            o["via"] = .objekt(m)
        case .zielVerkehr(let i, let v):
            guard var orte = o["orte"]?.liste, orte.indices.contains(i), case .objekt(var z) = orte[i] else { return roh }
            z["v"] = .text(v.rawValue)
            orte[i] = .objekt(z)
            o["orte"] = .liste(orte)
        case .anAbreiseVerkehr(let ab, let v):
            o[ab ? "abv" : "hinv"] = .text(v.rawValue)
        case .gemerkt(let g):
            g.anwenden(&o)
        default:
            ReiseBearbeiten.anwenden(self, &o, jetzt: jetzt)
        }
        return .objekt(o)
    }
}

/// Gründe, warum nicht gespeichert wurde (Meldung an die Person)
public enum ReiseSchreibFehler: LocalizedError, Sendable {
    case standUnklar, nichtGefunden, unbekannt, zuGross
    public var errorDescription: String? {
        switch self {
        case .standUnklar: return "Die Reise wurde gerade woanders geändert. Nichts gespeichert, bitte noch einmal versuchen."
        case .nichtGefunden: return "Die Reise gibt es nicht mehr. Nichts gespeichert."
        case .unbekannt: return "Speichern hat nicht geklappt. Nichts gespeichert."
        case .zuGross: return "Die Reise ist zu groß zum Speichern. Bitte lange Notizen kürzen oder die Reise aufteilen."
        }
    }
}

/// Firestore nimmt höchstens 1 MiB je Dokument (D1, Ferdinand 19.12.2026): ab 950.000 Byte nicht mehr schreiben, sondern klar melden.
/// Gleiche Grenze wie Web `TRG_MAX`. Fotos zählen nicht mit (eigene Dateien).
public enum ReiseGroesse {
    public static let hoechstens = 950_000
    public static func geprueft(_ reise: JSONWert) throws -> JSONWert {
        if try reise.jsonText().utf8.count > hoechstens { throw ReiseSchreibFehler.zuGross }
        return reise
    }
}

/// Woher ein neues Reiseziel seine Nächte bekommt (`plAddOrt`): freie Nächte, Reise um 1 Nacht verlängern,
/// 1 Nacht von einem anderen Ziel (Index) oder ohne Nächte (Tagesausflug)
public enum NachtQuelle: Sendable, Equatable {
    case frei, verlaengern, abgeben(Int), keine
}

/// Vorlagen für Platzhalter (`SLOTT` in 17b-platzhalter.js): Schlüssel, Name, Kategorie
public struct PlatzhalterVorlage: Sendable, Identifiable, Hashable {
    public let id: String
    public let name: String
    public let kategorie: String
    public static let alle: [PlatzhalterVorlage] = [
        .init(id: "fr", name: "Frühstück", kategorie: "cafe"),
        .init(id: "mi", name: "Mittagessen", kategorie: "essen"),
        .init(id: "ka", name: "Kaffee", kategorie: "cafe"),
        .init(id: "ab", name: "Abendessen", kategorie: "essen"),
        .init(id: "pr", name: "Abendprogramm", kategorie: "event"),
    ]
    public static func zu(_ k: String) -> PlatzhalterVorlage? { alle.first { $0.id == k } }
}
