import Foundation
import Observation
import SwiftUI
import UIKit
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

/// Ein offener Chat: die letzten 100 Nachrichten live (`chQ`), ältere beim Hochscrollen (`chOlder`),
/// dazu die gelesenen Stellen der anderen (`rdOthersWatch`), nur wenn ich selbst Lesebestätigungen an habe.
/// Die Regeln geben fremde Stellen nur frei, wenn beide an haben; verweigert = -1.
@Observable
final class GespraechModell {
    let cid: String
    private(set) var nachrichten: [ChatNachricht] = [] {
        // für die Suche in der Übersicht („Nachrichten“ aus dem geladenen Verlauf, wie CHMC der Web-App)
        // nur bei echter Änderung schreiben: `geladen` lesen die Zeilen der Übersicht hinter dem Chat (UngelesenZahl) – jedes
        // Schreiben baut sie neu, auch mit gleichem Inhalt (Hänger beim Öffnen, Ferdinand 20.12.2026)
        didSet {
            if ChatModell.shared.geladen[cid] != nachrichten { ChatModell.shared.geladen[cid] = nachrichten }
            stand &+= 1
            beitritte = ChatLogik.beitritte(nachrichten)
        }
    }
    /// wer laut Systemzeilen später dazukam (Haken alter Gruppennachrichten)
    @ObservationIgnored private(set) var beitritte: [String: Int64] = [:]
    /// ältere Nachrichten aus der dauerhaften Ablage, die noch NICHT im Verlauf stehen (Ferdinand 20.12.2026: Chat mit
    /// 537 gespeicherten Nachrichten fror beim Öffnen ein – alle auf einmal im LazyVStack, unten verankert, kam das erste
    /// Layout nie zu Ende, Watchdog 0x8BADF00D). Beim Öffnen stehen höchstens `ChatLogik.seite` Nachrichten im Verlauf,
    /// ältere kommen beim Hochscrollen seitenweise erst aus dieser Reserve, dann vom Server.
    @ObservationIgnored private var reserve: [ChatNachricht] = []
    /// alles, was dieses iPhone von dem Chat kennt (Reserve + Verlauf) – für die Suche im Chat
    var bekannt: [ChatNachricht] { reserve.isEmpty ? nachrichten : reserve + nachrichten }

    /// Verlauf aus Ablage/Zwischenspeicher setzen: nur die neuesten `ChatLogik.seite`, der Rest in die Reserve
    private func setzeBegrenzt(_ alle: [ChatNachricht]) {
        let t = ChatLogik.beimOeffnen(alle)
        reserve = t.reserve
        nachrichten = t.zeigen
    }

    /// zählt jede Änderung am Verlauf – Schlüssel für den Zeilen-Speicher der Ansicht (kein Neuaufbau beim Tippen)
    private(set) var stand = 0

