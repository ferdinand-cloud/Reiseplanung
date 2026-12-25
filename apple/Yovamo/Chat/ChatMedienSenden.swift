import SwiftUI
import UIKit
import ImageIO
import AVFoundation
import Observation
import FirebaseFirestore
import FirebaseStorage
import ImageIO
import OSLog
import YovamoKern

// Fotos und Sprachnachrichten senden, nativ + Storage (Ferdinand 13.12.2026, Entscheidungskarte „Nativ + Storage“).
// Format gemeinsam mit dem Umzug-Thread („Restliche Bilder in den Speicher umziehen“), lesbar für beide Apps:
// - Foto: Storage chats/{cid}/img/{id} (JPEG ≤ 1600 px, < 2 MB), Nachricht al = [{id, th (Base64-Vorschau), w, h, st: 1}]
// - Ton:  Storage chats/{cid}/vo/{id} (audio/mp4 = AAC, < 6 MB), Nachricht vo = {id, st: 1, n: 0, d, mt, wv}
// Pflicht für die Regeln: customMetadata by = eigene uid, Datei-ID [A-Za-z0-9_-]. Erst Datei, dann Nachricht;
// scheitert die Nachricht, werden die Dateien wieder gelöscht. Nie downloadURL.

/// Ein ausgewähltes Foto, fertig zum Senden.
/// `anzeige` (≤ 720 px, schon entpackt) zeigt das Foto scharf in der Eingabe, in der Blase während des Hochladens
/// und danach in der fertigen Nachricht (liegt unter dem Schlüssel der Vorschau im Bildspeicher, kein Neuladen).
nonisolated struct EntwurfFoto: Identifiable, Sendable {
    let id = UUID()
    let anzeige: UIImage
    let jpeg: Data
    let vorschauURL: String
    let breite: Int
    let hoehe: Int
    /// Blurhash (~28 Zeichen): bleibt, wenn der Server das Foto nach 30 Tagen löscht; Web zeigt Chat-Fotos nur so
    var bh = ""
    /// Ausgangsdatei für den HD-Schalter (neu verkleinern), nil nach Neustart aus dem Postausgang
    var original: Data?
    /// Aufnahmeort aus den Metadaten der Ausgangsdatei (nur aus GPS, nie der aktuelle Standort). Mitgeschickt als
    /// `al[i].la/lo` nur mit „Ort mitsenden“ (Ferdinand 18.12.2026); das gesendete JPEG selbst bleibt ohne Metadaten.
    var ortBreite: Double?
    var ortLaenge: Double?
    var hatOrt: Bool { ortBreite != nil && ortLaenge != nil }
    /// ohne Ort (Schalter aus)
    var ohneOrt: EntwurfFoto { var f = self; f.ortBreite = nil; f.ortLaenge = nil; return f }

    /// Im Hintergrund vorbereiten (vorher auf dem Haupt-Thread: ruckelte und verzögerte das Senden, Ferdinand 17.12.2026)
    static func vorbereiten(_ daten: Data, hd: Bool = false) async -> EntwurfFoto? {
        await Task.detached(priority: .userInitiated) { aus(daten, hd: hd) }.value
    }

    /// Wie `chImgData`: lange Seite ≤ 1600 px (HD: 2048 px, Speicherkonzept 17.12.2026), JPEG 0,8, bei Bedarf schlechter
    /// bis < 1,9 MB (Storage-Regeln: < 2 MB); Vorschau 260 px, 0,6; dazu Blurhash.
    /// Verkleinert mit ImageIO direkt aus der Datei (HEIC mit 12–48 MP wird nie ganz entpackt), Ausrichtung angewendet.
    static func aus(_ daten: Data, hd: Bool = false) -> EntwurfFoto? {
        let beginn = Date()
        guard let gross = verkleinert(daten, max: hd ? 2048 : 1600) else { return nil }
        var q: CGFloat = 0.8
        var jpeg = gross.jpegData(compressionQuality: q)
        while let j = jpeg, j.count > 1_900_000, q > 0.35 {
            q -= 0.12
            jpeg = gross.jpegData(compressionQuality: q)
        }
        if let j = jpeg, j.count > 1_900_000 {
            jpeg = skaliert(gross, max: 1100).jpegData(compressionQuality: 0.6)
        }
        let klein = skaliert(gross, max: 260)
        let anzeige = skaliert(gross, max: 720)
        guard let jpeg, jpeg.count < 2_000_000, let th = klein.jpegData(compressionQuality: 0.6) else { return nil }
        ChatFotoLog.log.info("Foto vorbereitet in \(Int(Date().timeIntervalSince(beginn) * 1000)) ms, \(jpeg.count / 1024) KB")
        // Aufnahmeort nur aus den Metadaten (GPS), wie FotoDatei; Kamera-Aufnahmen aus der App haben keinen
        let ort = CGImageSourceCreateWithData(daten as CFData, nil).map { FotoDatei.metadaten($0) }
        let lage = ChatFotoAnsicht.lage(ort?.0, ort?.1)
        return EntwurfFoto(anzeige: anzeige.preparingForDisplay() ?? anzeige, jpeg: jpeg,
                           vorschauURL: "data:image/jpeg;base64," + th.base64EncodedString(),
                           breite: Int(gross.size.width), hoehe: Int(gross.size.height),
                           bh: blurhash(klein), original: daten, ortBreite: lage?.0, ortLaenge: lage?.1)
    }

    /// Blurhash aus einem kleinen Bild (auf 32 px verkleinert, 4 × 3 Anteile)
    static func blurhash(_ b: UIImage) -> String {
        guard let cg = b.cgImage else { return "" }
        let k = 32 / CGFloat(max(cg.width, cg.height))
        let w = max(1, Int(CGFloat(cg.width) * k)), h = max(1, Int(CGFloat(cg.height) * k))
        var px = [UInt8](repeating: 0, count: w * h * 4)
        let ok = px.withUnsafeMutableBytes { p -> Bool in
            guard let ctx = CGContext(data: p.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return false }
            ctx.interpolationQuality = .medium
            ctx.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
            return true
        }
        return ok ? (Blurhash.kodieren(rgba: px, breite: w, hoehe: h) ?? "") : ""
    }

    /// Datei → Bild mit langer Seite ≤ `max` (ImageIO-Vorschau aus der Quelle, Ausrichtung eingerechnet)
    static func verkleinert(_ daten: Data, max m: CGFloat) -> UIImage? {
        guard let q = CGImageSourceCreateWithData(daten as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let o: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                                  kCGImageSourceCreateThumbnailWithTransform: true,
                                  kCGImageSourceShouldCacheImmediately: true,
                                  kCGImageSourceThumbnailMaxPixelSize: m]
        guard let cg = CGImageSourceCreateThumbnailAtIndex(q, 0, o as CFDictionary) else { return UIImage(data: daten).map { skaliert($0, max: m) } }
        return UIImage(cgImage: cg)
    }

    /// Lange Seite auf `max` Pixel (Maßstab 1, Ausrichtung angewendet; HEIC wird so zu JPEG)
    static func skaliert(_ b: UIImage, max m: CGFloat) -> UIImage {
        let k = min(1, m / Swift.max(b.size.width, b.size.height))
        let groesse = CGSize(width: Swift.max(1, (b.size.width * k).rounded()), height: Swift.max(1, (b.size.height * k).rounded()))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: groesse, format: f).image { _ in b.draw(in: CGRect(origin: .zero, size: groesse)) }
    }
}

