import SwiftUI
import Observation
import FirebaseFirestore
import YovamoKern

// Zuständig: Thread „Stories und Ankündigen in der iPhone-App bauen“.
// Reise ankündigen und Tipps sammeln wie die Web-App (09e-ankuendigen.js: anWatch, anWrite, anSync, anSave, anEnd, anTipSt, anPost).
// Daten und Regeln siehe Kern `Ankuendigen.swift` und docs/DATENMODELL.md. Mitteilungen dazu erzeugt der Profil-Bereich (Mitteilungen.swift).

/// Eintrag im Verzeichnis der Weiterleitungen (`planFw`)
nonisolated struct Weiterleitung: Identifiable, Hashable, Sendable {
    let id: String
    let via: String
    let name: String
    let empfaenger: String
    let pid: String
}

/// Freundesgruppe `users/{ich}/fgroups/{id}` = {n, m, at} (privat)
nonisolated struct Freundesgruppe: Identifiable, Hashable, Sendable {
    let id: String
    let name: String
    let mitglieder: [String]
}

@MainActor
@Observable
final class AnkuendigenModell {
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: AnkuendigenModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = AnkuendigenModell()
    private static let beispiel = AnkuendigenModell()

    private(set) var eigene: [Ankuendigung] = []
    private(set) var eingang: [FremdeAnkuendigung] = []
    private(set) var tipps: [Tipp] = []
    private(set) var gruppen: [Freundesgruppe] = []
    /// Weiterleitungen meiner Ankündigungen `planFw/{ich}/items/{pid}_{empfänger}` = {via, vian, rcp, pid, at} (Regeln 23)
    private(set) var weitergeleitet: [Weiterleitung] = []
    /// schon weitergeleitet (Schlüssel = planIn-Kennung → Empfänger)
    private(set) var weitergeleitetAn: [String: Set<String>] = [:]
    /// wie viele Tipps ich zu einer fremden Ankündigung schon geschickt habe (Schlüssel = planIn-Kennung)
    private(set) var gesendet: [String: Int] = [:]
    private(set) var ich = ""

    @ObservationIgnored private var horcher: [ListenerRegistration] = []
    @ObservationIgnored private var abgeglichen = false

    private init() {}

    private var db: FirebaseFirestore.Firestore { Firestore.firestore() }
    private func plaene() -> CollectionReference { db.collection("users").document(ich).collection("plans") }
    private func eingangRef(_ u: String) -> CollectionReference { db.collection("planIn").document(u).collection("items") }
    private func tippsRef(_ u: String) -> CollectionReference { db.collection("planTips").document(u).collection("items") }
    private func fwRef(_ u: String) -> CollectionReference { db.collection("planFw").document(u).collection("items") }

    var heute: String { heuteSchluessel() }

    func starten(ich: String) {
        guard FirebaseStart.an, !ich.isEmpty, self.ich != ich else { return }
        stoppen()
        self.ich = ich
        horcher.append(plaene().dauerhaft { [weak self] q, _ in
            MainActor.assumeIsolated {
                guard let self, let q else { return }
                self.eigene = q.documents.map { Ankuendigung(id: $0.documentID, felder: JSONWert(beliebig: $0.data()).objekt ?? [:]) }
                self.abgleichenSpaeter()
            }
        })
        horcher.append(eingangRef(ich).dauerhaft { [weak self] q, _ in
            MainActor.assumeIsolated {
                guard let self, let q else { return }
                self.eingang = q.documents.map { FremdeAnkuendigung(schluessel: $0.documentID, felder: JSONWert(beliebig: $0.data()).objekt ?? [:]) }
            }
        })
        horcher.append(tippsRef(ich).dauerhaft { [weak self] q, _ in
            MainActor.assumeIsolated {
                guard let self, let q else { return }
                self.tipps = q.documents.map { Tipp(id: $0.documentID, felder: JSONWert(beliebig: $0.data()).objekt ?? [:]) }
            }
        })
        horcher.append(fwRef(ich).dauerhaft { [weak self] q, _ in
            MainActor.assumeIsolated {
                guard let self, let q else { return }
                self.weitergeleitet = q.documents.map { d in
                    let v = d.data()
                    return Weiterleitung(id: d.documentID, via: v["via"] as? String ?? "", name: v["vian"] as? String ?? "",
                                         empfaenger: v["rcp"] as? String ?? "", pid: v["pid"] as? String ?? "")
                }
            }
        })
        horcher.append(db.collection("users").document(ich).collection("fgroups").dauerhaft { [weak self] q, _ in
            MainActor.assumeIsolated {
                guard let self, let q else { return }
                self.gruppen = q.documents.map { d in
                    let v = d.data()
                    return Freundesgruppe(id: d.documentID, name: v["n"] as? String ?? "", mitglieder: v["m"] as? [String] ?? [])
                }
                .sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
            }
        })
    }