    /// Nachrichten sofort durch neue Fassungen ersetzen (Für alle löschen: Hinweis gleich zeigen, auch in der Vorschau
    /// ohne Firebase; der Horcher bringt danach dieselbe Fassung bzw. bei Fehler wieder die alte)
    func ersetzen(_ neu: [ChatNachricht]) {
        guard !neu.isEmpty else { return }
        let je = Dictionary(neu.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        nachrichten = nachrichten.map { je[$0.id] ?? $0 }
    }

    /// Für alle Gelöschtes laut Chat-Dokument (`gel`): Was hier noch mit Inhalt liegt (Verlauf, Reserve, Ablage), beim Server nachsehen und
    /// durch den Hinweis ersetzen. Der Horcher meldet nur die neuesten 100 (Ferdinand 25.12.2026, Messenger-Punkt 25)
    func geloeschtesHolen(_ gel: [String: Int64]) {
        guard FirebaseStart.an, !gel.isEmpty else { return }
        let da = Dictionary(bekannt.map { ($0.id, $0.geloescht) }, uniquingKeysWith: { $1 })
        let ids = gel.keys.filter { id in
            !gelLaeuft.contains(id) && (da[id] == false || (ablage[id].map { ($0["del"] as? Bool) != true } ?? false))
        }
        guard !ids.isEmpty else { return }
        gelLaeuft.formUnion(ids)
        Task { [weak self, cid] in
            let weg = await ChatAbgleich.geloeschte(cid: cid, ids: ids)
            guard let self else { return }
            self.gelLaeuft.subtract(ids)
            var neu: [ChatNachricht] = []
            for id in weg {
                let von: String, at: Int64
                if let m = self.bekannt.first(where: { $0.id == id }) { von = m.von; at = m.at }
                else if let f = self.ablage[id] { von = f["from"] as? String ?? ""; at = ChatModell.ms(f["at"]) } else { continue }
                let f: [String: Any] = ["from": von, "at": at, "del": true]
                Self.inAblage(cid, id, f, self)
                neu.append(ChatNachricht(id: id, felder: f))
            }
            guard !neu.isEmpty else { return }
            let je = Dictionary(neu.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
            self.reserve = self.reserve.map { je[$0.id] ?? $0 }
            if self.nachrichten.contains(where: { je[$0.id] != nil && !$0.geloescht }) { self.ersetzen(neu) }
        }
    }
    @ObservationIgnored private var gelLaeuft: Set<String> = []

    private(set) var laedt = true
    private(set) var fehler: String?
    private(set) var aeltereMoeglich = true
    private(set) var laedtAeltere = false
    private(set) var gelesenVon: [String: Int64] = [:]
    /// Lesezeitpunkte je Person (`rd/{uid}.h`), auch die eigenen – für die Lesezeit je Nachricht (19.12.2026)
    private(set) var lesezeiten: [String: [Int64]] = [:]

    /// eigene Nachrichten, die der Server noch nicht hat (Postausgang mit Uhr, Speicherkonzept 17.12.2026)
    private(set) var wartend: Set<String> = []
    /// dauerhafte Ablage auf dem iPhone (ChatAblage): jede einmal gesehene Nachricht, id → Felder
    @ObservationIgnored private var ablage: [String: [String: Any]] = [:]
    @ObservationIgnored private var ablageGeladen = false
    @ObservationIgnored private var ablageSichern: Task<Void, Never>?
    /// seit dem letzten Sichern geänderte Nachrichten (nur diese werden in die Ablage übernommen)
    @ObservationIgnored private var ablageNeu: Set<String> = []
    /// bis hier liegt der Verlauf lückenlos in der Ablage (`ChatAblage.lueckenlosBis`)
    @ObservationIgnored private var lueckenlos: Int64 = 0
    @ObservationIgnored private var horcher: ListenerRegistration?
    /// Verlaufs-Horcher nach einem Lesefehler tot, neue Anmeldung steht aus
    @ObservationIgnored private var unterbrochen = false
    @ObservationIgnored private var rdHorcher: [String: ListenerRegistration] = [:]
    /// gelesene Nachrichten je Dokument (nur Geänderte neu lesen)
    @ObservationIgnored private var gelesenJe: [String: ChatNachricht] = [:]

    /// Bildvergleich (Vorschau): feste Nachrichten je Chat, ohne Firebase
    static var vorschau: [String: [ChatNachricht]] = [:]
    /// Vorschau/Oberflächentests: „ältere“ Nachrichten, die beim Hochscrollen nachkommen (prüft, dass nichts springt)
    static var vorschauAeltere: [String: [ChatNachricht]] = [:]
    /// Vorschau/Oberflächentests: Verlauf, wie er aus der dauerhaften Ablage käme (wird beim Öffnen begrenzt)
    static var vorschauAblage: [String: [ChatNachricht]] = [:]
    /// Vorschau/Oberflächentests: Nachricht, die nach `nach` Sekunden „eintrifft“ wie über den Horcher (Tastatur-Fall 9, 25.12.2026)
    static var vorschauSpaeter: [String: (nach: Double, nachricht: ChatNachricht)] = [:]
    /// Vorschau/Oberflächentests: Verlauf kommt erst nach `x` Sekunden (wie vom Server), Ladekreis davor – damit greifen
    /// „Neue Nachrichten“ und der Sprung aus einer Mitteilung wie in der App (beide hängen am Ende des Ladens)
    static var vorschauVerzoegert: [String: Double] = [:]

    init(cid: String) {
        self.cid = cid
        if let v = Self.vorschau[cid], Self.vorschauVerzoegert[cid] == nil { nachrichten = v; laedt = false; aeltereMoeglich = Self.vorschauAeltere[cid] != nil }
        // Vorschau „gespeicherter langer Verlauf“ (Oberflächentest testLangerVerlaufOeffnet): wie die Ablage beim Start
        // ohne didSet (`_nachrichten`): init läuft bei jedem Neuaufbau der Chat-Ziel-Hülle, ein Schreiben in ChatModell.geladen
        // machte den body ungültig → endloser Neuaufbau (Mac-Prüfung 20.12.2026)
        if let v = Self.vorschauAblage[cid] {
            let t = ChatLogik.beimOeffnen(v)
            reserve = t.reserve; _nachrichten = t.zeigen; laedt = false; aeltereMoeglich = !reserve.isEmpty
        }
    }

    var msgs: CollectionReference {
        Firestore.firestore().collection("chats").document(cid).collection("msgs")
    }

    func starten() {
        if !FirebaseStart.an, let x = Self.vorschauVerzoegert[cid], let v = Self.vorschau[cid], laedt {
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(x))
                self?.nachrichten = v
                self?.laedt = false
            }
        }
        // Nachricht kommt `nach` Sekunden NACH dem Antippen des Felds (Tastatur-Meldung von iOS), nicht ab dem Start:
        // der Simulator braucht für den Start unterschiedlich lang (Mac-Lauf 25.12.: „kam zu früh“)
        if !FirebaseStart.an, Self.vorschauSpaeter[cid] != nil {
            _ = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated {
                    guard let self, let s = Self.vorschauSpaeter.removeValue(forKey: self.cid) else { return }
                    Task { @MainActor [weak self] in
                        try? await Task.sleep(for: .seconds(s.nach))
                        self?.nachrichten.append(s.nachricht)
                    }
                }
            }
        }
        if unterbrochen { horcher?.remove(); horcher = nil; unterbrochen = false }
        guard FirebaseStart.an, horcher == nil else { return }
        // Wieder geöffneter Chat: zuletzt geladenen Verlauf sofort zeigen, der Horcher gleicht danach ab (kein Ladekreis)
        if nachrichten.isEmpty, let alt = ChatModell.shared.geladen[cid], !alt.isEmpty {
            setzeBegrenzt(alt)
            laedt = false
        }
        // Dauerhafte Ablage (Speicherkonzept 17.12.2026): alles, was dieses iPhone je gesehen hat, sofort zeigen –
        // auch ältere Nachrichten, die der Server nicht mehr hat
        if !ablageGeladen {
            ablageGeladen = true
            ablage = ChatAblage.lesen(cid)
            lueckenlos = ChatAblage.lueckenlosBis(cid)
            if !ablage.isEmpty {
                let ids = Set(bekannt.map(\.id))
                let dazu = ablage.filter { !ids.contains($0.key) }.map { ChatNachricht(id: $0.key, felder: $0.value) }
                if !dazu.isEmpty {
                    setzeBegrenzt(bekannt + dazu)
                }
                laedt = false
            }
        }
        // wartende Fotoalben dieses Chats aus dem Postausgang (nach Neustart der App)
        postausgangWiederherstellen()
        let offen = Date()
        horcher = msgs.order(by: "at").limit(toLast: ChatLogik.seite).dauerhaft(mitMetadaten: true) { [weak self] s, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                if self.laedt {   // Messpunkt (Leistung/Vorladen.swift): wie lange bis zum ersten Verlauf
                    Vorladen.log.info("Chat-Verlauf da nach \(Int(Date().timeIntervalSince(offen) * 1000)) ms, aus Zwischenspeicher: \(s?.metadata.isFromCache == true)")
                }
                self.laedt = false
                if let f {
                    // ein Horcher ist nach einem Fehler tot: `dauerhaft` meldet ihn neu an, `starten` (Chat erneut geöffnet) sofort
                    self.unterbrochen = true
                    self.gelesenJe = [:]
                    self.fehler = "Nachrichten konnten nicht geladen werden (\((f as NSError).code))."
                    return
                }
                self.fehler = nil
                self.unterbrochen = false
                let docs = s?.documents ?? []
                let wartet = Set(docs.filter { $0.metadata.hasPendingWrites }.map(\.documentID))
                if wartet != self.wartend { self.wartend = wartet }
                // schließt das Fenster an den lückenlosen Teil an (oder ist es der ganze Chat), reicht er jetzt bis zur neuesten Nachricht
                if s?.metadata.isFromCache == false, wartet.isEmpty,
                   let bis = ChatLogik.lueckenlos(bisher: self.lueckenlos, fenster: docs.map { ChatModell.ms($0.data()["at"]) }) { self.lueckenlos = bis }
                self.merken(docs)
                // nur geänderte Nachrichten neu lesen (vorher alle 100 bei jeder Reaktion und jeder Metadaten-Meldung)
                for a in s?.documentChanges ?? [] {
                    let id = a.document.documentID
                    self.gelesenJe[id] = a.type == .removed ? nil : ChatNachricht(id: id, felder: a.document.data())
                }
                let neu = docs.map { d in self.gelesenJe[d.documentID] ?? ChatNachricht(id: d.documentID, felder: d.data()) }
                // nur der Server weiß, ob es ältere gibt – der Zwischenspeicher hält oft nur wenige Nachrichten
                let ausSpeicher = s?.metadata.isFromCache ?? true
                if !ausSpeicher && neu.count < ChatLogik.seite && self.reserve.isEmpty { self.aeltereMoeglich = false }
                // mehr als eine Seite neuer Nachrichten: der alte Verlauf schließt nicht an → Lücke füllen
                if !ausSpeicher, let l = ChatLogik.luecke(alt: self.nachrichten, neu: neu) {
                    self.lueckeFuellen(nach: l.nach, vor: l.vor, neu: neu)
                }
                let zusammen = ChatLogik.zusammenfuehren(alt: self.nachrichten, neu: neu)
                // angekommene Foto-Nachricht löst ihre wartende Blase ab – ohne Bewegung, an derselben Stelle
                let erledigt = ChatLogik.angekommen(self.ausstehend.map(\.id), in: neu.map(\.id))
                if !erledigt.isEmpty {
                    var t = Transaction(); t.disablesAnimations = true
                    withTransaction(t) {
                        self.nachrichten = zusammen
                        self.ausstehend.removeAll { erledigt.contains($0.id) }
                    }
                    return
                }
                // nur Metadaten geändert (z. B. Uhr → gesendet): Verlauf nicht neu setzen
                if zusammen == self.nachrichten { return }
                // neue Nachricht unten (eigene oder fremde): sanft einblenden statt hart einsetzen (Ferdinand 16.12.:
                // „unflüssige Übergänge“); erstes Laden und ältere Nachrichten oben bleiben ohne Bewegung
                let nurUntenDazu = !self.nachrichten.isEmpty && zusammen.count > self.nachrichten.count
                    && zusammen.first?.id == self.nachrichten.first?.id
                if nurUntenDazu {
                    withAnimation(.smooth(duration: 0.25)) { self.nachrichten = zusammen }
                } else {
                    self.nachrichten = zusammen
                }
            }
        }
    }

    /// Verlaufslücke (mehr als eine Seite neuer Nachrichten seit dem letzten Öffnen): sofort nur das neue Fenster zeigen, das
    /// Fehlende im Hintergrund in Ablage und Reserve holen. Bis dahin (oder ohne Netz) lädt Hochscrollen lückenlos vom Server.
    private func lueckeFuellen(nach: Int64, vor: Int64, neu: [ChatNachricht]) {
        let alt = bekannt.filter { $0.at <= nach }
        reserve = []
        aeltereMoeglich = true
        nachrichten = neu
        Task { [weak self] in
            guard let anfrage = self?.msgs.whereField("at", isLessThan: vor).order(by: "at").limit(to: 300) else { return }
            var ab = nach
            var dazu: [ChatNachricht] = []
            for _ in 0..<20 {
                guard let s = try? await anfrage.start(after: [ab]).getDocuments(source: .server), let self else { return }
                self.merken(s.documents)
                dazu += s.documents.map { ChatNachricht(id: $0.documentID, felder: $0.data()) }
                guard s.documents.count == 300, let l = dazu.last, l.at > ab else { break }
                ab = l.at
            }
            guard let self, let erste = self.nachrichten.first else { return }
            // inzwischen von Hand hochgescrollt: nur, was davor liegt
            let ids = Set(self.nachrichten.map(\.id))
            self.reserve = (alt + dazu).filter { $0.at <= erste.at && !ids.contains($0.id) }
        }
    }

    /// Ältere Nachrichten vor der ersten geladenen; `bisZu` (Sprung zu einem Treffer): liegt sie auf dem Gerät, gleich bis dorthin
    func aeltereLaden(bisZu ziel: String? = nil) async {
        // zuerst aus der Reserve (Ablage auf dem iPhone): sofort, ohne Server
        if !reserve.isEmpty, !laedtAeltere {
            let bis = ziel.flatMap { z in reserve.firstIndex { $0.id == z } }.map { reserve.count - $0 + 20 } ?? 0
            let n = min(max(ChatLogik.seite, bis), reserve.count)
            let alt = Array(reserve.suffix(n))
            reserve.removeLast(n)
            let ids = Set(nachrichten.map(\.id))
            let dazu = alt.filter { !ids.contains($0.id) }
            if !dazu.isEmpty { nachrichten = dazu + nachrichten }
            if reserve.isEmpty && !FirebaseStart.an { aeltereMoeglich = Self.vorschauAeltere[cid] != nil }
            return
        }
        if !FirebaseStart.an, aeltereMoeglich, !laedtAeltere, let alt = Self.vorschauAeltere[cid] {
            laedtAeltere = true
            try? await Task.sleep(for: .milliseconds(600))
            nachrichten = alt + nachrichten
            aeltereMoeglich = false
            laedtAeltere = false
            return
        }
        guard FirebaseStart.an, aeltereMoeglich, !laedtAeltere, let erste = nachrichten.first else { return }
        laedtAeltere = true
        defer { laedtAeltere = false }
        do {
            let s = try await msgs.order(by: "at").end(before: [erste.at]).limit(toLast: ChatLogik.seite).getDocuments()
            merken(s.documents)
            let alt = s.documents.map { ChatNachricht(id: $0.documentID, felder: $0.data()) }
            if alt.count < ChatLogik.seite && !s.metadata.isFromCache { aeltereMoeglich = false }
            let ids = Set(nachrichten.map(\.id))
            let dazu = alt.filter { !ids.contains($0.id) }
            if !dazu.isEmpty { nachrichten = dazu + nachrichten }
        } catch {
            // nächster Versuch beim nächsten Hochscrollen
        }
    }

    /// Nachrichten in die dauerhafte Ablage übernehmen (neuester Stand je Nachricht, z. B. Reaktionen, Stimmen);
    /// gespeichert wird gebündelt nach 1,5 s im Hintergrund. Eigene, noch nicht bestätigte Nachrichten NIE ablegen: lehnt der
    /// Server sie ab, stünde sie sonst für immer nur auf diesem iPhone im Verlauf (Nachtprüfung 25.12.2026)
    private func merken(_ docs: [QueryDocumentSnapshot]) {
        guard !docs.isEmpty else { return }
        var geaendert = false
        for d in docs where !d.metadata.hasPendingWrites {
            ablage[d.documentID] = ChatAblage.felderSicher(d.data())
            ablageNeu.insert(d.documentID)
            geaendert = true
        }
        guard geaendert else { return }
        ablageSichern?.cancel()
        ablageSichern = Task { [cid, weak self] in
            try? await Task.sleep(for: .seconds(1.5))
            guard !Task.isCancelled, let self else { return }
            let neu = self.ablage.filter { self.ablageNeu.contains($0.key) }
            self.ablageNeu = []
            guard let daten = try? JSONSerialization.data(withJSONObject: neu) else { return }
            let bis = self.lueckenlos
            await Task.detached(priority: .utility) { ChatAblage.zusammenfuehren(cid, daten: daten, lueckenlosBis: bis) }.value
        }
    }

    /// Suche im Chat: immer im ganzen Verlauf (Ferdinand 25.12.2026). Fehlt auf dem Gerät noch etwas, erst holen, dann in die Reserve.
    /// true = es kam etwas dazu
    func ganzHolen(letzte: Int64) async -> Bool {
        guard FirebaseStart.an, !Beispielschutz.an else { return false }
        await ChatAbgleich.shared.nachrichten(cid: cid, letzte: letzte)
        let ids = Set(bekannt.map(\.id))
        let cid = self.cid
        let dazu = await Task.detached(priority: .userInitiated) {
            ChatAblage.lesen(cid).filter { !ids.contains($0.key) }.map { ChatNachricht(id: $0.key, felder: $0.value) }.sorted { $0.at < $1.at }
        }.value
        // inzwischen Geladenes nicht doppelt; nur was vor dem gezeigten Verlauf liegt
        let jetzt = Set(bekannt.map(\.id))
        guard let erste = nachrichten.first else { return false }
        let alt = dazu.filter { !jetzt.contains($0.id) && $0.at <= erste.at }
        guard !alt.isEmpty else { return false }
        reserve = (reserve + alt).sorted { $0.at == $1.at ? $0.id < $1.id : $0.at < $1.at }
        return true
    }

    /// Eine Nachricht sofort dauerhaft ablegen (auch wenn der Chat inzwischen zu ist, dann ist `g` nil)
    static func inAblage(_ cid: String, _ id: String, _ felder: [String: Any], _ g: GespraechModell?) {
        let f = ChatAblage.felderSicher(felder)
        g?.ablage[id] = f
        guard let daten = try? JSONSerialization.data(withJSONObject: [id: f]) else { return }
        Task.detached(priority: .utility) { ChatAblage.zusammenfuehren(cid, daten: daten) }
    }

    /// Gelesene Stellen der anderen beobachten (nur bei eigenen Lesebestätigungen an)
    func lesestellen(mitglieder: [String], ich: String, an: Bool) {
        guard FirebaseStart.an else { return }
        // auch die eigene Stelle (immer lesbar): Lesezeit fremder Nachrichten beim Wischen nach links
        var gewollt: Set<String> = an ? Set(mitglieder.filter { $0 != ich }) : []
        if !ich.isEmpty { gewollt.insert(ich) }
        for (u, h) in rdHorcher where !gewollt.contains(u) {
            h.remove()
            rdHorcher[u] = nil
            gelesenVon[u] = nil
            lesezeiten[u] = nil
        }
        let rd = Firestore.firestore().collection("chats").document(cid).collection("rd")
        for u in gewollt where rdHorcher[u] == nil {
            rdHorcher[u] = rd.document(u).addSnapshotListener { [weak self] d, f in
                MainActor.assumeIsolated {
                    guard let self else { return }
                    if f != nil { self.gelesenVon[u] = -1; self.lesezeiten[u] = nil; return }
                    self.gelesenVon[u] = ChatModell.ms(d?.data()?["r"])
                    self.lesezeiten[u] = ((d?.data()?["h"] as? [Any]) ?? []).map { ChatModell.ms($0) }.filter { $0 > 0 }.sorted()
                }
            }
        }
    }

    func stoppen() {
        horcher?.remove()
        horcher = nil
        gelesenJe = [:]
        rdHorcher.values.forEach { $0.remove() }
        rdHorcher = [:]
    }

    func nachricht(_ id: String) -> ChatNachricht? { nachrichten.first { $0.id == id } }

    // MARK: Senden (Freigabe Ferdinand 13.12.2026)

    private(set) var sendeFehler: String?
    @ObservationIgnored private var tippenAt: Int64 = 0

    var chatRef: DocumentReference { Firestore.firestore().collection("chats").document(cid) }

    /// Text senden: Chat-Dokument (at, last, typ) und Nachricht in einem Schritt (`chCommit`).
    /// Die Nachricht erscheint sofort (Firestore zeigt eigene Schreibvorgänge vorab); scheitert es, kommt der Text zurück.
    /// `merken`: steht bis zur Antwort des Servers im Verlauf-Speicher für nicht Gesendetes (übersteht einen Neustart); `kennung`: erneuter Versuch
    func senden(text: String, antwortAuf: ChatNachricht?, ich: String, meinName: String, partner: String, partnerName: String,
                merken: Bool = false, kennung: String? = nil) async -> Bool {
        let t = ChatSenden.bereinigt(text)
        guard !t.isEmpty, !ich.isEmpty else { return false }
        let at = ChatLogik.jetztMs()
        tippenAt = 0
        // Beispielreise (Rundgang): Nachricht nur auf dem iPhone zeigen
        if Beispielschutz.an {
            nachrichten.append(ChatNachricht(id: "bsp_\(at)", felder: ChatSenden.textNachricht(von: ich, text: t, at: at, antwortAuf: antwortAuf)))
            return true
        }
        let erw = ChatModell.shared.erwaehnungen(cid, text: t)
        let b = Firestore.firestore().batch()
        b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                        at: at, letzteText: t, erwaehnt: erw), forDocument: chatRef, merge: true)
        let neu = kennung.map { msgs.document($0) } ?? msgs.document()
        b.setData(ChatSenden.textNachricht(von: ich, text: t, at: at, antwortAuf: antwortAuf, erwaehnt: erw), forDocument: neu)
        if merken { unterwegs(.init(id: neu.documentID, text: t, antwortAuf: antwortAuf, at: at, laeuft: true)) }
        do {
            try await b.commit()
            sendeFehler = nil
            if merken { gesendet(neu.documentID) }
            if ChatLogik.jetztMs() - at >= 8000 {
                Self.spaetRaus(neu, chat: chatRef) { ChatSenden.chatFelder(cid: self.cid, ich: ich, meinName: meinName, partner: partner,
                                                                           partnerName: partnerName, at: $0, letzteText: t, erwaehnt: erw) }
            }
            return true
        } catch {
            sendeFehler = (error as NSError).code == FirestoreErrorCode.Code.permissionDenied.rawValue
                ? "Nicht gesendet: keine Berechtigung" : "Nicht gesendet. Bitte erneut versuchen."
            if merken { nichtGesendet(neu.documentID) }
            return false
        }
    }

    /// Funkloch: Die Nachricht ging erst mit dem Netz raus, trug aber die Uhrzeit vom Tippen. Hatte die andere Person inzwischen gelesen, galt
    /// sie dort sofort als gelesen (kein Zähler, blaue Haken). Darum zählt der Zeitpunkt des Rausgehens; mehrere behalten ihre Reihenfolge
    /// (wie Web `chSpaet`, Nachtprüfung 25.12.2026).
    private static var spaetZuletzt: Int64 = 0
    static func spaetRaus(_ nachricht: DocumentReference, chat: DocumentReference, felder: (Int64) -> [String: Any]) {
        guard !Beispielschutz.an else { return }
        spaetZuletzt = max(ChatLogik.jetztMs(), spaetZuletzt + 1)
        let b = Firestore.firestore().batch()
        b.updateData(["at": spaetZuletzt], forDocument: nachricht)
        b.setData(felder(spaetZuletzt), forDocument: chat, merge: true)
        b.commit { _ in }
    }

    func setzeFehler(_ error: Error, was: String) {
        let ns = error as NSError
        if ns.domain == FirestoreErrorDomain && ns.code == FirestoreErrorCode.Code.permissionDenied.rawValue
            || ns.domain == StorageErrorDomain && ns.code == StorageErrorCode.unauthorized.rawValue {
            sendeFehler = "\(was) nicht gesendet: keine Berechtigung"
        } else {
            sendeFehler = "\(was) nicht gesendet. Bitte erneut versuchen."
        }
    }

    func setzeText(_ t: String?) { sendeFehler = t }
    /// Kennung der zuletzt mit `sendenRoh` gesendeten Nachricht (Platzhalter merkt sich seine Abstimmung)
    @ObservationIgnored private(set) var zuletztGesendet: String?

    /// Nicht gesendete Nachrichten (CHFAIL der Web-App): bleiben blass mit rotem „!“ im Verlauf, Antippen sendet erneut.
    /// Sprachnachrichten und PDFs stehen schon während des Hochladens da (`laeuft`), damit sie ohne Netz nicht unsichtbar warten.
    /// Liegt auf dem Gerät und übersteht einen Neustart (Ferdinand 25.12.2026, ChatNichtGesendet.swift).
    struct Fehlgeschlagen: Identifiable {
        struct Ton { let datei: URL; let dauer: Double; let welle: String }
        /// bei Sprachnachrichten die Kennung der späteren Nachricht (steht sie im Verlauf, verschwindet diese Blase)
        var id = UUID().uuidString
        let text: String
        let antwortAuf: ChatNachricht?
        let at: Int64
        var ton: Ton?
        var pdf: NichtGesendet.Pdf?
        /// Abstimmung, Ort, Kontakt, Reise … als fertige Nachricht
        var roh: NichtGesendet.Roh?
        var laeuft = false
    }
    /// liegt im ChatModell und auf dem Gerät: überlebt das Verlassen des Chats und das Beenden der App
    var fehlgeschlagen: [Fehlgeschlagen] {
        get { ChatModell.shared.fehlgeschlagen[cid] ?? [] }
        set {
            ChatModell.shared.fehlgeschlagen[cid] = newValue.isEmpty ? nil : newValue
            ChatModell.shared.nichtGesendetSichern()
        }
    }
    /// noch zu zeigende Blasen (ohne die, deren Nachricht schon im Verlauf steht)
    var offeneFehlgeschlagene: [Fehlgeschlagen] {
        let l = fehlgeschlagen
        // Texte usw. zeigt Firestore während des Sendens selbst (mit Uhr)
        return l.isEmpty ? l : l.filter { !($0.laeuft && $0.ton == nil && $0.pdf == nil) && nachricht($0.id) == nil }
    }

    /// Eintrag anlegen bzw. beim erneuten Versuch an seiner Stelle ersetzen
    func unterwegs(_ f: Fehlgeschlagen) {
        if let i = fehlgeschlagen.firstIndex(where: { $0.id == f.id }) { fehlgeschlagen[i] = f } else { fehlgeschlagen.append(f) }
    }
    func gesendet(_ id: String) { fehlgeschlagen.removeAll { $0.id == id } }
    func nichtGesendet(_ id: String) {
        if let i = fehlgeschlagen.firstIndex(where: { $0.id == id }) { fehlgeschlagen[i].laeuft = false }
        // vom Server abgelehnt: war es die einzige Nachricht, bliebe sie sonst als scheinbar gesendet im Verlauf stehen
        if nachricht(id) != nil { nachrichten.removeAll { $0.id == id } }
    }

    /// Fotos, die gerade hochladen (WhatsApp-Art, Ferdinand 17.12.2026): stehen sofort mit Ladekreis im Verlauf
    struct Ausstehend: Identifiable {
        struct Ziel { let ich, meinName, partner, partnerName: String }
        /// Kennung der späteren Nachricht (vorher vergeben, damit die fertige Nachricht die Blase ablöst)
        var id: String { nachricht }
        let nachricht: String
        var dateien: [String]
        let fotos: [EntwurfFoto]
        let text: String
        let antwortAuf: ChatNachricht?
        let ziel: Ziel
        var anteile: [Double] = []
        var fehler = false
        /// Gesamtfortschritt nach Dateigröße
        var fortschritt: Double { ChatSenden.fortschritt(anteile, gewichte: fotos.map(\.jpeg.count)) }
        /// Bilder im Format der fertigen Nachricht (gleiches Raster vor und nach dem Hochladen)
        var album: [AlbumBild] {
            fotos.enumerated().map { i, f in
                AlbumBild(id: i < dateien.count ? dateien[i] : "\(i)", vorschau: f.vorschauURL,
                          breite: Double(f.breite), hoehe: Double(f.hoehe), imSpeicher: true)
            }
        }
    }
    var ausstehend: [Ausstehend] = []
    @ObservationIgnored var aufgaben: [String: Task<Void, Never>] = [:]

    /// Reaktion setzen/ändern; gleiche erneut = entfernen (`chReact`, Regeln: nur der eigene Eintrag in rx)
    func reagieren(_ m: ChatNachricht, emoji: String, ich: String) {
        // Vorschau/Tests ohne Firebase: nichts schreiben (Firestore.firestore() bricht sonst ab – Absturz Sammellauf 17.12.2026)
        guard FirebaseStart.an else { return }
        let neu = ChatSenden.reaktion(alt: m.reaktionen[ich], neu: emoji)
        msgs.document(m.id).updateData(["rx.\(ich)": neu])
        // Hinweis für die Person, deren Nachricht es ist (wie Web chEvSend): ev im Chat-Dokument, das alle Geräte beobachten
        if let ev = ChatEreignis.reaktion(auf: m, emoji: neu, ich: ich, at: ChatLogik.jetztMs()) {
            chatRef.updateData(["ev": ev])
        }
    }

    /// „Tippt …“: höchstens alle 4 s `typ.{uid}` = jetzt, leer = 0 (`chTypPing`/`chTypStop`)
    func tippen(_ text: String, ich: String) {
        guard FirebaseStart.an, !ich.isEmpty else { return }
        if text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { tippenStopp(ich: ich); return }
        let jetzt = ChatLogik.jetztMs()
        guard jetzt - tippenAt >= ChatSenden.tippenAbstand else { return }
        tippenAt = jetzt
        chatRef.updateData(["typ.\(ich)": jetzt])
    }

    func tippenStopp(ich: String) {
        guard FirebaseStart.an, tippenAt > 0, !ich.isEmpty else { return }
        tippenAt = 0
        chatRef.updateData(["typ.\(ich)": 0])
    }
}