/// Messpunkte beim Foto-Senden (Xcode-Konsole, Kategorie „ChatFoto“): Vorbereiten, Hochladen je Foto, Nachricht
nonisolated enum ChatFotoLog {
    static let log = Logger(subsystem: "Yovamo", category: "ChatFoto")
}

extension GespraechModell {
    /// Hochladen/Löschen außerhalb des MainActor (Storage-Referenzen und Metadaten sind nicht Sendable, Swift 6)
    nonisolated private static func hochladen(_ pfad: String, _ daten: Data, typ: String, ich: String,
                                              fortschritt: (@Sendable (Double) -> Void)? = nil) async throws {
        try Beispielschutz.pruefen()
        let m = StorageMetadata()
        m.contentType = typ
        m.customMetadata = ["by": ich]
        _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(daten, metadata: m) { p in
            if let p, p.totalUnitCount > 0 { fortschritt?(Double(p.completedUnitCount) / Double(p.totalUnitCount)) }
        }
    }

    nonisolated private static func loeschen(_ pfad: String) async {
        guard !Beispielschutz.an else { return }
        try? await Storage.storage().reference(withPath: pfad).delete()
    }

    /// Fotoalbum senden wie WhatsApp (Ferdinand 17.12.2026): die Blase steht SOFORT im Verlauf (eigene Bilder, Ladekreis),
    /// die Dateien laden gleichzeitig im Hintergrund hoch, danach wird die Nachricht mit vorher vergebener Kennung geschrieben.
    /// Sobald sie im Verlauf ankommt, ersetzt sie die wartende Blase an derselben Stelle (gleiche Bilder aus dem Speicher).
    /// Format unverändert: erst Datei, dann Nachricht (Storage-Regeln, Web liest dasselbe).
    func fotosAbschicken(_ fotos: [EntwurfFoto], text: String, antwortAuf: ChatNachricht?, ich: String,
                         meinName: String, partner: String, partnerName: String) {
        guard !fotos.isEmpty, !ich.isEmpty else { return }
        let a = Ausstehend(nachricht: msgs.document().documentID, dateien: fotos.map { _ in msgs.document().documentID },
                           fotos: fotos, text: ChatSenden.bereinigt(text), antwortAuf: antwortAuf,
                           ziel: .init(ich: ich, meinName: meinName, partner: partner, partnerName: partnerName))
        // Bilder sofort unter den Schlüsseln der fertigen Nachricht ablegen: kein Nachladen, kein Aufblitzen beim Tausch
        for f in fotos { ChatBilder.shared.merkeVorschau(f.vorschauURL, f.anzeige) }
        withAnimation(.smooth(duration: 0.25)) { ausstehend.append(a) }
        // Postausgang (Speicherkonzept 17.12.2026): Album sofort fest ablegen, übersteht Beenden der App und Netzabbruch
        let eintrag = postausgangEintrag(a), jpegs = fotos.map(\.jpeg)
        Task.detached(priority: .userInitiated) { ChatPostausgang.sichern(eintrag, jpegs: jpegs) }
        starte(a.id)
    }