    /// Bildvergleich (TeilenVorschau): feste Daten statt Firestore
    func vorschau(ich: String, eigene: [Ankuendigung], eingang: [FremdeAnkuendigung], tipps: [Tipp], gruppen: [Freundesgruppe]) {
        self.ich = ich
        self.eigene = eigene; self.eingang = eingang; self.tipps = tipps; self.gruppen = gruppen
        for x in eingang { gesendet[x.schluessel] = 0 }
        abgeglichen = true
    }

    func stoppen() {
        horcher.forEach { $0.remove() }
        horcher = []
        eigene = []; eingang = []; tipps = []; gruppen = []; gesendet = [:]; weitergeleitet = []; weitergeleitetAn = [:]
        ich = ""
        abgeglichen = false
    }

    // MARK: Lesen

    /// laufende Ankündigung einer Reise/eines Ziels (`anFor`)
    func laufend(quelle: String) -> Ankuendigung? {
        eigene.filter { $0.quelle == quelle && $0.aktiv(heute: heute) }.max { $0.um < $1.um }
    }
    /// letzte Ankündigung einer Reise, auch beendet (`anTipsFor`)
    func letzte(quelle: String) -> Ankuendigung? { eigene.filter { $0.quelle == quelle }.max { $0.um < $1.um } }
    func ankuendigung(_ id: String) -> Ankuendigung? { eigene.first { $0.id == id } }
    func tipps(fuer pid: String) -> [Tipp] { tipps.filter { $0.pid == pid }.sorted { $0.um > $1.um } }
    func neueTipps(_ pid: String) -> Int { tipps.filter { $0.pid == pid && $0.stand.isEmpty }.count }
    func fremde(_ schluessel: String) -> FremdeAnkuendigung? { eingang.first { $0.schluessel == schluessel } }
    func weitergeleitet(_ pid: String) -> [Weiterleitung] { weitergeleitet.filter { $0.pid == pid } }
    /// Tipp von jemandem, der kein Freund ist (kam über Weiterleiten/Story)
    func extern(_ t: Tipp) -> Bool { !FreundeModell.shared.kreis.freunde.contains(t.von) }

    /// sichtbare Ankündigungen anderer, nach Reisebeginn (`anInboxList`); nurFreunde: true/false/nil = alle
    func eingangListe(nurFreunde: Bool? = nil) -> [FremdeAnkuendigung] {
        let fr = Set(FreundeModell.shared.kreis.freunde)
        return eingang.filter { x in
            x.aktiv(heute: heute) && !Sicherheit.shared.istBlockiert(x.von) && (nurFreunde.map { (fr.contains(x.von) || !x.ueber.isEmpty) == $0 } ?? true)
        }
        .sorted { a, b in
            let s1 = a.start.isEmpty ? "9" : a.start, s2 = b.start.isEmpty ? "9" : b.start
            return s1 != s2 ? s1 < s2 : a.um > b.um
        }
    }

    /// Knopf an Reise/Ziel: „Ankündigen“ oder „Tipps“ (`anBtnInfo`)
    func knopf(quelle: String) -> (laeuft: Bool, neu: Int, id: String) {
        if let x = laufend(quelle: quelle) { return (true, neueTipps(x.id), x.id) }
        if let l = letzte(quelle: quelle), !tipps(fuer: l.id).isEmpty { return (false, neueTipps(l.id), l.id) }
        return (false, 0, "")
    }

    var meinName: String { ProfilLader.shared.profil(ich)?.name ?? "" }
    var creator: Bool { ProfilLader.shared.profil(ich)?.creator == true }