// MARK: - Abstimmungen und geteilte Inhalte (Freigabe Ferdinand 13.12.2026 15:24)

extension GespraechModell {
    /// beliebige Nachricht mit Chat-Dokument in einem Schritt senden (`chCommit`)
    func sendenRoh(_ nachricht: [String: Any], letzteText: String, ort: String = "", ich: String, meinName: String,
                   partner: String, partnerName: String, merken: Bool = false, kennung: String? = nil) async -> Bool {
        guard !ich.isEmpty else { return false }
        if Beispielschutz.an { setzeText(Beispielschutz.text); return false }
        let at = (nachricht["at"] as? Int64) ?? ChatLogik.jetztMs()
        var m = nachricht
        m["at"] = at
        m["from"] = ich
        let b = Firestore.firestore().batch()
        b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                        at: at, letzteText: letzteText, ort: ort), forDocument: Firestore.firestore().collection("chats").document(cid), merge: true)
        let ref = kennung.map { msgs.document($0) } ?? msgs.document()
        b.setData(m, forDocument: ref)
        if merken, let d = try? JSONSerialization.data(withJSONObject: ChatAblage.felderSicher(nachricht)) {
            unterwegs(.init(id: ref.documentID, text: "", antwortAuf: nil, at: at, roh: .init(felder: d, letzte: letzteText, ort: ort), laeuft: true))
        }
        do {
            try await b.commit()
            setzeText(nil)
            if merken { gesendet(ref.documentID) }
            zuletztGesendet = ref.documentID
            return true
        } catch {
            setzeFehler(error, was: "Nachricht")
            if merken { nichtGesendet(ref.documentID); setzeText(nil) }
            return false
        }
    }

    /// Stimme umschalten (`chVote`): nur der eigene Eintrag `pv.{uid}`
    func abstimmen(_ m: ChatNachricht, schluessel: String, ich: String) {
        guard FirebaseStart.an else { return }
        guard let u = m.umfrage, !u.beendet, !ich.isEmpty else { return }
        let a = u.umschalten(ich: ich, schluessel)
        Firestore.firestore().collection("chats").document(cid).collection("msgs").document(m.id)
            .updateData(["pv.\(ich)": u.speicherWert(a)]) { [weak self] f in
                guard f != nil else { return }
                MainActor.assumeIsolated { self?.setzeText("Stimme nicht gespeichert") }
            }
        // Hinweis für die Person, die gefragt hat (wie Web chVote)
        if let ev = ChatEreignis.stimme(zu: m, antworten: a, ich: ich, at: ChatLogik.jetztMs()) {
            chatRef.updateData(["ev": ev])
        }
    }

    /// Beenden darf, wer sie gestellt hat (bei Platzhalter-Abstimmungen alle Mitreisenden)
    func umfrageBeenden(_ m: ChatNachricht) {
        guard FirebaseStart.an else { return }
        Firestore.firestore().collection("chats").document(cid).collection("msgs").document(m.id).updateData(["poll.end": true])
    }
}