    /// Wartendes Album (erneut) hochladen
    func starte(_ id: String) {
        guard let i = ausstehend.firstIndex(where: { $0.id == id }),
              !ChatPostausgangLauf.shared.beansprucht.contains(id) else { return }
        ChatPostausgangLauf.shared.beansprucht.insert(id)
        ausstehend[i].fehler = false
        ausstehend[i].anteile = Array(repeating: 0, count: ausstehend[i].fotos.count)
        let a = ausstehend[i]
        aufgaben[id] = Task { await hochladenUndSchreiben(a) }
    }

    /// Abbrechen (× im Ladekreis) oder nicht gesendetes Album verwerfen
    func verwerfen(_ id: String) {
        aufgaben[id]?.cancel()
        aufgaben[id] = nil
        ChatPostausgangLauf.shared.beansprucht.remove(id)
        Task.detached(priority: .utility) { ChatPostausgang.entfernen(id) }
        withAnimation(.smooth(duration: 0.25)) { ausstehend.removeAll { $0.id == id } }
    }

    private func hochladenUndSchreiben(_ a: Ausstehend) async {
        guard !Beispielschutz.an else { return }
        let cid = self.cid, ich = a.ziel.ich
        let beginn = Date()
        let groessen = a.fotos.map(\.jpeg.count)
        let aid = a.id
        do {
            // gleichzeitig statt nacheinander (vorher: ein Foto nach dem anderen, erst dann die Nachricht)
            try await withThrowingTaskGroup(of: Void.self) { gruppe in
                for (i, f) in a.fotos.enumerated() {
                    let pfad = "chats/\(cid)/img/\(a.dateien[i])", daten = f.jpeg
                    gruppe.addTask {
                        let t0 = Date()
                        try await Self.hochladen(pfad, daten, typ: "image/jpeg", ich: ich) { anteil in
                            Task { @MainActor [weak self] in self?.anteilSetzen(aid, i, anteil) }
                        }
                        ChatFotoLog.log.info("Foto \(i + 1) hochgeladen in \(Int(Date().timeIntervalSince(t0) * 1000)) ms (\(daten.count / 1024) KB)")
                    }
                }
                try await gruppe.waitForAll()
            }
            try Task.checkCancellation()
            let at = ChatLogik.jetztMs()
            let erw = ChatModell.shared.erwaehnungen(cid, text: a.text)
            var m = ChatSenden.textNachricht(von: ich, text: a.text, at: at, antwortAuf: a.antwortAuf, erwaehnt: erw)
            m["al"] = a.fotos.enumerated().map { i, f -> [String: Any] in
                var e: [String: Any] = ["id": a.dateien[i], "th": f.vorschauURL, "w": f.breite, "h": f.hoehe, "st": 1]
                if !f.bh.isEmpty { e["bh"] = f.bh }   // Blurhash (Speicherkonzept 17.12.2026)
                // Aufnahmeort nur mit „Ort mitsenden“ (sonst schon beim Senden entfernt, ohneOrt)
                if let la = f.ortBreite, let lo = f.ortLaenge { e["la"] = la; e["lo"] = lo }
                return e
            }
            let b = Firestore.firestore().batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: a.ziel.meinName, partner: a.ziel.partner,
                                            partnerName: a.ziel.partnerName, at: at, letzteText: a.text,
                                            ort: a.fotos.count == 1 ? "Foto" : "\(a.fotos.count) Fotos", foto: true, erwaehnt: erw),
                      forDocument: chatRef, merge: true)
            b.setData(m, forDocument: msgs.document(a.nachricht))
            // großes Bild für die Galerie gleich merken (sonst lädt das Vollbild die eben gesendete Datei wieder herunter)
            for (i, f) in a.fotos.enumerated() { ChatBilder.shared.merkeGross(cid: cid, foto: a.dateien[i], jpeg: f.jpeg) }
            // eigene Schreibvorgänge zeigt Firestore sofort: der Horcher bringt die Nachricht und löst die wartende Blase ab
            try await b.commit()
            ChatPostausgangLauf.shared.beansprucht.remove(aid)
            Task.detached(priority: .utility) { ChatPostausgang.entfernen(aid) }
            ChatFotoLog.log.info("Album gesendet nach \(Int(Date().timeIntervalSince(beginn) * 1000)) ms, \(groessen.reduce(0, +) / 1024) KB")
            aufgaben[a.id] = nil
            // falls der Horcher (z. B. offline) noch nichts gemeldet hat, bleibt die Blase, bis die Nachricht da ist
        } catch {
            for id in a.dateien { await Self.loeschen("chats/\(cid)/img/\(id)") }
            aufgaben[a.id] = nil
            ChatPostausgangLauf.shared.beansprucht.remove(aid)
            guard !(error is CancellationError), !Task.isCancelled else { return }
            ChatFotoLog.log.error("Album nicht gesendet: \(error.localizedDescription)")
            if let i = ausstehend.firstIndex(where: { $0.id == a.id }) {
                // neue Datei-Kennungen für den nächsten Versuch (Regeln verbieten Überschreiben)
                ausstehend[i].dateien = a.fotos.map { _ in msgs.document().documentID }
                ausstehend[i].fehler = true
                let e = postausgangEintrag(ausstehend[i])
                Task.detached(priority: .utility) { ChatPostausgang.angabenSichern(e) }
            }
        }
    }

    private func anteilSetzen(_ id: String, _ i: Int, _ wert: Double) {
        guard let k = ausstehend.firstIndex(where: { $0.id == id }), i < ausstehend[k].anteile.count,
              wert > ausstehend[k].anteile[i] else { return }
        ausstehend[k].anteile[i] = wert
    }

    /// PDF senden (`cxDocSend`): erst Datei nach chats/{cid}/docs/{id} (by = uid), dann Nachricht `doc`
    /// `kennung` = Nachrichten-ID der wartenden Blase (`Fehlgeschlagen.id`)
    func dokumentSenden(kennung: String, daten: Data, name: String, ich: String, meinName: String, partner: String, partnerName: String) async -> Bool {
        if Beispielschutz.an { setzeText(Beispielschutz.text); return false }
        guard !ich.isEmpty else { return false }
        if let f = ChatTeilen.dokumentFehler(name: name, typ: "application/pdf", groesse: daten.count) { setzeText(f); return false }
        let id = ChatTeilen.dokumentId(jetzt: ChatLogik.jetztMs())
        var oben = false
        do {
            try await Self.hochladen("chats/\(cid)/docs/\(id)", daten, typ: "application/pdf", ich: ich)
            oben = true
            // Zeit erst jetzt: sonst rutschte das PDF bei langsamem Netz über inzwischen geschriebene Nachrichten und galt als gelesen
            let at = ChatLogik.jetztMs()
            var m = ChatTeilen.dokument(id: id, name: name, groesse: daten.count)
            m["from"] = ich; m["at"] = at
            let b = Firestore.firestore().batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                            at: at, letzteText: "", ort: ChatTeilen.dokumentLetzte(name)),
                      forDocument: Firestore.firestore().collection("chats").document(cid), merge: true)
            b.setData(m, forDocument: Firestore.firestore().collection("chats").document(cid).collection("msgs").document(kennung))
            try await b.commit()
            return true
        } catch {
            if oben { await Self.loeschen("chats/\(cid)/docs/\(id)") }
            setzeFehler(error, was: "PDF")
            return false
        }
    }

    /// Sprachnachricht senden (AAC-Datei aus der Aufnahme)
    /// `kennung` = Nachrichten-ID der wartenden Blase (`Fehlgeschlagen.id`)
    func spracheSenden(kennung: String, datei: URL, dauer: Double, welle: String, antwortAuf: ChatNachricht?, ich: String,
                       meinName: String, partner: String, partnerName: String) async -> Bool {
        if Beispielschutz.an { setzeText(Beispielschutz.text); return false }
        guard !ich.isEmpty, let daten = try? Data(contentsOf: datei), !daten.isEmpty else { return false }
        guard daten.count < 6_000_000 else { setzeText("Die Sprachnachricht ist zu groß"); return false }
        let msgs = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        let ref = msgs.document(kennung)
        let id = ref.documentID
        var oben = false
        do {
            try await Self.hochladen("chats/\(cid)/vo/\(id)", daten, typ: "audio/mp4", ich: ich)
            oben = true
            let at = ChatLogik.jetztMs()
            var m = ChatSenden.textNachricht(von: ich, text: "", at: at, antwortAuf: antwortAuf)
            m["vo"] = ["id": id, "st": 1, "n": 0, "d": (dauer * 10).rounded() / 10, "mt": "audio/mp4", "wv": welle] as [String: Any]
            let b = Firestore.firestore().batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                            at: at, letzteText: "Sprachnachricht · " + ChatSenden.dauerText(dauer), sprache: true),
                      forDocument: Firestore.firestore().collection("chats").document(cid), merge: true)
            b.setData(m, forDocument: ref)
            try await b.commit()
            try? FileManager.default.removeItem(at: datei)
            return true
        } catch {
            if oben { await Self.loeschen("chats/\(cid)/vo/\(id)") }
            setzeFehler(error, was: "Sprachnachricht")
            return false
        }
    }
}

