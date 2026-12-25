import Foundation
import Network
import UIKit
import FirebaseAuth
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Zuständig: Thread „Chats lokal speichern, Reisefotos zentral“ (Speicherkonzept, Ferdinand 17.12.2026, Schritt 2d).
// Chat wie WhatsApp: Nachrichten, Fotos und Sprachnachrichten kommen von selbst aufs iPhone – nicht erst, wenn man den
// Chat öffnet oder ein Foto antippt. Sonst wären sie weg, sobald der Server sie nach 30 Tagen löscht (Puffer, erst nach
// dem Wechsel auf TestFlight). Auch bestehende Chats („Ja, auch für bestehende Chats“): beim ersten Abgleich holt das
// iPhone den ganzen Verlauf einmal herunter.
// - Wann: beim Start und wenn die App wieder nach vorne kommt (höchstens alle 10 Minuten).
// - Nachrichten: je Chat alles nach dem lückenlos abgelegten Teil (Seiten zu 300) → `ChatAblage`.
// - Fotos/Sprache: fehlende Dateien → `ChatFotoAblage` / `ChatTonAblage` (ohne Obergrenze, Ferdinand 17.12. 14:49);
//   nicht im Modus „Wenig Daten“.

@MainActor
final class ChatAbgleich {
    static let shared = ChatAbgleich()
    private var laeuft = false
    private var zuletzt = Date.distantPast
    private var beobachter: NSObjectProtocol?
    private let netz = NWPathMonitor()
    private var wenigDaten = false

    /// höchstens so viele Dateien je Lauf (Rest beim nächsten Mal)
    nonisolated static let dateienJeLauf = 150

    func starten() {
        guard FirebaseStart.an, beobachter == nil else { return }
        netz.pathUpdateHandler = { p in
            let eng = p.isConstrained
            Task { @MainActor in ChatAbgleich.shared.wenigDaten = eng }
        }
        netz.start(queue: DispatchQueue(label: "yovamo.chatabgleich.netz"))
        beobachter = NotificationCenter.default.addObserver(forName: UIApplication.didBecomeActiveNotification, object: nil, queue: .main) { _ in
            Task { @MainActor in ChatAbgleich.shared.anstossen() }
        }
        anstossen()
    }

    func anstossen() {
        guard !laeuft, Date().timeIntervalSince(zuletzt) > 600 else { return }
        laeuft = true
        Task {
            await abgleichen()
            laeuft = false
        }
    }

    private func abgleichen() async {
        // Chatliste abwarten (startet mit der Anmeldung)
        for _ in 0..<30 where ChatModell.shared.chats.isEmpty {
            try? await Task.sleep(for: .seconds(1))
        }
        let ich = ChatModell.shared.ich
        let chats = ChatModell.shared.chats
        guard !chats.isEmpty, !ich.isEmpty, Auth.auth().currentUser?.uid == ich else { return }
        zuletzt = Date()
        for c in chats {
            await nachrichten(cid: c.id, letzte: max(c.at, c.letzte?.at ?? 0))
            await geloeschtes(c)
        }
        var rest = Self.dateienJeLauf
        for c in chats where rest > 0 && !wenigDaten {
            rest = await medien(cid: c.id, rest: rest)
        }
    }

    /// Für die Suche: fehlende Nachrichten aller Chats jetzt holen (ohne Fotos und Töne). true = es fehlte etwas
    func alleNachrichten() async -> Bool {
        guard FirebaseStart.an, !Beispielschutz.an else { return false }
        let chats = ChatModell.shared.chats.map { (id: $0.id, letzte: max($0.at, $0.letzte?.at ?? 0)) }
        let stand = await Task.detached(priority: .userInitiated) { chats.map { ChatAblage.lueckenlosBis($0.id) } }.value
        var etwas = false
        for (c, bis) in zip(chats, stand) where c.letzte > bis {
            await nachrichten(cid: c.id, letzte: c.letzte)
            etwas = true
        }
        return etwas
    }

    /// Für alle Gelöschtes (`gel` am Chat) auch aus der Ablage nehmen, ohne dass der Chat geöffnet wird (Ferdinand 25.12.2026)
    private func geloeschtes(_ c: Chat) async {
        let cid = c.id, gel = Set(c.geloeschte.keys)
        guard !gel.isEmpty else { return }
        let da = await Task.detached(priority: .utility) { () -> [String: (von: String, at: Int64)] in
            var o: [String: (von: String, at: Int64)] = [:]
            for (id, f) in ChatAblage.lesen(cid) where gel.contains(id) && (f["del"] as? Bool) != true {
                o[id] = (f["from"] as? String ?? "", (f["at"] as? NSNumber)?.int64Value ?? 0)
            }
            return o
        }.value
        guard !da.isEmpty else { return }
        for id in await Self.geloeschte(cid: cid, ids: Array(da.keys)) {
            guard let x = da[id] else { continue }
            GespraechModell.inAblage(cid, id, ["from": x.von, "at": x.at, "del": true], nil)
        }
    }

    /// Welche davon sind auf dem Server wirklich gelöscht? Der Eintrag am Chat allein genügt nicht: ihn kann jedes Mitglied schreiben,
    /// die Nachricht selbst nur, wer sie geschickt hat.
    static func geloeschte(cid: String, ids: [String]) async -> [String] {
        let msgs = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        var weg: [String] = []
        for id in ids {
            guard let d = try? await msgs.document(id).getDocument(source: .server) else { continue }
            if !d.exists || (d.data()?["del"] as? Bool) == true { weg.append(id) }
        }
        return weg
    }