    func empfaenger(_ a: Ankuendigung, abonnenten: [String]?) -> [String] {
        var g: [String: [String]] = [:]
        for x in gruppen { g[x.id] = x.mitglieder }
        return Ankuendigen.empfaenger(wer: a.wer, auswahl: a.auswahl, gruppen: a.gruppen, mitAbonnenten: a.abonnenten,
                                      freunde: FreundeModell.shared.kreis.freunde, gruppenMitglieder: g,
                                      abonnenten: abonnenten, bisher: a.empfaenger, ich: ich)
    }

    // MARK: Schreiben

    /// Ankündigung speichern und die Kopien bei den Empfängern abgleichen (`anWrite`).
    /// Kopien einzeln (je Anlegen prüft die Regel die Freundschaft; ein Sammel-Schreiben scheiterte ab ~9 Freunden).
    @discardableResult
    func schreiben(_ neu: Ankuendigung, empfaenger rcp: [String]) async -> (ok: Int, n: Int)? {
        guard !Beispielschutz.gesperrt() else { return nil }
        guard !ich.isEmpty else { return nil }
        let alt = ankuendigung(neu.id)?.empfaenger ?? neu.empfaenger
        var x = neu
        x.empfaenger = x.beendet ? [] : rcp
        if let i = eigene.firstIndex(where: { $0.id == x.id }) { eigene[i] = x } else { eigene.append(x) }
        let me = ich
        let name = meinName
        let weg = alt.filter { !rcp.contains($0) || x.beendet }
        let hin = x.beendet ? [] : rcp
        do {
            try await plaene().document(x.id).setData(x.roh.mapValues(\.firestore))
        } catch {
            return nil
        }
        for teil in stride(from: 0, to: weg.count, by: 400) {
            let b = db.batch()
            for u in weg[teil..<min(weg.count, teil + 400)] { b.deleteDocument(eingangRef(u).document("\(me)_\(x.id)")) }
            try? await b.commit()
        }
        // (23) weitergeleitete Kopien mit aktualisieren, beim Beenden samt Verzeichnis entfernen
        for f in weitergeleitet(x.id) where !f.empfaenger.isEmpty && !hin.contains(f.empfaenger) {
            let r = eingangRef(f.empfaenger).document("\(me)_\(x.id)")
            if x.beendet {
                try? await r.delete()
                try? await fwRef(me).document(f.id).delete()
            } else {
                var d = x.kopie(ich: me, name: name)
                d["via"] = .text(f.via); d["vian"] = .text(f.name); d["fw"] = .wahr(false)
                try? await r.setData(d.mapValues(\.firestore))
            }
        }
        var ok = 0
        for u in hin {
            let d = x.kopie(ich: me, name: name).mapValues(\.firestore)
            if (try? await eingangRef(u).document("\(me)_\(x.id)").setData(d)) != nil { ok += 1 }
        }
        return (ok, hin.count)
    }

    /// Abonnenten (Creator) für „Abonnenten“: `subs/{ich}/by`
    func abonnentenLaden() async -> [String] {
        guard let q = try? await db.collection("subs").document(ich).collection("by").limit(to: 5000).getDocuments() else { return [] }
        return q.documents.map(\.documentID)
    }

    /// Ankündigung beenden (`anEnd`): Kopien weg, Story weg, Tipps bleiben
    func beenden(_ id: String) async {
        guard var x = ankuendigung(id) else { return }
        x.beendet = true
        await schreiben(x, empfaenger: [])
        await storyLoeschen(x)
    }

    /// Empfänger nachführen (`anSync`, einmal je Start, wenn die Freundesliste da ist):
    /// neue Freunde bekommen laufende „Alle Freunde“-Ankündigungen, beendete Freundschaften verlieren sie, Abgelaufenes wird abgeräumt.
    private func abgleichenSpaeter() {
        guard !abgeglichen else { return }
        abgeglichen = true
        Task {
            for _ in 0..<30 where !FreundeModell.shared.bereit { try? await Task.sleep(for: .seconds(1)) }
            try? await Task.sleep(for: .seconds(2))
            guard FreundeModell.shared.bereit, !FreundeModell.shared.fehler else { return }
            for x in eigene {
                if x.beendet && x.empfaenger.isEmpty { continue }
                if !x.aktiv(heute: heute) {
                    var y = x
                    y.beendet = true
                    await schreiben(y, empfaenger: [])
                    continue
                }
                guard x.wer == "fr" else { continue }
                let soll = empfaenger(x, abonnenten: nil)
                if soll != x.empfaenger.sorted() { await schreiben(x, empfaenger: soll) }
            }
        }
    }

