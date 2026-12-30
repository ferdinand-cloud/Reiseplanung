import Foundation
import FirebaseFirestore
import YovamoKern

/// Schreiben für Chat-Einstellungen und Gruppen wie die Web-App (Freigabe Ferdinand 13.12.2026 15:24 „alles wie die Web-App“).
/// Persönliches nur in `chcfg/{uid}/c/{chatId}` (privat), Gruppen im Chat-Dokument mit Systemzeile.
extension ChatModell {

    // MARK: Persönliche Einstellungen

    /// `nil` im Wert = Feld löschen
    func einstellen(_ cid: String, _ felder: [String: Any?], fehlerText: String = "Ändern fehlgeschlagen") {
        guard !Beispielschutz.an else { return }
        guard !ich.isEmpty else { return }
        var d: [String: Any] = [:]
        for (k, v) in felder {
            // Stern: true setzen, false = Eintrag entfernen (`star.{id}`)
            if k == "star", let st = v as? [String: Bool] {
                d[k] = st.mapValues { an -> Any in an ? true : FieldValue.delete() }
                continue
            }
            d[k] = v ?? FieldValue.delete()
        }
        // sofort anzeigen
        let vorherLokal = lokal[cid]
        var e = (lokal[cid] ?? einstellungen[cid]) ?? ChatEinstellung()
        for (k, v) in felder {
            switch k {
            case "mute": e.stumm = v as? Bool
            case "arc": e.archiviert = (v as? Bool) ?? false
            case "pin": e.fixiertAt = (v as? Int64) ?? 0
            case "unr": e.ungelesenMarkiert = (v as? Bool) ?? false
            case "clr": e.geleert = (v as? Int64) ?? e.geleert
            case "del": e.geloescht = (v as? Int64) ?? e.geloescht
            case "hide": for id in ((v as? [String: Bool]) ?? [:]).keys { e.verborgen.insert(id) }
            case "star": for (id, an) in (v as? [String: Bool]) ?? [:] { if an { e.markiert.insert(id) } else { e.markiert.remove(id) } }
            case "look": e.aussehen = v.map { ChatAussehen(felder: $0) } ?? ChatAussehen()
            case "bgph": e.hintergrundFoto = (v as? String) ?? ""
            // Favorit (fehlte: Kreis schaltete erst nach der Server-Meldung um, Mac-Prüfer 20.12.2026)
            case "fav": e.favorit = (v as? Bool) ?? false
            case "ton": e.ton = (v as? String) ?? ""
            case "hl": e.ersatz = LetzteErsatz(v)
            default: break
            }
        }
        lokal[cid] = e
        let neu = e
        // Vorschau/Oberflächentests ohne Firebase: nur lokal (sonst Absturz beim Zugriff auf Firestore)
        guard FirebaseStart.an else { return }
        db.collection("chcfg").document(ich).collection("c").document(cid).setData(d, merge: true) { [weak self] f in
            guard f != nil else { return }
            MainActor.assumeIsolated {
                // nur DIESE Änderung zurücknehmen (vorher: lokal[cid] = nil warf auch frühere, noch nicht bestätigte
                // Änderungen weg, z. B. Fixieren vor Archivieren – Fund Mac-Prüfer 16.12.2026)
                if self?.lokal[cid] == neu { self?.lokal[cid] = vorherLokal }
                self?.hinweis = fehlerText
            }
        }
    }

    func stummSchalten(_ c: Chat) { einstellen(c.id, ChatEinstellen.stumm(!stumm(c))) }
    func archivieren(_ c: Chat, _ an: Bool) { einstellen(c.id, ChatEinstellen.archivieren(an)) }
    func fixieren(_ c: Chat, _ an: Bool) {
        if an && liste.fixiert.count >= ChatEinstellen.fixiertMax {
            hinweis = "Du kannst höchstens \(ChatEinstellen.fixiertMax) Chats fixieren"
            return
        }
        einstellen(c.id, ChatEinstellen.fixieren(an, at: ChatLogik.jetztMs()))
    }
    /// Fixierte Chats per Halten und Ziehen umsortieren (chFdSave): nur geänderte Zeitstempel schreiben
    func fixiertSortieren(_ ids: [String]) {
        var zeiten: [String: Int64] = [:]
        for c in liste.fixiert { zeiten[c.id] = einstellung(c).fixiertAt }
        for (id, at) in ChatEinstellen.reihenfolge(ids, zeiten: zeiten) {
            einstellen(id, ["pin": at], fehlerText: "Reihenfolge nicht gespeichert")
        }
    }
    func ungelesenMarkieren(_ c: Chat, _ an: Bool) {
        if an { einstellen(c.id, ChatEinstellen.ungelesen(true)) } else { alsGelesen(c.id) }
    }
    func leeren(_ c: Chat, loeschen: Bool) {
        einstellen(c.id, ChatEinstellen.leeren(at: ChatLogik.jetztMs(), loeschen: loeschen),
                   fehlerText: loeschen ? "Löschen fehlgeschlagen" : "Leeren fehlgeschlagen")
    }
    func nachrichtVerbergen(_ cid: String, _ mid: String) { nachrichtenVerbergen(cid, [mid], fehlerText: "Ändern fehlgeschlagen") }
    /// Stern an einer Nachricht (Fotoansicht, Halten-Menü); wiederzufinden in der Chat-Info › Markierte Nachrichten
    func markieren(_ cid: String, _ mid: String, _ an: Bool) {
        einstellen(cid, ChatEinstellen.markieren(mid, an), fehlerText: an ? "Stern nicht gesetzt" : "Stern nicht entfernt")
    }

