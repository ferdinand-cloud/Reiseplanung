import Foundation
import Observation
import MapKit
import FirebaseAuth
import FirebaseFirestore
import YovamoKern

/// Gemerkte Ziele der angemeldeten Person live (Einträge in `trips` mit `ziel: 1`, wie `zielIds()` der Web-App).
/// Je Ziel ein `ReiseModell` (öffentlicher Teil + `priv/data`), geschrieben wird nur über dessen `aendern` (ReiseSpeicher).
@Observable
final class ZieleModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: ZieleModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = ZieleModell()
    private static let beispiel = ZieleModell()

    private(set) var laedt = true
    private(set) var modelle: [String: ReiseModell] = [:]
    /// eigene laufende Reisen (keine Ziele) – Planer-Thread: „Reise dorthin geplant“ (`zTripsIn`) auf der Zielseite
    private(set) var reisen: [ReiseKopf] = []
    @ObservationIgnored private var horcher: ListenerRegistration?
    @ObservationIgnored private var uid = ""

    /// Geladene Ziele, nach Name
    var ziele: [Reise] {
        modelle.values.compactMap(\.reise).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    func starten(uid: String) {
        guard FirebaseStart.an, !uid.isEmpty, uid != self.uid || horcher == nil else { return }
        stoppen()
        self.uid = uid
        laedt = true
        horcher = Firestore.firestore().collection("trips")
            .whereField("members", arrayContains: uid)
            .addSnapshotListener { [weak self] s, f in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    self.laedt = false
                    guard f == nil else { return }
                    let koepfe = (s?.documents ?? []).map { ReiseKopf(id: $0.documentID, felder: $0.data()) }
                    self.reisen = koepfe.filter { !$0.istZiel && !$0.geloescht && !$0.archiviert }
                    let ids = Set(koepfe
                        .filter { $0.istZiel && !$0.geloescht && !$0.archiviert && !$0.istBeobachter(uid) }.map(\.id))
                    for id in self.modelle.keys where !ids.contains(id) { self.modelle[id]?.stoppen(); self.modelle[id] = nil }
                    for id in ids where self.modelle[id] == nil {
                        let m = ReiseModell()
                        m.starten(id: id, uid: uid, beobachter: false)
                        self.modelle[id] = m
                    }
                }
            }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        modelle.values.forEach { $0.stoppen() }
        modelle = [:]
        reisen = []
        uid = ""
    }

    // MARK: Merken (`merken`/`zielMerk`)

    /// Quelle beim Merken aus einer Reise: der Ort dort wird mit dem Ziel verknüpft (`zl`)
    struct Herkunft {
        let modell: ReiseModell
        let ort: String
    }

    /// Ort „fürs nächste Mal“ merken: im passenden Ziel, sonst in einem neuen Ziel für die Stadt.
    /// `q` hat die Felder eines Orts (`n`, `c`, `la`, `lo`, `addr`, `note`, optional `gid`, `rec`, `src`).
    /// Liefert den Hinweis für die Person.
    func merken(_ q: JSONWert, herkunft: Herkunft? = nil) async -> String {
        guard let l = Lage.von(q) else { return "Dieser Ort hat keine Lage und kann nicht gemerkt werden." }
        let name = q["n"]?.text ?? "Ort"
        if let da = GemerktZiele.finden(ziele, q) {
            return "„\(name)“ ist schon in „\(da.ziel.name)“ gemerkt."
        }
        guard FirebaseStart.an else { return Beispielschutz.an ? Beispielschutz.text : "In der Vorschau wird nichts gespeichert." }
        let ich = Auth.auth().currentUser?.uid ?? uid
        let id = ReiseBearbeiten.neueId("w")
        var e = GemerktZiele.eintrag(q, uid: ich, nutzerName: ProfilLader.shared.profil(ich)?.name,
                                     jetzt: Date().timeIntervalSince1970 * 1000)
        // schon besucht, als er gemerkt wurde: zählt erst der nächste Besuch (`vb`)
        if let h = herkunft, h.modell.reise?.erledigt(h.ort) ?? false, case .objekt(var o) = e { o["vb"] = .zahl(1); e = .objekt(o) }
        if let z = GemerktZiele.zielFuer(ziele, l), let m = modelle[z.id] {
            if let f = await m.aendern(.gemerkt(.anlegen([GemerktNeu(id: id, eintrag: e)])) ) { return f }
            await verknuepfen(herkunft, z.id + "/" + id)
            return "„\(name)“ gemerkt in „\(z.name)“"
        }
        // kein passendes Ziel: Stadt des Orts bestimmen (ohne Netz: letzter Teil der Adresse, Umkreis um den Ort)
        let stadt = await Self.stadt(l) ?? Self.stadtAusAdresse(q["addr"]?.text) ?? name
        let zid = ReiseBearbeiten.neueId("z")
        var roh = GemerktZiele.neuesZiel(id: zid, name: stadt, gebiet: GemerktZiele.gebiet(id: ReiseBearbeiten.neueId("o"), name: stadt, l))
        if case .objekt(var o) = roh, case .objekt(var ps) = o["places"] ?? .objekt([:]) {
            var p = e.objekt ?? [:]
            p["id"] = .text(id)
            p["list"] = .text("l_main")
            ps[id] = .objekt(p)
            o["places"] = .objekt(ps)
            roh = .objekt(o)
        }
        do {
            _ = try await ReiseSpeicher.anlegen(roh, uid: ich, mail: Auth.auth().currentUser?.email ?? "",
                                                heute: heuteSchluessel(), minutenOst: TimeZone.current.secondsFromGMT() / 60)
        } catch {
            return (error as? LocalizedError)?.errorDescription ?? "Merken hat nicht geklappt (\((error as NSError).code))."
        }
        await verknuepfen(herkunft, zid + "/" + id)
        return "„\(name)“ gemerkt in „\(stadt)“ · neues Ziel"
    }

    /// „Liste importieren“ ohne Ziel (Web `ziSave` ohne `zid`): jeder Ort ins passende Ziel, sonst in ein neues Ziel
    /// nach Stadt; Orte derselben Stadt landen im selben neuen Ziel. Je Ziel eine Änderung. Liefert den Hinweis.
    func importieren(_ orte: [JSONWert]) async -> String {
        guard FirebaseStart.an else { return Beispielschutz.an ? Beispielschutz.text : "In der Vorschau wird nichts gespeichert." }
        let ich = Auth.auth().currentUser?.uid ?? uid
        let nutzer = ProfilLader.shared.profil(ich)?.name
        let jetzt = Date().timeIntervalSince1970 * 1000
        var proZiel: [String: [GemerktNeu]] = [:]
        var neueStaedte: [(stadt: String, lage: Lage, orte: [JSONWert])] = []
        var dup = 0, fehler: String?
        for q in orte {
            guard let l = Lage.von(q) else { continue }
            if GemerktZiele.finden(ziele, q) != nil { dup += 1; continue }
            let e = GemerktZiele.eintrag(q, uid: ich, nutzerName: nutzer, jetzt: jetzt)
            if let z = GemerktZiele.zielFuer(ziele, l) {
                if proZiel[z.id]?.contains(where: { GemerktZiele.gleich($0.eintrag, e) }) == true { dup += 1; continue }
                proZiel[z.id, default: []].append(GemerktNeu(id: ReiseBearbeiten.neueId("w"), eintrag: e))
                continue
            }
            // schon ein neues Ziel in dieser Importrunde, dessen Umkreis passt?
            if let i = neueStaedte.firstIndex(where: { $0.lage.entfernung(l) <= GemerktZiele.umkreis }) {
                if neueStaedte[i].orte.contains(where: { GemerktZiele.gleich($0, e) }) { dup += 1 } else { neueStaedte[i].orte.append(e) }
                continue
            }
            let stadt = await Self.stadt(l) ?? Self.stadtAusAdresse(q["addr"]?.text) ?? (q["n"]?.text ?? "Neues Ziel")
            if let i = neueStaedte.firstIndex(where: { Gemerkt.norm($0.stadt) == Gemerkt.norm(stadt) }) {
                neueStaedte[i].orte.append(e)
            } else {
                neueStaedte.append((stadt, l, [e]))
            }
        }
        var add = 0, zielNamen: [String] = []
        for (zid, neu) in proZiel {
            guard let m = modelle[zid] else { continue }
            if let f = await m.aendern(.gemerkt(.anlegen(neu))) { fehler = f; continue }
            add += neu.count
            zielNamen.append(m.reise?.name ?? "Ziel")
        }
        for s in neueStaedte {
            let zid = ReiseBearbeiten.neueId("z")
            var roh = GemerktZiele.neuesZiel(id: zid, name: s.stadt, gebiet: GemerktZiele.gebiet(id: ReiseBearbeiten.neueId("o"), name: s.stadt, s.lage))
            if case .objekt(var o) = roh {
                var ps = o["places"]?.objekt ?? [:]
                for e in s.orte {
                    let id = ReiseBearbeiten.neueId("w")
                    var p = e.objekt ?? [:]
                    p["id"] = .text(id)
                    p["list"] = .text("l_main")
                    ps[id] = .objekt(p)
                }
                o["places"] = .objekt(ps)
                roh = .objekt(o)
            }
            do {
                _ = try await ReiseSpeicher.anlegen(roh, uid: ich, mail: Auth.auth().currentUser?.email ?? "",
                                                    heute: heuteSchluessel(), minutenOst: TimeZone.current.secondsFromGMT() / 60)
                add += s.orte.count
                zielNamen.append(s.stadt)
            } catch {
                fehler = (error as? LocalizedError)?.errorDescription ?? "Merken hat nicht geklappt (\((error as NSError).code))."
            }
        }
        if let fehler, add == 0 { return fehler }
        var t = add == 1 ? "1 Ort gemerkt" : "\(add) Orte gemerkt"
        if zielNamen.count == 1 { t += " in „\(zielNamen[0])“" } else if zielNamen.count > 1 { t += " in \(zielNamen.count) Zielen" }
        if dup > 0 { t += " · \(dup) schon vorhanden" }
        return t
    }

    /// Geteilte Liste „Als Ziel merken“ (`lkTake(true)`): neues Ziel mit dem Namen der Liste, Gebiet = Rahmen um alle Orte,
    /// jeder Ort mit Empfehlung `rec {by:"", name}` der Person, die geteilt hat. Liefert den Hinweis.
    func listeAlsZiel(_ g: GemerktTeilen.Geteilt) async -> String {
        guard FirebaseStart.an else { return Beispielschutz.an ? Beispielschutz.text : "In der Vorschau wird nichts gespeichert." }
        guard let geb = GemerktTeilen.gebiet(id: ReiseBearbeiten.neueId("o"), name: g.name, orte: g.orte) else { return "Die Liste enthält keine Orte." }
        let ich = Auth.auth().currentUser?.uid ?? uid
        let nutzer = ProfilLader.shared.profil(ich)?.name
        let jetzt = Date().timeIntervalSince1970 * 1000
        var roh = GemerktZiele.neuesZiel(id: ReiseBearbeiten.neueId("z"), name: g.name, gebiet: geb)
        var n = 0
        if case .objekt(var o) = roh {
            var ps: [String: JSONWert] = [:]
            for q in g.orte {
                var e = q.objekt ?? [:]
                if !g.von.isEmpty { e["rec"] = .objekt(["by": .text(""), "name": .text(g.von)]) }
                let eintrag = GemerktZiele.eintrag(.objekt(e), uid: ich, nutzerName: nutzer, jetzt: jetzt)
                if ps.values.contains(where: { GemerktZiele.gleich($0, eintrag) }) { continue }
                let id = ReiseBearbeiten.neueId("w")
                var p = eintrag.objekt ?? [:]
                p["id"] = .text(id)
                p["list"] = .text("l_main")
                ps[id] = .objekt(p)
                n += 1
            }
            o["places"] = .objekt(ps)
            roh = .objekt(o)
        }
        do {
            _ = try await ReiseSpeicher.anlegen(roh, uid: ich, mail: Auth.auth().currentUser?.email ?? "",
                                                heute: heuteSchluessel(), minutenOst: TimeZone.current.secondsFromGMT() / 60)
        } catch {
            return (error as? LocalizedError)?.errorDescription ?? "Merken hat nicht geklappt (\((error as NSError).code))."
        }
        return "\(n) \(n == 1 ? "Ort" : "Orte") im Ziel „\(g.name)“ gemerkt"
    }

    /// Neues Ziel für eine Stadt, Region oder ein Land anlegen („+ Neues Ziel“, `zielNew`). nil = geklappt, sonst Meldung.
    func neuesZiel(name: String, lage: Lage) async -> String? {
        guard FirebaseStart.an else { return Beispielschutz.an ? Beispielschutz.text : "In der Vorschau wird nichts gespeichert." }
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if let da = ziele.first(where: { Gemerkt.norm($0.name) == Gemerkt.norm(n) }) { return "„\(da.name)“ gibt es schon als Ziel." }
        let roh = GemerktZiele.neuesZiel(id: ReiseBearbeiten.neueId("z"), name: n,
                                         gebiet: GemerktZiele.gebiet(id: ReiseBearbeiten.neueId("o"), name: n, lage))
        do {
            _ = try await ReiseSpeicher.anlegen(roh, uid: Auth.auth().currentUser?.uid ?? uid, mail: Auth.auth().currentUser?.email ?? "",
                                                heute: heuteSchluessel(), minutenOst: TimeZone.current.secondsFromGMT() / 60)
            return nil
        } catch {
            return (error as? LocalizedError)?.errorDescription ?? "Anlegen hat nicht geklappt (\((error as NSError).code))."
        }
    }

    private func verknuepfen(_ h: Herkunft?, _ ref: String) async {
        guard let h, h.modell.darfSchreiben else { return }
        _ = await h.modell.aendern(.gemerkt(.verknuepfen(ort: h.ort, ziel: ref)))
    }

    /// Stadt über Apples Rückwärtssuche
    nonisolated static func stadt(_ l: Lage) async -> String? {
        guard let anfrage = MKReverseGeocodingRequest(location: CLLocation(latitude: l.breite, longitude: l.laenge)) else { return nil }
        let items = try? await anfrage.mapItems
        guard let s = items?.first?.addressRepresentations?.cityName, !s.isEmpty else { return nil }
        return s
    }

    nonisolated static func stadtAusAdresse(_ a: String?) -> String? {
        let t = (a ?? "").split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
        return t.count > 1 ? t.last : nil
    }
}

extension ZieleModell {
    /// `zTripsIn`: eigene Reisen mit einem Ziel im Gebiet des Ziels
    func reisenIn(_ z: Reise) -> [ReiseKopf] {
        let gebiete = z.roh["orte"]?.liste ?? []
        return reisen.filter { k in k.zielLagen.contains { p in gebiete.contains { GemerktZiele.imGebiet($0, p) } } }
    }
}
