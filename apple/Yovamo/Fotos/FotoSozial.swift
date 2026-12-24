import Foundation
import FirebaseFirestore
import FirebaseAuth
import YovamoKern

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“.
// Gefällt mir und Kommentare am Foto SCHREIBEN (seit 13.12.2026: Privatsphäre-Filter läuft auf dem Server).
// Vertrag wie die Web-App (docs/DATENMODELL.md, 16-tagesplan-planer-fotos.js phLike/cmLike, 18-aktionen.js phcForm):
// - Sammlung: privates Foto (Foto-Dokument `priv`, = isPrivPh) → `pcomments` (nur Besitzer und Mitreisende), sonst `comments`.
// - Gefällt mir am Foto: `lk_{foto}_{ich}` {pid "lk:{foto}", text "❤", by, email, at}.
// - Herz am Kommentar: `lc_{kommentar}_{ich}` in der Sammlung des Kommentars {pid "lc:{kid}", text "❤", by, email, at, cby, on}.
// - Kommentar: neues Dokument {pid "ph:{foto}", text ≤ 1000, by, email, at, mentions, replyTo?, replyToUid?}.
// Push an Verfasser/Erwähnte schickt der Server (antwortPush/antwortPushPriv).
// Beobachter kommentieren nur öffentliche Fotos (pcomments dürfen sie nicht schreiben, Regeln).

/// Was man an einem Foto darf: aus dem Foto-Dokument (`by`, `priv`) und der Reise (`members`, `viewers`)
nonisolated struct FotoRechte: Equatable, Sendable {
    var ersteller = ""
    var privat = false
    var mitglieder: [String] = []
    var beobachter: [String] = []
    var geladen = false

    var sammlung: String { privat ? "pcomments" : "comments" }

    func darfSchreiben(_ ich: String) -> Bool {
        guard geladen, !ich.isEmpty, mitglieder.contains(ich) else { return false }
        return !(privat && beobachter.contains(ich))
    }

    static func laden(reise: String, foto: String) async -> FotoRechte {
        let db = Firestore.firestore()
        let f = try? await db.collection("trips").document(reise).collection("photos").document(foto).getDocument()
        let fv = f?.data() ?? [:]
        let r = try? await db.collection("trips").document(reise).getDocument()
        let rv = r?.data() ?? [:]
        return FotoRechte(ersteller: fv["by"] as? String ?? "", privat: fv["priv"] as? Bool == true,
                          mitglieder: rv["members"] as? [String] ?? [], beobachter: rv["viewers"] as? [String] ?? [], geladen: true)
    }
}

enum FotoSozial {
    enum Fehler: LocalizedError {
        case nichtErlaubt, anstoessig, leer
        var errorDescription: String? {
            switch self {
            case .nichtErlaubt: "Kommentieren geht hier nur für Mitreisende."
            case .anstoessig: Wortfilter.hinweis
            case .leer: "Bitte einen Text eingeben."
            }
        }
    }

    private static var ich: String { Auth.auth().currentUser?.uid ?? "" }
    private static var mail: String { Auth.auth().currentUser?.email?.lowercased() ?? "" }
    private static var jetzt: Int64 { Int64(Date().timeIntervalSince1970 * 1000) }
    private static func sammlung(_ reise: String, _ name: String) -> CollectionReference {
        Firestore.firestore().collection("trips").document(reise).collection(name)
    }

    /// Gefällt mir am Foto an/aus
    static func fotoHerz(reise: String, foto: String, rechte: FotoRechte, an: Bool) async throws {
        try Beispielschutz.pruefen()
        guard rechte.darfSchreiben(ich) else { throw Fehler.nichtErlaubt }
        let ref = sammlung(reise, rechte.sammlung).document("lk_\(foto)_\(ich)")
        if an {
            try await ref.setData(["pid": "lk:\(foto)", "text": "❤", "by": ich, "email": mail, "at": jetzt])
        } else {
            try await ref.delete()
        }
    }

    /// Herz an einem Kommentar an/aus (in der Sammlung des Kommentars, Mitteilung an den Verfasser)
    static func kommentarHerz(reise: String, kommentar k: FotoKommentar, rechte: FotoRechte, an: Bool) async throws {
        try Beispielschutz.pruefen()
        guard rechte.darfSchreiben(ich) else { throw Fehler.nichtErlaubt }
        let ref = sammlung(reise, k.sammlung).document("lc_\(k.id)_\(ich)")
        if an {
            try await ref.setData(["pid": "lc:\(k.id)", "text": "❤", "by": ich, "email": mail, "at": jetzt, "cby": k.von, "on": k.pid])
        } else {
            try await ref.delete()
        }
    }

    /// Kommentar oder Antwort schreiben
    static func kommentieren(reise: String, foto: String, text roh: String, antwortAuf: FotoKommentar?,
                             rechte: FotoRechte) async throws {
        try Beispielschutz.pruefen()
        let text = roh.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { throw Fehler.leer }
        guard rechte.darfSchreiben(ich) else { throw Fehler.nichtErlaubt }
        if Wortfilter.anstoessig(text) { throw Fehler.anstoessig }
        var d: [String: Any] = ["pid": "ph:\(foto)", "text": String(text.prefix(1000)), "by": ich, "email": mail, "at": jetzt,
                                "mentions": erwaehnte(text, personen: rechte.mitglieder)]
        // Antwort gilt auch auf eigene Kommentare (ohne replyToUid), wie phcForm
        if let a = antwortAuf {
            d["replyTo"] = a.id
            if a.von != ich { d["replyToUid"] = a.von }
        }
        try await sammlung(reise, rechte.sammlung).document().setData(d)
    }

    /// @name → uids der Reisemitglieder (wie mentionUids: Benutzername, Groß/klein egal)
    @MainActor
    static func erwaehnte(_ text: String, personen: [String]) -> [String] {
        let namen = text.matches(of: /@([A-Za-z0-9._-]{2,20})/).map { String($0.output.1).lowercased() }
        guard !namen.isEmpty else { return [] }
        var aus: [String] = []
        for u in personen where u != ich {
            let n = ProfilLader.shared.profil(u)?.nameKlein ?? ""
            if !n.isEmpty, namen.contains(n), !aus.contains(u) { aus.append(u) }
        }
        return aus
    }
}