    // MARK: Gruppen

    private func meinName() -> String { personen.personen[ich]?.name ?? "" }

    /// Gruppe anlegen (chGrpCreate) → Chat-ID
    func gruppeErstellen(auswahl: [String], name: String) async throws -> String {
        try Beispielschutz.pruefen()
        let cid = ChatGruppen.neueId()
        let at = ChatLogik.jetztMs()
        var namen: [String: String] = [ich: meinName()]
        for u in auswahl { namen[u] = self.name(u) }
        let ref = db.collection("chats").document(cid)
        // Regeln (24): Anlegen nur mit ich + 2 Freunden (höchstens 10 Nachschlagungen je Schreibvorgang); die übrigen
        // nacheinander einzeln hinzufügen (je Update genau ein Mitglied mehr), erst danach die Systemzeile – wie Web chGrpCreate
        let alle = ChatGruppen.gruppeFelder(ich: ich, auswahl: auswahl, namen: namen, name: name, at: at)
        let mitglieder = alle["members"] as? [String] ?? []
        var erst = alle
        erst["members"] = Array(mitglieder.prefix(3))
        erst["names"] = namen.filter { mitglieder.prefix(3).contains($0.key) }
        try await ref.setData(erst)
        // lässt sich jemand nicht hinzufügen (z. B. blockiert), entsteht die Gruppe trotzdem mit den übrigen (wie Web chGrpCreate)
        var dabei = Array(mitglieder.prefix(3))
        var fehlt: [String] = []
        for u in mitglieder.dropFirst(3) {
            do {
                try await ref.updateData(["members": dabei + [u], "names.\(u)": namen[u] ?? ""])
                dabei.append(u)
            } catch { fehlt.append(self.name(u)) }
        }
        if !fehlt.isEmpty { hinweis = "Nicht hinzugefügt: " + fehlt.joined(separator: ", ") }
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        try await ref.collection("msgs").document().setData(
            ChatGruppen.systemNachricht(ich: ich, at: at, art: "new", name: n.isEmpty ? "Gruppe" : String(n.prefix(ChatGruppen.nameMax))))
        return cid
    }

    /// Systemzeile + Änderung am Chat-Dokument in einem Rutsch (chGrpSys)
    private func systemSchreiben(_ cid: String, art: String, name: String? = nil, personen: [String]? = nil, dazu: [String: Any] = [:]) async throws {
        try Beispielschutz.pruefen()
        let at = ChatLogik.jetztMs()
        let m = ChatGruppen.systemNachricht(ich: ich, at: at, art: art, name: name, personen: personen)
        var c = ChatGruppen.systemChatFelder(ich: ich, at: at, nachricht: m, name: self.name)
        c.merge(dazu) { _, b in b }
        let ref = db.collection("chats").document(cid)
        let b = db.batch()
        b.setData(c, forDocument: ref, merge: true)
        b.setData(m, forDocument: ref.collection("msgs").document())
        try await b.commit()
    }

    func gruppeUmbenennen(_ c: Chat, _ neu: String) async throws {
        let n = String(neu.trimmingCharacters(in: .whitespacesAndNewlines).prefix(ChatGruppen.nameMax))
        guard n != c.name else { return }
        try await systemSchreiben(c.id, art: "ren", name: n.isEmpty ? (c.istReisechat ? "Reise" : "Gruppe") : n, dazu: ["name": n])
    }