    /// Neue Nachrichten eines Chats in die Ablage holen
    func nachrichten(cid: String, letzte: Int64) async {
        var ab = await Task.detached(priority: .utility) { ChatAblage.lueckenlosBis(cid) }.value
        guard ab == 0 || letzte > ab else { return }
        let msgs = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        for _ in 0..<40 {
            guard let s = try? await msgs.whereField("at", isGreaterThan: ab).order(by: "at").limit(to: 300).getDocuments(source: .server) else { return }
            var neu: [String: Any] = [:]
            for d in s.documents where !d.metadata.hasPendingWrites {
                neu[d.documentID] = ChatAblage.felderSicher(d.data())
            }
            // eigene wartende Nachricht dabei: nur bis davor gilt der Verlauf als lückenlos
            let fest = s.documents.prefix { !$0.metadata.hasPendingWrites }
            let bis = (fest.last?.data()["at"] as? NSNumber)?.int64Value ?? 0
            if !neu.isEmpty, let daten = try? JSONSerialization.data(withJSONObject: neu) {
                await Task.detached(priority: .utility) { ChatAblage.zusammenfuehren(cid, daten: daten, lueckenlosBis: bis) }.value
            }
            guard s.documents.count == 300, bis > ab else { return }
            ab = bis
        }
    }

    /// Fehlende Fotos/Sprachnachrichten eines Chats laden; gibt zurück, wie viele Dateien dieser Lauf noch darf
    private func medien(cid: String, rest: Int) async -> Int {
        var rest = rest
        let fehlt = await Task.detached(priority: .utility) { Self.fehlendeMedien(cid) }.value
        for m in fehlt where rest > 0 && !wenigDaten {
            rest -= 1
            switch m {
            case .foto(let id, let imSpeicher):
                guard let d = await Self.fotoLaden(cid: cid, id: id, imSpeicher: imSpeicher) else { continue }
                await Task.detached(priority: .utility) { ChatFotoAblage.ablegen(cid: cid, foto: id, d) }.value
            case .ton(let vo):
                guard let d = await SprachSpieler.tonLaden(cid: cid, vo: vo) else { continue }
                await Task.detached(priority: .utility) { ChatTonAblage.ablegen(cid: cid, id: vo.id, d) }.value
            }
        }
        return rest
    }

    nonisolated enum Medium: Sendable {
        case foto(id: String, imSpeicher: Bool)
        case ton(Sprachnachricht)
    }

    /// Fotos und Sprachnachrichten der abgelegten Nachrichten, die noch nicht auf dem Gerät liegen (neueste zuerst)
    nonisolated static func fehlendeMedien(_ cid: String) -> [Medium] {
        let alle = ChatAblage.lesen(cid).map { ChatNachricht(id: $0.key, felder: $0.value) }.sorted { $0.at > $1.at }
        var out: [Medium] = []
        for n in alle {
            for b in n.album where !FileManager.default.fileExists(atPath: ChatFotoAblage.datei(cid: cid, foto: b.id).path) {
                out.append(.foto(id: b.id, imSpeicher: b.imSpeicher))
            }
            if let vo = n.sprache, !FileManager.default.fileExists(atPath: ChatTonAblage.datei(cid: cid, id: vo.id).path) {
                out.append(.ton(vo))
            }
        }
        return out
    }

    private static func fotoLaden(cid: String, id: String, imSpeicher: Bool) async -> Data? {
        if imSpeicher {
            return try? await Storage.storage().reference(withPath: "chats/\(cid)/img/\(id)").data(maxSize: 4 * 1024 * 1024)
        }
        guard let d = try? await Firestore.firestore().collection("chats").document(cid).collection("msgs").document(id).getDocument(),
              let s = d.data()?["img"] as? String else { return nil }
        return DatenURL.daten(s)
    }
}

/// Sprachnachrichten auf dem Gerät wie bei WhatsApp (Speicherkonzept 17.12.2026): Application Support/chatton –
/// übersteht Updates, im normalen iPhone-iCloud-Backup, iOS räumt dort nie auf. Ohne Grenze (Ton ist klein).
nonisolated enum ChatTonAblage {
    private static let sperre = NSLock()

    static var ordner: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("chatton", isDirectory: true)
        if !FileManager.default.fileExists(atPath: u.path) {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        }
        return u
    }

    static func datei(cid: String, id: String) -> URL {
        let name = "\(cid)_\(id)".map { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" ? $0 : "_" }
        return ordner.appendingPathComponent(String(name) + ".ton")
    }

    static func lesen(cid: String, id: String) -> Data? {
        try? Data(contentsOf: datei(cid: cid, id: id))
    }

    static func ablegen(cid: String, id: String, _ d: Data) {
        guard !d.isEmpty else { return }
        sperre.lock(); defer { sperre.unlock() }
        try? d.write(to: datei(cid: cid, id: id), options: .atomic)
    }

    static func groesse(cid: String? = nil) -> Int64 {
        ChatDateien.groesse(ordner, praefix: cid.map(ChatFotoAblage.praefix))
    }

    static func leeren(cid: String? = nil) {
        sperre.lock(); defer { sperre.unlock() }
        ChatDateien.loeschen(ordner, praefix: cid.map(ChatFotoAblage.praefix))
    }
}
