import Foundation
import FirebaseAuth
import Network
import Observation
import UIKit
import YovamoKern

// Zuständig: Thread „Chats lokal speichern, Reisefotos zentral“ (Speicherkonzept, Ferdinand 17.12.2026).
// Postausgang wie WhatsApp für Fotoalben: Ein gesendetes Album liegt sofort in Application Support/postausgang/{nachricht}
// (meta.json + 0.jpg, 1.jpg …; NICHT Caches, übersteht App-Updates, im iPhone-Backup), bis die Nachricht beim Server ist.
// Wird die App vorher beendet oder bricht das Netz ab, schickt die App es beim nächsten Start bzw. sobald Netz da ist
// automatisch, auch wenn der Chat nicht offen ist. Texte hält Firestore selbst fest (Uhr über hasPendingWrites).
// Doppelt gesendet wird nie: jede Nachricht kann nur ein Modell gleichzeitig hochladen (`beansprucht`).

nonisolated struct PostausgangEintrag: Codable, Sendable {
    struct Foto: Codable, Sendable { let vorschauURL: String; let breite: Int; let hoehe: Int; var bh: String?; var la: Double?; var lo: Double? }
    let cid: String
    let nachricht: String
    var dateien: [String]
    let fotos: [Foto]
    let text: String
    let antwortAuf: String?
    let ich, meinName, partner, partnerName: String
    let at: Double
}

nonisolated enum ChatPostausgang {
    static var ordner: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("postausgang", isDirectory: true)
        if !FileManager.default.fileExists(atPath: u.path) {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        }
        return u
    }

    static func ordner(_ nachricht: String) -> URL { ordner.appendingPathComponent(nachricht, isDirectory: true) }

    /// Album ablegen (Bilder + Angaben)
    static func sichern(_ e: PostausgangEintrag, jpegs: [Data]) {
        let o = ordner(e.nachricht)
        try? FileManager.default.createDirectory(at: o, withIntermediateDirectories: true)
        for (i, d) in jpegs.enumerated() { try? d.write(to: o.appendingPathComponent("\(i).jpg"), options: .atomic) }
        angabenSichern(e)
    }

    /// nur die Angaben neu schreiben (z. B. neue Datei-Kennungen nach einem Fehlversuch)
    static func angabenSichern(_ e: PostausgangEintrag) {
        guard let d = try? JSONEncoder().encode(e) else { return }
        try? d.write(to: ordner(e.nachricht).appendingPathComponent("meta.json"), options: .atomic)
    }

    static func entfernen(_ nachricht: String) {
        try? FileManager.default.removeItem(at: ordner(nachricht))
    }

    /// alle wartenden Alben (optional nur eines Chats)
    static func alle(cid: String? = nil) -> [PostausgangEintrag] {
        let liste = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: nil)) ?? []
        return liste.compactMap { u in
            guard let d = try? Data(contentsOf: u.appendingPathComponent("meta.json")),
                  let e = try? JSONDecoder().decode(PostausgangEintrag.self, from: d) else { return nil }
            return cid == nil || e.cid == cid ? e : nil
        }
        .sorted { $0.at < $1.at }
    }

    static func jpegs(_ e: PostausgangEintrag) -> [Data] {
        (0..<e.fotos.count).compactMap { try? Data(contentsOf: ordner(e.nachricht).appendingPathComponent("\($0).jpg")) }
    }
}

/// Schickt Wartendes beim Start und sobald wieder Netz da ist (auch ohne offenen Chat)
@Observable
final class ChatPostausgangLauf {
    static let shared = ChatPostausgangLauf()
    /// Nachrichten, die gerade ein Modell hochlädt
    @ObservationIgnored var beansprucht: Set<String> = []
    @ObservationIgnored private var modelle: [String: GespraechModell] = [:]
    @ObservationIgnored private let monitor = NWPathMonitor()
    @ObservationIgnored private var gestartet = false

    func starten() {
        guard FirebaseStart.an, !gestartet else { return }
        gestartet = true
        monitor.pathUpdateHandler = { p in
            guard p.status == .satisfied else { return }
            Task { @MainActor in ChatPostausgangLauf.shared.abarbeiten() }
        }
        monitor.start(queue: DispatchQueue(label: "yovamo.postausgang.netz"))
        abarbeiten()
    }