    /// Tipp merken/behalten („m“), ausblenden („h“) oder wieder zeigen („“) – `anTipSt`.
    /// Merken legt den Ort in die Wunschliste der Reise bzw. des Ziels (über ReiseSpeicher), sonst nur der Zustand.
    func tippStand(_ t: Tipp, _ st: String) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        var meldung: String?
        if st == "m", !t.istText, let a = ankuendigung(t.pid) {
            meldung = await merken(t, in: a.quelle)
        }
        if let i = tipps.firstIndex(where: { $0.id == t.id }) {
            var r = tipps[i].roh
            r["st"] = .text(st)
            tipps[i] = Tipp(id: t.id, felder: r)
        }
        try? await tippsRef(ich).document(t.id).updateData(["st": st])
        return meldung
    }

    private func merken(_ t: Tipp, in reise: String) async -> String? {
        let vonName = ProfilLader.shared.name(t.von).isEmpty ? (t.name.isEmpty ? "Freund" : t.name) : ProfilLader.shared.name(t.von)
        guard let eintrag = Ankuendigen.merkEintrag(t, vonName: vonName) else { return "Dieser Tipp hat keine Lage." }
        guard ReiseSpeicher.freigegeben, let basis = await HighlightErstellen.reiseLesen(reise) else { return "Reise nicht gefunden." }
        let r = Reise(id: reise, roh: basis)
        if let la = t.breite, let lo = t.laenge, Ankuendigen.schonDrin(r, name: t.ortName, breite: la, laenge: lo) {
            return "„\(t.ortName)“ ist schon in „\(r.name)“"
        }
        var e = eintrag.objekt ?? [:]
        e["at"] = .zahl((Date().timeIntervalSince1970 * 1000).rounded(.down))
        e["by"] = .text(ich)
        if !meinName.isEmpty { e["byn"] = .text(meinName) }
        let lokal = ReiseAenderung.ortAnlegen(id: FotoEinordnen.kennung("w"), eintrag: .objekt(e), tag: nil).anwenden(auf: basis)
        do {
            _ = try await ReiseSpeicher.speichern(id: reise, basis: basis, lokal: lokal, heute: heuteSchluessel(),
                                                  minutenOst: TimeZone.current.secondsFromGMT() / 60)
            return "„\(t.ortName)“ gemerkt in „\(r.name)“"
        } catch {
            return "Nicht gemerkt: Reise konnte nicht gespeichert werden."
        }
    }

    /// Tipps an den Reisenden schicken (`anPost`, ein Sammel-Schreiben)
    func tippsSenden(an x: FremdeAnkuendigung, dokumente: [[String: JSONWert]]) async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard !dokumente.isEmpty else { return nil }
        let b = db.batch()
        for var d in dokumente {
            // (23) über wen die Ankündigung kam – muss zur eigenen Kopie passen (Regel)
            if !x.ueber.isEmpty { d["via"] = .text(x.ueber) }
            b.setData(d.mapValues(\.firestore), forDocument: tippsRef(x.von).document())
        }
        do {
            try await b.commit()
            gesendet[x.schluessel, default: 0] += dokumente.count
            return nil
        } catch {
            return (error as NSError).code == FirestoreErrorCode.permissionDenied.rawValue
                ? "Tipp nicht gesendet: keine Berechtigung." : "Tipp nicht gesendet. Bitte erneut versuchen."
        }
    }

    /// Zahl schon geschickter Tipps (`anSentLoad`)
    func gesendetLaden(_ x: FremdeAnkuendigung) async {
        guard gesendet[x.schluessel] == nil, !ich.isEmpty else { return }
        gesendet[x.schluessel] = 0
        if let q = try? await tippsRef(x.von).whereField("from", isEqualTo: ich).whereField("pid", isEqualTo: x.pid).getDocuments() {
            gesendet[x.schluessel] = q.count
        }
    }

    // MARK: Weiterleiten und in der Story teilen (Ferdinand 16.12.2026, Regeln 23; Web anFwSend/anRepost)

    /// eigene Freunde, an die ich weiterleiten kann (ohne den Reisenden, ohne Blockierte)
    func weiterleitKandidaten(_ x: FremdeAnkuendigung) -> [String] {
        FreundeModell.shared.kreis.freunde.filter { $0 != x.von && !Sicherheit.shared.istBlockiert($0) }
    }

    /// je Freund eine Kopie mit via + Eintrag im Verzeichnis des Reisenden; einzeln (Regel-Nachschlagungen je Kopie).
    /// Schlägt fehl, wenn der Freund sie schon hat (Regel legt nur neu an) – zählt dann als „hatte sie schon“.
    @discardableResult
    func weiterleiten(_ x: FremdeAnkuendigung, an liste: [String]) async -> (ok: Int, schon: Int, fehler: Int) {
        guard !Beispielschutz.gesperrt() else { return (0, 0, 0) }
        guard x.teilbar, !ich.isEmpty else { return (0, 0, liste.count) }
        let me = ich
        let d = x.weiterleitKopie(ich: me, name: meinName).mapValues(\.firestore)
        let jetzt = Int64(Date().timeIntervalSince1970 * 1000)
        var ok = 0, schon = 0, fehler = 0
        for u in liste {
            let b = db.batch()
            b.setData(d, forDocument: eingangRef(u).document(x.schluessel))
            b.setData(["via": me, "vian": String(meinName.prefix(80)), "rcp": u, "pid": x.pid, "at": jetzt], forDocument: fwRef(x.von).document("\(x.pid)_\(u)"))
            do {
                try await b.commit()
                ok += 1
            } catch let e as NSError where e.domain == FirestoreErrorDomain && e.code == FirestoreErrorCode.Code.permissionDenied.rawValue {
                schon += 1   // die Regel lässt eine Ankündigung je Person nur einmal zu
            } catch {
                fehler += 1  // z. B. Netz weg: nicht als „Gesendet“ merken, sonst ließe es sich nicht wiederholen
                continue
            }
            weitergeleitetAn[x.schluessel, default: []].insert(u)
        }
        return (ok, schon, fehler)
    }

    nonisolated static func weiterleitText(ok: Int, schon: Int, fehler: Int) -> String {
        var t: [String] = []
        if ok > 0 { t.append("An \(ok) \(ok == 1 ? "Freund" : "Freunde") weitergeleitet") }
        if schon > 0 { t.append(ok == 0 && fehler == 0 ? "Die gewählten Freunde haben sie schon" : "\(schon) \(schon == 1 ? "hatte" : "hatten") sie schon") }
        if fehler > 0 { t.append(ok == 0 && schon == 0 ? "Weiterleiten hat nicht geklappt" : "\(fehler) nicht gesendet") }
        return t.isEmpty ? "Weiterleiten hat nicht geklappt" : t.joined(separator: " · ")
    }

    /// In meiner Story teilen: an alle eigenen Freunde weiterleiten (damit sie Tipps schicken können) + eigene Story mit der Ankündigung
    /// (an.by = Reisender, fw:false = nicht weiter teilbar)
    func inStoryTeilen(_ x: FremdeAnkuendigung) async -> Bool {
        guard !Beispielschutz.gesperrt() else { return false }
        guard x.teilbar, !ich.isEmpty else { return false }
        await weiterleiten(x, an: weiterleitKandidaten(x))
        let me = ich
        let stunden = UserDefaults.standard.integer(forKey: "rp-stdur-\(me)") == 24 ? 24 : 48
        let ref = db.collection("stories").document(me).collection("items").document()
        let jetzt = Date().timeIntervalSince1970 * 1000
        let ablauf = jetzt + Double(stunden) * 3_600_000
        let exp = Timestamp(date: Date(timeIntervalSince1970: ablauf / 1000))
        let d: [String: Any] = [
            "by": me, "lv": "f", "at": Int64(jetzt), "tx": "", "exp": exp, "th": "", "pl": NSNull(), "tr": "", "name": meinName, "fw": false,
            "an": ["pid": x.pid, "z": String(x.ziel.prefix(200)), "from": x.start, "tt": x.ende, "msg": x.nachricht, "by": x.von, "byn": String(x.name.prefix(80))]
        ]
        let idx = db.collection("stidx").document(me)
        var l: [[String: Any]] = []
        if let alt = try? await idx.getDocument(), let liste = alt.data()?["l"] as? [[String: Any]] {
            l = liste.filter { StoryEintrag.ms($0["exp"]) > jetzt }
        }
        l.append(["s": ref.documentID, "exp": exp, "lv": "f"])
        let b = db.batch()
        b.setData(d, forDocument: ref)
        b.setData(["l": l], forDocument: idx)
        return (try? await b.commit()) != nil
    }

    /// Chat zu einer Ankündigung: mit Freunden normal, sonst als Anfrage (Chat-Dokument mit rq, Regeln 23). Liefert die Chat-Kennung.
    func chatAnfrage(mit u: String, pid: String, ziel: String, ueber: String = "", ueberName: String = "") async -> String? {
        if Beispielschutz.an { return Beispielschutz.text }
        guard !ich.isEmpty, !u.isEmpty, !Sicherheit.shared.istBlockiert(u) else { return nil }
        let cid = ChatKennung.zweier(ich, u)
        if FreundeModell.shared.kreis.freunde.contains(u) { return cid }
        let ref = db.collection("chats").document(cid)
        if let d = try? await ref.getDocument(), d.exists { return cid }
        var rq: [String: Any] = ["by": ich, "p": pid, "z": String(ziel.prefix(120))]
        if !ueber.isEmpty { rq["via"] = ueber; rq["vian"] = String(ueberName.prefix(80)) }
        let namen: [String: String] = [ich: meinName, u: ProfilLader.shared.name(u)]
        let daten: [String: Any] = ["members": [ich, u].sorted(), "names": namen, "at": Int64(Date().timeIntervalSince1970 * 1000), "rq": rq]
        return (try? await ref.setData(daten)) != nil ? cid : nil
    }

    // MARK: Ankündigung als Story (`anStory`/`anStoryDel`, Ferdinand 08.12.2026)

    /// Story mit Feld `an` (Ziel, Zeitraum, Nachricht) für dieselben Empfänger: Alle Freunde → f, mit Abonnenten → a, Auswahl → g (to)
    func storyAnlegen(_ x: Ankuendigung, empfaenger rcp: [String], vorschau: String) async {
        guard !Beispielschutz.an else { return }
        let me = ich
        let stunden = UserDefaults.standard.integer(forKey: "rp-stdur-\(me)") == 24 ? 24 : 48
        let ref = db.collection("stories").document(me).collection("items").document()
        let jetzt = Date().timeIntervalSince1970 * 1000
        let ablauf = jetzt + Double(stunden) * 3_600_000
        let exp = Timestamp(date: Date(timeIntervalSince1970: ablauf / 1000))
        let lv = x.wer == "sel" ? "g" : x.abonnenten ? "a" : "f"
        var d: [String: Any] = [
            "by": me, "lv": lv, "at": Int64(jetzt), "tx": "", "exp": exp, "th": vorschau, "pl": NSNull(), "tr": "", "name": meinName,
            "an": ["pid": x.id, "z": String(x.ziel.prefix(200)), "from": x.von, "tt": x.bis, "msg": x.nachricht]
        ]
        if lv == "g" { d["to"] = Array(rcp.prefix(200)) }
        if !x.teilen { d["fw"] = false }
        let idx = db.collection("stidx").document(me)
        var l: [[String: Any]] = []
        if let alt = try? await idx.getDocument(), let liste = alt.data()?["l"] as? [[String: Any]] {
            l = liste.filter { StoryEintrag.ms($0["exp"]) > jetzt }
        }
        l.append(["s": ref.documentID, "exp": exp, "lv": lv])
        let b = db.batch()
        b.setData(d, forDocument: ref)
        b.setData(["l": l], forDocument: idx)
        guard (try? await b.commit()) != nil else { return }
        try? await plaene().document(x.id).setData(["stid": ref.documentID], merge: true)
    }

    func storyLoeschen(_ x: Ankuendigung) async {
        guard !x.story.isEmpty else { return }
        await StoryVerwalten.loeschen(ich: ich, sid: x.story, reisen: [])
    }

    /// läuft die Story der Ankündigung noch?
    func storyLaeuft(_ x: Ankuendigung) -> Bool {
        !x.story.isEmpty && StoriesModell.shared.eigene.contains { $0.id == x.story }
    }
}
