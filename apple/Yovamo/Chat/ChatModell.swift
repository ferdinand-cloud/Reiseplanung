import Foundation
import Observation
import FirebaseFirestore
import YovamoKern

/// Chat-Übersicht live wie `chWatch` in der Web-App:
/// `chats` mit `members` enthält mich, dazu die eigene gelesene Stelle (`chread/{uid}`, privat)
/// und die persönlichen Einstellungen (`chcfg/{uid}/c`). Profil-Schalter Lesebestätigungen aus `profiles/{uid}.pv.rd`.
/// Geschrieben wird nur die eigene Lese-/Zustell-Stelle wie in der Web-App (Freigabe Ferdinand 13.12.2026).
@Observable
final class ChatModell {
    /// eine Instanz für Chat-Reiter, Reisechat aus der Reise und „An Chat senden“
    /// eigene Fassung für die Beispielreise im Rundgang, damit sich ihre Daten nie mit dem Konto mischen (Beispielschutz)
    static var shared: ChatModell { Beispielschutz.an ? beispiel : echt }
    private static let echt = ChatModell()
    private static let beispiel = ChatModell()
    private(set) var chats: [Chat] = [] { didSet { zahlNeu() } }
    private(set) var gelesen: [String: Int64] = [:] { didSet { zahlNeu() } }
    private(set) var einstellungen: [String: ChatEinstellung] = [:] { didSet { zahlNeu() } }
    /// sofort sichtbare eigene Änderung, bis der Server sie bestätigt
    var lokal: [String: ChatEinstellung] = [:] { didSet { zahlNeu() } }
    /// Zahl am Reiter „Chats“ als eigener Wert: die Leiste (ganzes App-Gerüst) hängt nur an dieser Zahl,
    /// nicht an der ganzen Chatliste – sonst rechnet jedes „schreibt …“ anderer die Leiste und die Karte neu
    private(set) var reiterZahl = 0
    private func zahlNeu() {
        let n = ungelesenAnzahl
        if n != reiterZahl { reiterZahl = n }
        PushAufraeumen.bald()   // Mitteilungen gelesener Chats weg, Zahl am App-Symbol (wie WhatsApp, Profil/PushAufraeumen.swift)
    }
    var hinweis: String?
    /// Geladener Verlauf je Chat (für die Nachrichtensuche der Übersicht)
    var geladen: [String: [ChatNachricht]] = [:]
    /// nicht gesendete Nachrichten je Chat (CHFAIL der Web-App); dazu auf dem Gerät, übersteht einen Neustart (ChatNichtGesendet.swift)
    var fehlgeschlagen: [String: [GespraechModell.Fehlgeschlagen]] = [:]
    /// Entwürfe je Chat (nur auf dem Gerät, ChatGesten.swift)
    var entwuerfe: [String: ChatEntwurf] = [:]
    /// gerade offener Chat (kein Hinweis-Banner für ihn). Beobachtet: die Sprachleiste oben erscheint, sobald man den
    /// Chat der laufenden Sprachnachricht verlässt (mit @ObservationIgnored kam sie nie, Ferdinand 16.12.2026)
    var offenerChat: String?

    @ObservationIgnored var abgeglichen: [String: String] = [:]
    private(set) var laedt = true
    /// eigene Lesestellen einmal geladen: erst dann sind „ungelesen“ und die Linie „Neue Nachrichten“ verlässlich (Kaltstart über Mitteilung)
    private(set) var gelesenDa = false
    private(set) var fehler: String?
    let personen = ChatPersonen()
    private(set) var ich = ""

    @ObservationIgnored private var horcher: [ListenerRegistration] = []
    /// neue Anmeldungen nach einem Lesefehler (höchstens fünf, bis zum Kontowechsel)
    @ObservationIgnored private var versuche = 0
    @ObservationIgnored private var zugestelltGeschrieben: [String: Int64] = [:]
    @ObservationIgnored private var gelesenJe: [String: Chat] = [:]

    var db: FirebaseFirestore.Firestore { Firestore.firestore() }

