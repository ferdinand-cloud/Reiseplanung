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
    static let shared = ZieleModell()

    private(set) var laedt = true
    private(set) var modelle: [String: ReiseModell] = [:]
    /// eigene laufende Reisen (keine Ziele) – Planer-Thread: „Reise dorthin geplant“ (`zTripsIn`) auf der Zielseite
    private(set) var reisen: [ReiseKopf] = []
    /// Köpfe der Ziele (für Ankündigen auf der Zielseite)
    private(set) var zielKoepfe: [String: ReiseKopf] = [:]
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
                    self.zielKoepfe = Dictionary(koepfe.filter(\.istZiel).map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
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
        guard FirebaseStart.an else { return "In der Vorschau wird nichts gespeichert." }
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

    /// Neues Ziel für eine Stadt, Region oder ein Land anlegen („+ Neues Ziel“, `zielNew`). nil = geklappt, sonst Meldung.
    func neuesZiel(name: String, lage: Lage) async -> String? {
        guard FirebaseStart.an else { return "In der Vorschau wird nichts gespeichert." }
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