// MARK: - Aufnahme

/// Nimmt Sprachnachrichten als AAC auf (spielt auch in Safari/Chrome), höchstens 2 Minuten, mit Pegel für die Wellenform (`vrWave`)
@Observable
@MainActor
final class SprachAufnahme {
    static let maxDauer: TimeInterval = 120
    private(set) var laeuft = false
    /// angehalten: Chat-Info/Profil über dem Chat (Ferdinand 25.12.2026) oder unterbrochen (Anruf) – die Leiste bleibt mit
    /// „Weiter aufnehmen“, Senden und Verwerfen stehen
    private(set) var pausiert = false
    private(set) var dauer: TimeInterval = 0
    private(set) var pegel: [Double] = []
    private(set) var fehler: String?
    /// nach 2 Minuten von selbst beendet: der Chat schickt sie dann ab (Web: „Höchstens 2 Minuten – gesendet“)
    private(set) var vonSelbstBeendet = 0
    @ObservationIgnored private var startet = false
    @ObservationIgnored private var abgebrochen = false
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var takt: Timer?
    @ObservationIgnored private var datei: URL?

    func starten() async {
        guard !laeuft, !startet else { return }
        startet = true
        abgebrochen = false
        defer { startet = false }
        fehler = nil
        guard await AVAudioApplication.requestRecordPermission() else {
            fehler = "Kein Zugriff aufs Mikrofon. Erlauben in Einstellungen › Yovamo."
            return
        }
        SprachSpieler.shared.stopp()
        do {
            // nicht auf dem Hauptthread (Xcode „AVAudioSession Hang Risk“, TonSitzung.swift)
            try await TonSitzung.aktivieren(.playAndRecord, modus: .spokenAudio, optionen: [.defaultToSpeaker])
            // Chat inzwischen verlassen: keine Aufnahme im Hintergrund beginnen
            if abgebrochen { TonSitzung.beenden(); return }
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("sprache-\(UUID().uuidString).m4a")
            let r = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 48_000,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ])
            r.isMeteringEnabled = true
            guard r.record() else { TonSitzung.beenden(); fehler = "Aufnahme ließ sich nicht starten"; return }
            recorder = r
            datei = url
            pegel = []
            dauer = 0
            laeuft = true
            pausiert = false
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            taktStarten()
        } catch {
            TonSitzung.beenden()   // sonst bliebe Musik anderer Apps stumm
            fehler = "Aufnahme ließ sich nicht starten"
        }
    }

    /// `.common`: misst auch, während der Verlauf rollt (sonst griffe die Grenze von 2 Minuten zu spät)
    private func taktStarten() {
        takt?.invalidate()
        let t = Timer(timeInterval: 0.1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.messen() }
        }
        RunLoop.main.add(t, forMode: .common)
        takt = t
    }

    private func messen() {
        guard let r = recorder else { return }
        if !r.isRecording {
            // unterbrochen (Anruf): die Leiste bleibt stehen, Weiter, Senden oder Verwerfen entscheidet die Person
            takt?.invalidate()
            pausiert = true
            return
        }
        r.updateMeters()
        dauer = r.currentTime
        pegel.append(pow(10, Double(r.averagePower(forChannel: 0)) / 20))
        if dauer >= Self.maxDauer {
            // 2 Minuten voll: abschicken wie die Web-App (vorher war die Aufnahme weg)
            r.pause()
            takt?.invalidate()
            vonSelbstBeendet += 1
        }
    }

    /// Anhalten, ohne zu verwerfen: beim Öffnen der Chat-Info und jedem anderen Verdecken des Chats. Das Mikrofon ist danach aus.
    /// Wird der Chat ganz verlassen, verschwindet die Aufnahme mit ihm (`deinit` räumt die Datei weg)
    func pausieren() {
        abgebrochen = true   // eine gerade erst startende Aufnahme nicht im Hintergrund beginnen
        guard laeuft, let r = recorder else { return }
        takt?.invalidate()
        takt = nil
        guard !pausiert else { return }
        dauer = max(dauer, r.currentTime)
        r.pause()
        pausiert = true
        TonSitzung.beenden()
    }

    func weiter() async {
        guard laeuft, pausiert, !startet, recorder != nil else { return }
        startet = true
        abgebrochen = false
        defer { startet = false }
        SprachSpieler.shared.stopp()
        do { try await TonSitzung.aktivieren(.playAndRecord, modus: .spokenAudio, optionen: [.defaultToSpeaker]) } catch {
            fehler = "Aufnahme lässt sich nicht fortsetzen. Senden geht weiter."
            return
        }
        // inzwischen gesendet, verworfen oder Chat verdeckt
        guard !abgebrochen, laeuft, let r = recorder else { TonSitzung.beenden(); return }
        guard r.record() else {
            TonSitzung.beenden()
            fehler = "Aufnahme lässt sich nicht fortsetzen. Senden geht weiter."
            return
        }
        pausiert = false
        fehler = nil
        taktStarten()
    }

    deinit {
        if let datei { try? FileManager.default.removeItem(at: datei) }
    }

    /// Aufnahme beenden: Datei, Dauer und Wellenform; verwerfen = nil
    func beenden(behalten: Bool) -> (datei: URL, dauer: Double, welle: String)? {
        takt?.invalidate()
        takt = nil
        abgebrochen = true
        // ohne laufende Aufnahme nichts anfassen: `beenden` kommt bei jedem Verlassen des Chats und hielt sonst die
        // weiterlaufende Sprachnachricht an
        guard recorder != nil || datei != nil else { return nil }
        let d = recorder?.currentTime ?? dauer
        recorder?.stop()
        recorder = nil
        laeuft = false
        pausiert = false
        TonSitzung.beenden()
        guard let datei else { return nil }
        self.datei = nil
        let dd = max(d, dauer)
        guard behalten, dd >= 0.7 else {
            try? FileManager.default.removeItem(at: datei)
            if behalten { fehler = "Zu kurz – zum Aufnehmen länger sprechen" }
            return nil
        }
        return (datei, dd, ChatSenden.welle(pegel, dauer: dd))
    }
}

