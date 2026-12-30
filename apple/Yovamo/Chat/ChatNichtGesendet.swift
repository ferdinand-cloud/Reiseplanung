import Foundation
import FirebaseFirestore
import YovamoKern

// Nicht gesendete Nachrichten überstehen einen Neustart (Ferdinand 25.12.2026, Messenger-Punkte 2 und 13).
// Ablage: Application Support/nichtgesendet/{konto}.json plus Aufnahmen (.m4a) und PDFs (.pdf); Fotoalben haben ihren
// eigenen Postausgang (ChatPostausgang.swift).
// Texte, Abstimmungen, Orte … hält Firestore während des Sendens selbst fest und schickt sie nach einem Neustart ab. Lehnt der
// Server sie dann ab, verschwanden sie bisher ohne Hinweis. Darum steht jede von ihnen hier, bis der Server geantwortet hat.

nonisolated enum NichtGesendetOrt {
    static var ordner: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("nichtgesendet", isDirectory: true)
    }
    static func datei(_ name: String) -> URL { ordner.appendingPathComponent(name) }

    static func ablegen(_ d: Data, endung: String) -> String? {
        let name = UUID().uuidString + "." + endung
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        do { try d.write(to: datei(name), options: .atomic); return name } catch { return nil }
    }

    /// Aufnahme aus dem Zwischenordner hierher verschieben; misslingt das, bleibt sie, wo sie ist
    static func uebernehmen(_ u: URL) -> URL {
        let ziel = datei(u.lastPathComponent)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
        do { try FileManager.default.moveItem(at: u, to: ziel); return ziel } catch { return u }
    }

    static func entfernen(_ name: String) { try? FileManager.default.removeItem(at: datei(name)) }

    /// schreibt der Reihe nach, damit nie ein älterer Stand den neueren überholt
    static let reihe = DispatchQueue(label: "yovamo.nichtgesendet", qos: .userInitiated)
}

extension ChatModell {
    func nichtGesendetSichern() {
        guard FirebaseStart.an, !Beispielschutz.an, !ich.isEmpty else { return }
        let alle = fehlgeschlagen.flatMap { cid, l in
            l.map { f in
                NichtGesendet(id: f.id, cid: cid, text: f.text, antwortId: f.antwortAuf?.id, at: f.at, laeuft: f.laeuft,
                              ton: f.ton.map { .init(datei: $0.datei.lastPathComponent, dauer: $0.dauer, welle: $0.welle) }, pdf: f.pdf, roh: f.roh)
            }
        }
        let konto = ich
        NichtGesendetOrt.reihe.async { NichtGesendetAblage.speichern(alle, ordner: NichtGesendetOrt.ordner, konto: konto) }
    }

    /// beim Start bzw. nach einem Kontowechsel
    func nichtGesendetLaden() {
        guard FirebaseStart.an, !Beispielschutz.an, !ich.isEmpty else { return }
        let konto = ich
        let alle = NichtGesendetOrt.reihe.sync {
            NichtGesendetAblage.nachNeustart(NichtGesendetAblage.lesen(ordner: NichtGesendetOrt.ordner, konto: konto), ordner: NichtGesendetOrt.ordner)
        }
        guard !alle.isEmpty else { return }
        for (cid, l) in Dictionary(grouping: alle, by: \.cid) {
            let ablage = l.contains { $0.antwortId != nil } ? ChatAblage.lesen(cid) : [:]
            let da = Set((fehlgeschlagen[cid] ?? []).map(\.id))
            fehlgeschlagen[cid, default: []] += l.filter { !da.contains($0.id) }.sorted { $0.at < $1.at }.map { e in
                GespraechModell.Fehlgeschlagen(
                    id: e.id, text: e.text,
                    antwortAuf: e.antwortId.flatMap { id in ablage[id].map { ChatNachricht(id: id, felder: $0) } }, at: e.at,
                    ton: e.ton.map { .init(datei: NichtGesendetOrt.datei($0.datei), dauer: $0.dauer, welle: $0.welle) },
                    pdf: e.pdf, roh: e.roh, laeuft: e.laeuft)
            }
        }
        Task { await nichtGesendetPruefen(alle, konto: konto) }
    }

    /// Was beim Beenden noch unterwegs war: Firestore erst zu Ende senden lassen, dann beim Server nachsehen.
    /// Da = fertig, nicht da = „Nicht gesendet“ (rotes !). Ohne Netz wartet das hier, bis wieder Netz da ist.
    private func nichtGesendetPruefen(_ alle: [NichtGesendet], konto: String) async {
        var wartete: Set<String> = []
        for e in alle where e.laeuft {
            if let d = try? await nachrichtRef(e).getDocument(source: .cache), d.metadata.hasPendingWrites { wartete.insert(e.id) }
        }
        try? await db.waitForPendingWrites()
        for e in alle {
            guard ich == konto else { return }
            var da: Bool?
            do { da = try await nachrichtRef(e).getDocument(source: .server).exists }
            // keine Leseberechtigung mehr (aus der Gruppe entfernt): dann ist auch nichts angekommen
            catch { if (error as NSError).code == FirestoreErrorCode.Code.permissionDenied.rawValue { da = false } }
            guard ich == konto, let da, let i = fehlgeschlagen[e.cid]?.firstIndex(where: { $0.id == e.id }) else { continue }
            if da {
                fehlgeschlagen[e.cid]?.remove(at: i)
                if fehlgeschlagen[e.cid]?.isEmpty == true { fehlgeschlagen[e.cid] = nil }
                for n in [e.ton?.datei, e.pdf?.datei].compactMap({ $0 }) { NichtGesendetOrt.entfernen(n) }
                // erst jetzt rausgegangen: Zeitpunkt des Rausgehens zählt (wie `spaetRaus` ohne Neustart)
                if wartete.contains(e.id) {
                    GespraechModell.spaetRaus(nachrichtRef(e), chat: db.collection("chats").document(e.cid)) {
                        ChatSenden.chatFelder(cid: e.cid, ich: konto, meinName: "", partner: "", partnerName: "", at: $0,
                                              letzteText: e.roh?.letzte ?? e.text, ort: e.roh?.ort ?? "")
                    }
                }
            } else if e.laeuft {
                fehlgeschlagen[e.cid]?[i].laeuft = false
            }
        }
        nichtGesendetSichern()
    }

    private func nachrichtRef(_ e: NichtGesendet) -> DocumentReference {
        db.collection("chats").document(e.cid).collection("msgs").document(e.id)
    }
}