    /// Eigenes Gruppenbild (Ferdinand 25.12.2026, Web `chGpSetzen`): erst das Bild als eigenes, unveränderliches Dokument bei den
    /// Nachrichten (`{from, img}` ohne Zeit, darum nie im Verlauf), dann die Systemzeile mit `pic` = seiner Kennung. nil = entfernen
    func gruppenbild(_ c: Chat, _ jpeg: Data?) async throws {
        try Beispielschutz.pruefen()
        guard let jpeg else {
            try await systemSchreiben(c.id, art: "pic", name: "weg", dazu: ["pic": FieldValue.delete()])
            return
        }
        let ref = db.collection("chats").document(c.id).collection("msgs").document("gp" + ChatGruppen.neueId().prefix(20))
        try await ref.setData(["from": ich, "img": "data:image/jpeg;base64," + jpeg.base64EncodedString()])
        ChatBilder.shared.merkeGross(cid: c.id, foto: ref.documentID, jpeg: jpeg)
        try await systemSchreiben(c.id, art: "pic", dazu: ["pic": ref.documentID])
    }

    func gruppeHinzufuegen(_ c: Chat, _ u: String) async throws {
        guard !c.mitglieder.contains(u) else { return }
        guard c.mitglieder.count < ChatGruppen.mitgliederMax else { hinweis = "Höchstens \(ChatGruppen.mitgliederMax) Mitglieder"; return }
        var namen = c.namen
        namen[u] = name(u)
        try await systemSchreiben(c.id, art: "add", personen: [u], dazu: ["members": c.mitglieder + [u], "names": namen, "jn": [u: ChatLogik.jetztMs()]])
    }

    func gruppeEntfernen(_ c: Chat, _ u: String) async throws {
        try await systemSchreiben(c.id, art: "rm", personen: [u], dazu: ["members": c.mitglieder.filter { $0 != u }])
    }

    /// erst die Systemzeile (noch als Mitglied), dann austreten (chGrpLeave)
    func gruppeVerlassen(_ c: Chat) async throws {
        try Beispielschutz.pruefen()
        try await systemSchreiben(c.id, art: "leave")
        try await db.collection("chats").document(c.id).updateData(ChatGruppen.verlassen(c, ich: ich))
    }

    static func fehlerText(_ e: Error, _ was: String) -> String {
        (e as NSError).domain == FirestoreErrorDomain && (e as NSError).code == FirestoreErrorCode.Code.permissionDenied.rawValue
            ? "\(was): keine Berechtigung" : "\(was) hat nicht geklappt"
    }
}

// MARK: - Reisechat (Web rcOpen, rcEnsure, rcSync)

extension ChatModell {
    /// Reisechat sicherstellen → Chat-ID. Gibt es ihn schon ohne mich, nehme ich mich als Mitreisende/r selbst auf.
    func reisechat(_ r: ReiseKopf) async throws -> String {
        try Beispielschutz.pruefen()
        if let h = Reisechat.hindernis(ich: ich, mitglieder: r.mitglieder, beobachter: r.beobachter) {
            throw NSError(domain: "Reisechat", code: 1, userInfo: [NSLocalizedDescriptionKey: h])
        }
        let soll = Reisechat.mitreisende(mitglieder: r.mitglieder, beobachter: r.beobachter)
        let cid = ChatKennung.reisechat(r.id)
        if let c = chat(cid) { abgleichen(c, soll: soll); return cid }
        let ref = db.collection("chats").document(cid)
        do {
            let d = try await ref.getDocument()
            if d.exists { return cid }
            personen.beobachten(soll)
            var namen: [String: String] = [:]
            for u in soll { namen[u] = u == ich ? (personen.personen[ich]?.name ?? "") : name(u) }
            let at = ChatLogik.jetztMs()
            try await ref.setData(Reisechat.felder(reise: r.id, ich: ich, mitreisende: soll, namen: namen, at: at))
            try await ref.collection("msgs").document().setData(ChatGruppen.systemNachricht(ich: ich, at: at, art: "trip", name: r.name))
            return cid
        } catch let e as NSError where e.domain == FirestoreErrorDomain && e.code == FirestoreErrorCode.Code.permissionDenied.rawValue {
            // Chat besteht, ich bin (noch) nicht drin
            try await ref.updateData(["members": FieldValue.arrayUnion([ich]), "names.\(ich)": personen.personen[ich]?.name ?? ""])
            // Beitritt für den Lesestatus älterer Nachrichten; eigenes Update, weil die Regeln beim Selbstaufnehmen nur die Mitglieder zulassen
            try? await ref.updateData(["jn.\(ich)": ChatLogik.jetztMs()])
            return cid
        }
    }