// MARK: - Fotos weiterleiten (Kreis neben dem Foto, WhatsApp; vorher „Alben weiterleiten ist noch nicht verfügbar“)

extension ChatModell {
    /// Album in einen anderen Chat weiterleiten: jede Datei aus diesem Chat holen und in den Ziel-Chat hochladen
    /// (Storage-Regeln: Dateien gehören je Chat, by = eigene uid), dann Nachricht `{t, fwd, al}` wie beim Senden.
    /// `nur`: einzelne Fotos des Albums (Fotoansicht leitet nur das gezeigte Foto weiter, wie WhatsApp)
    func fotosWeiterleiten(_ m: ChatNachricht, aus quelle: String, in ziel: String, nur: [AlbumBild]? = nil) async throws {
        try Beispielschutz.pruefen()
        let bilder = nur ?? m.album
        guard !ich.isEmpty, !bilder.isEmpty else { throw NSError(domain: "Chat", code: 2) }
        let msgs = db.collection("chats").document(ziel).collection("msgs")
        let ich = self.ich
        var al: [[String: Any]] = []
        var neu: [String] = []
        do {
            for b in bilder {
                guard let daten = try await Self.fotoDaten(chat: quelle, bild: b) else { throw NSError(domain: "Chat", code: 4) }
                let id = msgs.document().documentID
                try await Self.hochladen("chats/\(ziel)/img/\(id)", daten, ich: ich)
                neu.append(id)
                var e: [String: Any] = ["id": id, "th": b.vorschau, "w": b.breite, "h": b.hoehe, "st": 1]
                if !b.bh.isEmpty { e["bh"] = b.bh }
                // Ort am Foto nur weitergeben, wenn ich das Foto selbst geschickt habe (Datenschutz, 18.12.2026)
                if ChatFotoAnsicht.ortWeitergeben(m, ich: ich), let la = b.ortBreite, let lo = b.ortLaenge { e["la"] = la; e["lo"] = lo }
                al.append(e)
            }
            let at = ChatLogik.jetztMs()
            var n: [String: Any] = ["from": ich, "at": at, "t": m.text, "fwd": true]
            n["al"] = al
            let batch = db.batch()
            batch.setData(zielFelder(ziel, at: at, text: m.text, ort: al.count == 1 ? "Foto" : "\(al.count) Fotos", foto: true),
                          forDocument: db.collection("chats").document(ziel), merge: true)
            batch.setData(n, forDocument: msgs.document())
            try await batch.commit()
        } catch {
            for id in neu { try? await Storage.storage().reference(withPath: "chats/\(ziel)/img/\(id)").delete() }
            throw error
        }
    }

    nonisolated static func hochladen(_ pfad: String, _ daten: Data, ich: String, typ: String = "image/jpeg") async throws {
        try Beispielschutz.pruefen()
        let meta = StorageMetadata()
        meta.contentType = typ
        meta.customMetadata = ["by": ich]
        _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(daten, metadata: meta)
    }

    /// JPEG eines Album-Bilds: Storage `chats/{cid}/img/{id}` oder alt `msgs/{id}.img` (data-URL)
    nonisolated static func fotoDaten(chat: String, bild: AlbumBild) async throws -> Data? {
        if bild.imSpeicher {
            return try await Storage.storage().reference(withPath: "chats/\(chat)/img/\(bild.id)").data(maxSize: 4 * 1024 * 1024)
        }
        let d = try await Firestore.firestore().collection("chats").document(chat).collection("msgs").document(bild.id).getDocument()
        return (d.data()?["img"] as? String).flatMap { DatenURL.daten($0) }
    }
}