    func abarbeiten() {
        guard gestartet, let ich = Auth.auth().currentUser?.uid else { return }
        // nur Alben dieses Kontos (nach einem Kontowechsel lehnt der Server fremde ab)
        let warten = ChatPostausgang.alle().filter { $0.ich == ich && !beansprucht.contains($0.nachricht) }
        for cid in Set(warten.map(\.cid)) {
            let g = modelle[cid] ?? GespraechModell(cid: cid)
            modelle[cid] = g
            g.postausgangWiederherstellen()
        }
        // fertige Modelle freigeben
        for (cid, g) in modelle where g.aufgaben.isEmpty { modelle[cid] = nil }
    }
}

extension GespraechModell {
    /// Wartende Alben dieses Chats aus dem Postausgang zeigen und (falls kein anderes Modell es tut) senden
    func postausgangWiederherstellen() {
        guard FirebaseStart.an else { return }
        let ich = Auth.auth().currentUser?.uid
        for e in ChatPostausgang.alle(cid: cid) where e.ich == ich && !ausstehend.contains(where: { $0.id == e.nachricht }) {
            Task { await postausgangEinsetzen(e) }
        }
    }

    /// Hat Firestore die Nachricht schon (z. B. App wurde nach dem Speichern, vor der Bestätigung beendet)? Dann nicht
    /// neu hochladen – die Regeln verbieten Überschreiben, und der Fehlerweg würde die schon hochgeladenen Bilder löschen.
    private func schonGesendet(_ id: String) async -> Bool {
        if let d = try? await msgs.document(id).getDocument(source: .cache), d.exists { return true }
        if let d = try? await msgs.document(id).getDocument(), d.exists { return true }
        return false
    }

    private func postausgangEinsetzen(_ e: PostausgangEintrag) async {
        guard !ausstehend.contains(where: { $0.id == e.nachricht }) else { return }
        if await schonGesendet(e.nachricht) { ChatPostausgang.entfernen(e.nachricht); return }
        guard !ausstehend.contains(where: { $0.id == e.nachricht }) else { return }
        do {
            let daten = ChatPostausgang.jpegs(e)
            guard daten.count == e.fotos.count, !daten.isEmpty else { ChatPostausgang.entfernen(e.nachricht); return }
            let fotos = zip(daten, e.fotos).map { d, f in
                let b = UIImage(data: d).map { EntwurfFoto.skaliert($0, max: 720) } ?? UIImage()
                return EntwurfFoto(anzeige: b, jpeg: d, vorschauURL: f.vorschauURL, breite: f.breite, hoehe: f.hoehe, bh: f.bh ?? "",
                                   ortBreite: f.la, ortLaenge: f.lo)
            }
            for f in fotos { ChatBilder.shared.merkeVorschau(f.vorschauURL, f.anzeige) }
            let a = Ausstehend(nachricht: e.nachricht, dateien: e.dateien, fotos: fotos, text: e.text,
                               antwortAuf: e.antwortAuf.flatMap { id in
                                   // Chat nicht offen: Bezug aus der Ablage (sonst ging das Zitat verloren)
                                   nachricht(id) ?? ChatAblage.lesen(cid)[id].map { ChatNachricht(id: id, felder: $0) }
                               },
                               ziel: .init(ich: e.ich, meinName: e.meinName, partner: e.partner, partnerName: e.partnerName))
            ausstehend.append(a)
            if !ChatPostausgangLauf.shared.beansprucht.contains(a.id) { starte(a.id) }
        }
    }

    /// Angaben eines wartenden Albums für den Postausgang
    func postausgangEintrag(_ a: Ausstehend) -> PostausgangEintrag {
        PostausgangEintrag(cid: cid, nachricht: a.nachricht, dateien: a.dateien,
                           fotos: a.fotos.map { .init(vorschauURL: $0.vorschauURL, breite: $0.breite, hoehe: $0.hoehe, bh: $0.bh,
                                                      la: $0.ortBreite, lo: $0.ortLaenge) },
                           text: a.text, antwortAuf: a.antwortAuf?.id, ich: a.ziel.ich, meinName: a.ziel.meinName,
                           partner: a.ziel.partner, partnerName: a.ziel.partnerName, at: Date().timeIntervalSince1970 * 1000)
    }
}