    func starten(uid: String) {
        guard FirebaseStart.an, uid != ich || horcher.isEmpty else { return }
        // gleiches Konto nach einem Lesefehler: Liste stehen lassen und nur neu anmelden
        if uid != ich {
            stoppen(ganz: !ich.isEmpty)
            ich = uid
            entwuerfe = ChatEntwurf.alle(ich: uid)
            nichtGesendetLaden()
        }
        laedt = chats.isEmpty
        // Postausgang dieses Kontos (nach einem Kontowechsel; beim Start stößt ihn ChatHinweisSchicht an)
        ChatPostausgangLauf.shared.abarbeiten()
        personen.beobachten([uid])
        horcher.append(db.collection("chats").whereField("members", arrayContains: uid).addSnapshotListener { [weak self] s, f in
            MainActor.assumeIsolated { self?.chatsGeladen(s, f) }
        })
        horcher.append(db.collection("chread").document(uid).addSnapshotListener { [weak self] d, f in
            MainActor.assumeIsolated {
                guard let self else { return }
                if f != nil { self.neuVerbinden() }
                for (k, v) in (d?.data()?["m"] as? [String: Any]) ?? [:] {
                    let at = Self.ms(v)
                    if at > (self.gelesen[k] ?? 0) { self.gelesen[k] = at }
                }
                if !self.gelesenDa { self.gelesenDa = true }
            }
        })
        horcher.append(db.collection("chcfg").document(uid).collection("c").addSnapshotListener { [weak self] s, _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                guard let s else { self.neuVerbinden(); return }
                var n: [String: ChatEinstellung] = [:]
                for d in s.documents { n[d.documentID] = ChatEinstellung(felder: d.data()) }
                self.einstellungen = n
                self.lokal = [:]
            }
        })
    }

    /// Horcher sind nach einem Fehler tot: freigeben und mit wachsendem Abstand neu anmelden (15 s, 45 s, 2 min, 5 min, 5 min; Web `fbNeu`).
    /// Das nächste Erscheinen der Chat-Seite (`starten`) meldet sie sofort neu an.
    private func neuVerbinden() {
        guard !horcher.isEmpty else { return }
        horcher.forEach { $0.remove() }
        horcher = []
        guard versuche < 5 else { return }
        versuche += 1
        let uid = ich
        let pause = min(300, 15 * pow(3, Double(versuche - 1)))
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(pause))
            guard let self, self.ich == uid, self.horcher.isEmpty else { return }
            self.starten(uid: uid)
        }
    }

    private func chatsGeladen(_ s: QuerySnapshot?, _ f: Error?) {
        laedt = false
        if let f {
            fehler = "Chats konnten nicht geladen werden (\((f as NSError).code))."
            neuVerbinden()
            return
        }
        fehler = nil
        // nur geänderte Chats neu lesen (vorher bei jeder Änderung alle Chats, Apple: Ergebnisse zwischenspeichern)
        for a in s?.documentChanges ?? [] {
            let id = a.document.documentID
            gelesenJe[id] = a.type == .removed ? nil : Chat(id: id, felder: a.document.data(), ich: ich)
        }
        let neu = (s?.documents ?? []).compactMap { gelesenJe[$0.documentID] }
        // nur bei echter Änderung neu setzen: sonst zeichnet jede Schreibbestätigung (z. B. eigenes „schreibt …“)
        // alle Ansichten neu, die `chats` lesen – Übersicht, Reiter-Zahl und jede Blase (Namen)
        guard neu != chats || chats.isEmpty else { return }
        chats = neu
        personen.beobachten(Set(chats.flatMap { $0.mitglieder }))
        zustellen()
        if s?.metadata.isFromCache == false || !chats.isEmpty { ChatHinweis.shared.pruefen(chats, modell: self) }
    }

    /// Bildvergleich (Vorschau): feste Chats ohne Firebase
    func vorschauFuellen(ich: String, chats: [Chat], gelesen: [String: Int64]) {
        self.ich = ich; self.chats = chats; self.gelesen = gelesen; laedt = false
    }

    /// Herunterziehen in der Übersicht: Chats einmal vom Server holen; die Horcher zeigen das Ergebnis (Liste zuckt nicht)
    func neuLaden() async {
        guard FirebaseStart.an, !ich.isEmpty else { return }
        _ = try? await db.collection("chats").whereField("members", arrayContains: ich).getDocuments(source: .server)
    }

    /// `ganz`: Konto gewechselt oder abgemeldet – auch Verlauf, Entwürfe und nicht Gesendetes verwerfen
    func stoppen(ganz: Bool = true) {
        horcher.forEach { $0.remove() }
        horcher = []
        ChatHinweis.shared.zuruecksetzen()
        personen.stoppen()
        chats = []
        gelesen = [:]
        einstellungen = [:]
        zugestelltGeschrieben = [:]
        gelesenJe = [:]
        gelesenDa = false
        versuche = 0
        ich = ""
        guard ganz else { return }
        // nichts vom alten Konto stehen lassen (Verlauf, Suche, Entwürfe, nicht Gesendetes; Nachtprüfung 25.12.2026)
        lokal = [:]
        geladen = [:]
        ChatSuchBestand.shared.leeren()
        entwuerfe = [:]
        fehlgeschlagen = [:]
        umfrageEntwuerfe = [:]
        angenommen = []
        abgeglichen = [:]
        offenerChat = nil
        SprachSpieler.shared.stopp()
        Online.shared.stoppen()
        UebersichtLesen.shared.stoppen()
    }

    // MARK: Abfragen

    func chat(_ id: String) -> Chat? { chats.first { $0.id == id } }

    func einstellung(_ c: Chat) -> ChatEinstellung {
        ChatEinstellung.zusammen(neu: lokal[c.id] ?? einstellungen[c.id], alt: c.altEinstellung)
    }

    /// Mitglieder, die ich in dieser Gruppe mit @ erwähnen kann (nicht ich, keine Blockierten und gelöschten Konten; Web `erwLeute`)
    func erwaehnbar(_ c: Chat?) -> [ChatErwaehnung.Person] {
        guard let c, c.gruppe else { return [] }
        return c.mitglieder.filter { $0 != ich && !Sicherheit.shared.istBlockiert($0) && personen.personen[$0]?.geloescht != true }
            .map { ChatErwaehnung.Person(uid: $0, name: name($0)) }
    }
    /// Wen nennt dieser Text mit „@Name“? (uid → Name)
    func erwaehnungen(_ cid: String, text: String) -> [String: String] {
        text.contains("@") ? ChatErwaehnung.finden(text, leute: erwaehnbar(chat(cid))) : [:]
    }

    /// Chat, wie ich ihn in der Übersicht sehe: ohne meine nur für mich gelöschte letzte Nachricht, in Gruppen ohne Blockierte
    func sicht(_ c: Chat) -> Chat {
        let b = c.gruppe ? Sicherheit.shared.blockiert : []
        return ChatLogik.sicht(c, einstellung: einstellung(c), blockiert: b, geladen: ChatLogik.letzteBlockiert(c, b) ? geladen[c.id] ?? [] : [],
                               ich: ich, name: name)
    }

    /// angefangene Abstimmung je Chat: bleibt nach dem Wegwischen stehen, bis sie gesendet ist (Ferdinand 25.12.2026, Web CHPOLL)
    @ObservationIgnored var umfrageEntwuerfe: [String: UmfrageEntwurf] = [:]

    /// ungelesen oder von Hand „als ungelesen“ markiert (`unr`)
    func ungelesen(_ c: Chat) -> Bool {
        if einstellung(c).ungelesenMarkiert { return true }
        // zuletzt schrieb ein Blockierter: nur ungelesen, wenn auch andere geschrieben haben (Web chUnread, 25.12.2026)
        if ChatLogik.letzteBlockiert(c, Sicherheit.shared.blockiert) { return UngelesenZahl.shared.zahl(c, modell: self) > 0 }
        return ChatLogik.ungelesen(c, ich: ich, chread: gelesen[c.id] ?? 0)
    }

    /// Zahl am Reiter „Chats“ (chBadge): ungelesene Chats ohne archivierte und gelöschte
    var ungelesenAnzahl: Int {
        let l = liste
        return (l.fixiert + l.haupt).filter { ungelesen($0) }.count
    }

    func gelesenBis(_ c: Chat) -> Int64 { ChatLogik.gelesen(c, chread: gelesen[c.id] ?? 0) }

    func stumm(_ c: Chat) -> Bool { einstellung(c).stumm == true }

    var liste: ChatLogik.Liste { ChatLogik.liste(chats, angenommen: angenommen) { self.einstellung($0) } }
    /// Anfragen, die ich angenommen habe (bis `rq` auf dem Server weg ist)
    var angenommen: Set<String> = []
    /// Anfrage an mich, noch nicht angenommen (Banner im Chat, Zeile „Anfragen“)
    func offeneAnfrage(_ c: Chat) -> Bool { c.anfrageAnMich && !angenommen.contains(c.id) }

    /// Anfrage annehmen (`anRqAccept`): `rq` entfernen – darf nur der Empfänger (Regeln 23); Antworten nimmt auch an
    func anfrageAnnehmen(_ c: Chat) {
        guard offeneAnfrage(c) else { return }
        angenommen.insert(c.id)
        guard FirebaseStart.an else { return }
        let ref = db.collection("chats").document(c.id)
        Task { try? await ref.updateData(["rq": FieldValue.delete()]) }
    }

    /// Zahl am Reiter: ungelesene, nicht archivierte Chats (`chBadge`)
    var ungelesenZahl: Int {
        chats.filter { c in
            let e = einstellung(c)
            return ungelesen(c) && !e.archiviert && !ChatLogik.ausgeblendet(c, e)
        }.count
    }

    func name(_ u: String) -> String { personen.name(u, chats: chats) }

    var lesebestaetigungAn: Bool { personen.personen[ich]?.lesen ?? true }

    func titel(_ c: Chat, reisen: [ReiseKopf]) -> String {
        let rn = c.istReisechat ? reisen.first { $0.id == c.reise || ChatKennung.reisechat($0.id) == c.id }?.name : nil
        return ChatLogik.titel(c, ich: ich, reiseName: rn, name: name)
    }

    /// Reise des Reisechats einmal lesen (Reisechat-Info aus Karte/Banner, wo keine Reisen-Liste mitkommt)
    static func reiseKopfLaden(_ id: String) async -> ReiseKopf? {
        guard FirebaseStart.an, !id.isEmpty,
              let d = try? await Firestore.firestore().collection("trips").document(id).getDocument(),
              let f = d.data() else { return nil }
        return ReiseKopf(id: id, felder: f)
    }

    // MARK: Schreiben – nur eigene Lese-/Zustell-Stelle (Ferdinand 13.12.2026 per Entscheidungskarte freigegeben)

    /// Chat gelesen: eigene Stelle privat + geteilte Stelle (andere sehen sie nur, wenn beide Lesebestätigungen an haben) – `chMarkRead`
    func alsGelesen(_ cid: String) {
        guard FirebaseStart.an, let c = chat(cid), !ich.isEmpty else { return }
        if einstellung(c).ungelesenMarkiert { einstellen(cid, ChatEinstellen.ungelesen(false)) }
        guard ChatLogik.ungelesen(c, ich: ich, chread: gelesen[c.id] ?? 0) else { return }
        let at = max(ChatLogik.jetztMs(), c.letzte?.at ?? 0)
        guard at > (gelesen[cid] ?? 0) else { return }
        gelesen[cid] = at
        db.collection("chread").document(ich).setData(["m": [cid: at]], merge: true)
        lesezeitSchreiben(cid, at: at)
    }

    /// Geteilte Lesestelle `rd/{ich}` = {r, h}: h sammelt die Zeitpunkte, zu denen neue Nachrichten gelesen wurden
    /// (Lesezeit je Nachricht, Ferdinand 19.12.2026; Regeln 25). Erst die eigene Liste holen, dann anhängen.
    /// Verweigert der Server h (Regeln noch nicht veröffentlicht), bleibt es bei r wie bisher.
    private func lesezeitSchreiben(_ cid: String, at: Int64) {
        guard !Beispielschutz.an else { return }
        let uid = ich
        db.collection("chats").document(cid).collection("rd").document(uid).getDocument { d, f in
            MainActor.assumeIsolated {
                let ref = Firestore.firestore().collection("chats").document(cid).collection("rd").document(uid)
                // eigene Liste nicht lesbar (z. B. ohne Netz): nur r ergänzen (merge), sonst ginge die bisherige Liste verloren
                guard f == nil else { ref.setData(["r": at], merge: true); return }
                let alt = ((d?.data()?["h"] as? [Any]) ?? []).map { ChatModell.ms($0) }
                let zeiten = ChatLogik.zeitenErgaenzt(alt, um: at, hoechstens: ChatLogik.lesezeitenHoechstens)
                ref.setData(["r": at, "h": zeiten]) { fehler in
                    guard fehler != nil else { return }
                    MainActor.assumeIsolated {
                        Firestore.firestore().collection("chats").document(cid).collection("rd").document(uid).setData(["r": at])
                    }
                }
            }
        }
    }

    /// Zugestellt: neue fremde Nachricht ist in der App angekommen (`rdDeliver`)
    private func zustellen() {
        guard !Beispielschutz.an else { return }
        for c in chats {
            guard let l = c.letzte, l.at > 0, !l.von.isEmpty, l.von != ich else { continue }
            guard l.at > max(c.zugestellt[ich] ?? 0, zugestelltGeschrieben[c.id] ?? 0) else { continue }
            zugestelltGeschrieben[c.id] = l.at
            let cid = c.id
            // dlh = Zeitpunkte der letzten Zustellungen (Zustellzeit je Nachricht, Ferdinand 19.12.2026)
            let zeiten = ChatLogik.zeitenErgaenzt(c.zustellzeiten[ich] ?? [], um: max(ChatLogik.jetztMs(), l.at),
                                                  hoechstens: ChatLogik.zustellzeitenHoechstens)
            db.collection("chats").document(cid).updateData(["dl.\(ich)": l.at, "dlh.\(ich)": zeiten]) { [weak self] f in
                guard f != nil else { return }
                MainActor.assumeIsolated { self?.zugestelltGeschrieben[cid] = nil }
            }
        }
    }

    static func ms(_ v: Any?) -> Int64 {
        if let n = v as? NSNumber { return n.int64Value }
        if let i = v as? Int { return Int64(i) }
        return 0
    }
}