    /// Alle Reisechats an ihre Reisen angleichen (jedes Mitglied darf das, Regeln Reisechat)
    func reisechatsAbgleichen(_ reisen: [ReiseKopf]) {
        guard FirebaseStart.an else { return }
        for c in chats where c.istReisechat {
            guard let r = reisen.first(where: { $0.id == c.reise || ChatKennung.reisechat($0.id) == c.id }), !r.geloescht else { continue }
            let soll = Reisechat.mitreisende(mitglieder: r.mitglieder, beobachter: r.beobachter)
            guard soll.contains(ich), soll.count <= ChatGruppen.mitgliederMax else { continue }
            abgleichen(c, soll: soll)
        }
    }

    private func abgleichen(_ c: Chat, soll: [String]) {
        guard !Beispielschutz.an else { return }
        guard Reisechat.abweichend(c, soll: soll) else { return }
        let sig = soll.sorted().joined(separator: ",")
        guard abgeglichen[c.id] != sig else { return }
        abgeglichen[c.id] = sig
        var namen = c.namen
        for u in soll where (namen[u] ?? "").isEmpty { namen[u] = u == ich ? (personen.personen[ich]?.name ?? "") : name(u) }
        let cid = c.id
        var felder: [String: Any] = ["members": soll, "names": namen]
        for u in soll where !c.mitglieder.contains(u) { felder["jn.\(u)"] = ChatLogik.jetztMs() }
        db.collection("chats").document(cid).updateData(felder) { [weak self] f in
            guard f != nil else { return }
            MainActor.assumeIsolated { self?.abgeglichen[cid] = nil }
        }
    }
}

// MARK: - Von außen in einen Chat senden (Ort/Reise teilen aus Planer, Karte, Profil)

extension ChatModell {
    /// Nachricht (z. B. `{place: …}` oder `{trip: …}`) in einen bestehenden Chat senden
    func senden(an cid: String, nachricht: [String: Any], letzteText: String = "", ort: String) async throws {
        try Beispielschutz.pruefen()
        guard !ich.isEmpty, let c = chat(cid) else { throw NSError(domain: "Chat", code: 1) }
        let at = ChatLogik.jetztMs()
        var m = nachricht
        m["from"] = ich
        m["at"] = at
        if m["t"] == nil { m["t"] = "" }
        let partner = c.gruppe ? "" : c.partner(ich: ich)
        let b = db.batch()
        b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: personen.personen[ich]?.name ?? "", partner: partner,
                                        partnerName: partner.isEmpty ? "" : name(partner), at: at, letzteText: letzteText, ort: ort),
                  forDocument: db.collection("chats").document(cid), merge: true)
        b.setData(m, forDocument: db.collection("chats").document(cid).collection("msgs").document())
        try await b.commit()
    }

    /// Erste Nachricht aus „Neuer Chat“ (chNewPick → chSend): Zweier-Chat bei Bedarf anlegen, Text senden
    func ersteNachricht(an u: String, text: String) async throws -> String {
        try Beispielschutz.pruefen()
        let t = String(text.trimmingCharacters(in: .whitespacesAndNewlines).prefix(4000))
        guard !ich.isEmpty, !u.isEmpty, !t.isEmpty else { throw NSError(domain: "Chat", code: 3) }
        let cid = ChatKennung.zweier(ich, u)
        let at = ChatLogik.jetztMs()
        let b = db.batch()
        b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: personen.personen[ich]?.name ?? "", partner: u,
                                        partnerName: name(u), at: at, letzteText: t, ort: ""),
                  forDocument: db.collection("chats").document(cid), merge: true)
        b.setData(["from": ich, "at": at, "t": t], forDocument: db.collection("chats").document(cid).collection("msgs").document())
        try await b.commit()
        return cid
    }

    /// Nachricht oben im Chat fixieren bzw. lösen (`chPinSet`, gemeinsam für alle im Chat)
    func fixieren(_ m: ChatNachricht, in cid: String) {
        guard !Beispielschutz.an else { return }
        guard !ich.isEmpty else { return }
        let aktuell = chat(cid)?.fixiert?.id == m.id
        let wert: Any = aktuell ? NSNull() : ChatTeilen.fixierung(m, ich: ich, at: ChatLogik.jetztMs())
        db.collection("chats").document(cid).updateData(["pin": wert]) { [weak self] f in
            guard f != nil else { return }
            MainActor.assumeIsolated { self?.hinweis = "Fixieren fehlgeschlagen" }
        }
    }
}
