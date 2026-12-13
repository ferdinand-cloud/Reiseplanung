import Foundation
import FirebaseFirestore
import YovamoKern

/// Schreiben für Chat-Einstellungen und Gruppen wie die Web-App (Freigabe Ferdinand 13.12.2026 15:24 „alles wie die Web-App“).
/// Persönliches nur in `chcfg/{uid}/c/{chatId}` (privat), Gruppen im Chat-Dokument mit Systemzeile.
extension ChatModell {

    // MARK: Persönliche Einstellungen

    /// `nil` im Wert = Feld löschen
    func einstellen(_ cid: String, _ felder: [String: Any?], fehlerText: String = "Ändern fehlgeschlagen") {
        guard !ich.isEmpty else { return }
        var d: [String: Any] = [:]
        for (k, v) in felder { d[k] = v ?? FieldValue.delete() }
        // sofort anzeigen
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
            default: break
            }
        }
        lokal[cid] = e
        db.collection("chcfg").document(ich).collection("c").document(cid).setData(d, merge: true) { [weak self] f in
            guard f != nil else { return }
            MainActor.assumeIsolated {
                self?.lokal[cid] = nil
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
    func ungelesenMarkieren(_ c: Chat, _ an: Bool) {
        if an { einstellen(c.id, ChatEinstellen.ungelesen(true)) } else { alsGelesen(c.id) }
    }
    func leeren(_ c: Chat, loeschen: Bool) {
        einstellen(c.id, ChatEinstellen.leeren(at: ChatLogik.jetztMs(), loeschen: loeschen),
                   fehlerText: loeschen ? "Löschen fehlgeschlagen" : "Leeren fehlgeschlagen")
    }
    func nachrichtVerbergen(_ cid: String, _ mid: String) { einstellen(cid, ChatEinstellen.verbergen(mid)) }

    // MARK: Gruppen

    private func meinName() -> String { personen.personen[ich]?.name ?? "" }

    /// Gruppe anlegen (chGrpCreate) → Chat-ID
    func gruppeErstellen(auswahl: [String], name: String) async throws -> String {
        let cid = ChatGruppen.neueId()
        let at = ChatLogik.jetztMs()
        var namen: [String: String] = [ich: meinName()]
        for u in auswahl { namen[u] = self.name(u) }
        let ref = db.collection("chats").document(cid)
        try await ref.setData(ChatGruppen.gruppeFelder(ich: ich, auswahl: auswahl, namen: namen, name: name, at: at))
        let n = name.trimmingCharacters(in: .whitespacesAndNewlines)
        try await ref.collection("msgs").document().setData(
            ChatGruppen.systemNachricht(ich: ich, at: at, art: "new", name: n.isEmpty ? "Gruppe" : String(n.prefix(ChatGruppen.nameMax))))
        return cid
    }

    /// Systemzeile + Änderung am Chat-Dokument in einem Rutsch (chGrpSys)
    private func systemSchreiben(_ cid: String, art: String, name: String? = nil, personen: [String]? = nil, dazu: [String: Any] = [:]) async throws {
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

    func gruppeHinzufuegen(_ c: Chat, _ u: String) async throws {
        guard !c.mitglieder.contains(u) else { return }
        guard c.mitglieder.count < ChatGruppen.mitgliederMax else { hinweis = "Höchstens \(ChatGruppen.mitgliederMax) Mitglieder"; return }
        var namen = c.namen
        namen[u] = name(u)
        try await systemSchreiben(c.id, art: "add", personen: [u], dazu: ["members": c.mitglieder + [u], "names": namen])
    }

    func gruppeEntfernen(_ c: Chat, _ u: String) async throws {
        try await systemSchreiben(c.id, art: "rm", personen: [u], dazu: ["members": c.mitglieder.filter { $0 != u }])
    }

    /// erst die Systemzeile (noch als Mitglied), dann austreten (chGrpLeave)
    func gruppeVerlassen(_ c: Chat) async throws {
        try await systemSchreiben(c.id, art: "leave")
        try await db.collection("chats").document(c.id).updateData(ChatGruppen.verlassen(c, ich: ich))
    }

    static func fehlerText(_ e: Error, _ was: String) -> String {
        (e as NSError).domain == FirestoreErrorDomain && (e as NSError).code == FirestoreErrorCode.Code.permissionDenied.rawValue
            ? "\(was): keine Berechtigung" : "\(was) hat nicht geklappt"
    }
}
