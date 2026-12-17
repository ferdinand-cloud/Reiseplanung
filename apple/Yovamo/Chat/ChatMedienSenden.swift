import SwiftUI
import UIKit
import ImageIO
import AVFoundation
import Observation
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

// Fotos und Sprachnachrichten senden, nativ + Storage (Ferdinand 13.12.2026, Entscheidungskarte „Nativ + Storage“).
// Format gemeinsam mit dem Umzug-Thread („Restliche Bilder in den Speicher umziehen“), lesbar für beide Apps:
// - Foto: Storage chats/{cid}/img/{id} (JPEG ≤ 1600 px, < 2 MB), Nachricht al = [{id, th (Base64-Vorschau), w, h, st: 1}]
// - Ton:  Storage chats/{cid}/vo/{id} (audio/mp4 = AAC, < 6 MB), Nachricht vo = {id, st: 1, n: 0, d, mt, wv}
// Pflicht für die Regeln: customMetadata by = eigene uid, Datei-ID [A-Za-z0-9_-]. Erst Datei, dann Nachricht;
// scheitert die Nachricht, werden die Dateien wieder gelöscht. Nie downloadURL.

/// Ein ausgewähltes Foto, fertig zum Senden
nonisolated struct EntwurfFoto: Identifiable, Sendable {
    let id = UUID()
    let vorschau: UIImage
    let jpeg: Data
    let vorschauURL: String
    let breite: Int
    let hoehe: Int

    /// Bild verkleinern wie `chImgData`: lange Seite ≤ 1600 px, JPEG 0,8, bei Bedarf schlechter bis < 1,9 MB; Vorschau 260 px, 0,6.
    /// Im Hintergrund aufrufen (`imHintergrund`). Entpackt per ImageIO direkt in Zielgröße statt das volle Foto (12–48 MP)
    /// zu entpacken und zweimal neu zu zeichnen (Apple WWDC18 „Image and Graphics Best Practices“; vorher fror der Chat
    /// bei mehreren Fotos ein, Fehlerprotokoll 16.12.2026 Apple-Leistungsregeln).
    static func aus(_ daten: Data) -> EntwurfFoto? {
        guard let gross = Self.verkleinert(daten, lang: 1600) else { return nil }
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
        guard let jpeg, jpeg.count < 2_000_000, let th = klein.jpegData(compressionQuality: 0.6) else { return nil }
        return EntwurfFoto(vorschau: klein, jpeg: jpeg, vorschauURL: "data:image/jpeg;base64," + th.base64EncodedString(),
                           breite: Int(gross.size.width), hoehe: Int(gross.size.height))
    }

    /// wie `aus`, aber abseits des Haupt-Threads
    static func imHintergrund(_ daten: Data) async -> EntwurfFoto? {
        await Task.detached(priority: .userInitiated) { aus(daten) }.value
    }

    /// Lange Seite höchstens `lang` Pixel, Ausrichtung angewendet (HEIC wird so zu JPEG), ohne das volle Bild zu entpacken
    static func verkleinert(_ daten: Data, lang: CGFloat) -> UIImage? {
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, [kCGImageSourceShouldCache: false] as CFDictionary) else { return nil }
        let optionen = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceShouldCacheImmediately: true,
                        kCGImageSourceThumbnailMaxPixelSize: Int(lang)] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(quelle, 0, optionen) else { return UIImage(data: daten).map { skaliert($0, max: lang) } }
        return UIImage(cgImage: cg)
    }

    /// Lange Seite auf `max` Pixel (Maßstab 1, Ausrichtung angewendet)
    static func skaliert(_ b: UIImage, max m: CGFloat) -> UIImage {
        let k = min(1, m / Swift.max(b.size.width, b.size.height))
        let groesse = CGSize(width: Swift.max(1, (b.size.width * k).rounded()), height: Swift.max(1, (b.size.height * k).rounded()))
        let f = UIGraphicsImageRendererFormat()
        f.scale = 1
        f.opaque = true
        return UIGraphicsImageRenderer(size: groesse, format: f).image { _ in b.draw(in: CGRect(origin: .zero, size: groesse)) }
    }
}

extension GespraechModell {
    /// Hochladen/Löschen außerhalb des MainActor (Storage-Referenzen und Metadaten sind nicht Sendable, Swift 6)
    nonisolated private static func hochladen(_ pfad: String, _ daten: Data, typ: String, ich: String) async throws {
        let m = StorageMetadata()
        m.contentType = typ
        m.customMetadata = ["by": ich]
        _ = try await Storage.storage().reference(withPath: pfad).putDataAsync(daten, metadata: m)
    }

    nonisolated private static func loeschen(_ pfad: String) async {
        try? await Storage.storage().reference(withPath: pfad).delete()
    }

    /// Fotoalbum senden (mit Text als Bildunterschrift)
    func fotosSenden(_ fotos: [EntwurfFoto], text: String, antwortAuf: ChatNachricht?, ich: String,
                     meinName: String, partner: String, partnerName: String) async -> Bool {
        guard !fotos.isEmpty, !ich.isEmpty else { return false }
        let msgs = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        let ids = fotos.map { _ in msgs.document().documentID }
        var hochgeladen: [String] = []
        do {
            for (i, f) in fotos.enumerated() {
                try await Self.hochladen("chats/\(cid)/img/\(ids[i])", f.jpeg, typ: "image/jpeg", ich: ich)
                hochgeladen.append(ids[i])
            }
            let t = ChatSenden.bereinigt(text)
            let at = ChatLogik.jetztMs()
            var m = ChatSenden.textNachricht(von: ich, text: t, at: at, antwortAuf: antwortAuf)
            m["al"] = fotos.enumerated().map { i, f in
                ["id": ids[i], "th": f.vorschauURL, "w": f.breite, "h": f.hoehe, "st": 1] as [String: Any]
            }
            let b = Firestore.firestore().batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                            at: at, letzteText: t, ort: fotos.count == 1 ? "Foto" : "\(fotos.count) Fotos", foto: true),
                      forDocument: Firestore.firestore().collection("chats").document(cid), merge: true)
            b.setData(m, forDocument: msgs.document())
            try await b.commit()
            return true
        } catch {
            for id in hochgeladen { await Self.loeschen("chats/\(cid)/img/\(id)") }
            setzeFehler(error, was: "Fotos")
            return false
        }
    }

    /// PDF senden (`cxDocSend`): erst Datei nach chats/{cid}/docs/{id} (by = uid), dann Nachricht `doc`
    func dokumentSenden(daten: Data, name: String, ich: String, meinName: String, partner: String, partnerName: String) async -> Bool {
        guard !ich.isEmpty else { return false }
        if let f = ChatTeilen.dokumentFehler(name: name, typ: "application/pdf", groesse: daten.count) { setzeText(f); return false }
        let at = ChatLogik.jetztMs()
        let id = ChatTeilen.dokumentId(jetzt: at)
        var oben = false
        do {
            try await Self.hochladen("chats/\(cid)/docs/\(id)", daten, typ: "application/pdf", ich: ich)
            oben = true
            var m = ChatTeilen.dokument(id: id, name: name, groesse: daten.count)
            m["from"] = ich; m["at"] = at
            let b = Firestore.firestore().batch()
            b.setData(ChatSenden.chatFelder(cid: cid, ich: ich, meinName: meinName, partner: partner, partnerName: partnerName,
                                            at: at, letzteText: "", ort: ChatTeilen.dokumentLetzte(name)),
                      forDocument: Firestore.firestore().collection("chats").document(cid), merge: true)
            b.setData(m, forDocument: Firestore.firestore().collection("chats").document(cid).collection("msgs").document())
            try await b.commit()
            return true
        } catch {
            if oben { await Self.loeschen("chats/\(cid)/docs/\(id)") }
            setzeFehler(error, was: "PDF")
            return false
        }
    }

    /// Sprachnachricht senden (AAC-Datei aus der Aufnahme)
    func spracheSenden(datei: URL, dauer: Double, welle: String, antwortAuf: ChatNachricht?, ich: String,
                       meinName: String, partner: String, partnerName: String) async -> Bool {
        guard !ich.isEmpty, let daten = try? Data(contentsOf: datei), !daten.isEmpty else { return false }
        guard daten.count < 6_000_000 else { setzeText("Die Sprachnachricht ist zu groß"); return false }
        let msgs = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        let ref = msgs.document()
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
    private(set) var dauer: TimeInterval = 0
    private(set) var pegel: [Double] = []
    private(set) var fehler: String?
    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var takt: Timer?
    @ObservationIgnored private var datei: URL?

    func starten() async {
        fehler = nil
        guard await AVAudioApplication.requestRecordPermission() else {
            fehler = "Kein Zugriff aufs Mikrofon. Erlauben in Einstellungen › Yovamo."
            return
        }
        SprachSpieler.shared.stopp()
        do {
            let s = AVAudioSession.sharedInstance()
            try s.setCategory(.playAndRecord, mode: .spokenAudio, options: [.defaultToSpeaker])
            try s.setActive(true)
            let url = FileManager.default.temporaryDirectory.appendingPathComponent("sprache-\(UUID().uuidString).m4a")
            let r = try AVAudioRecorder(url: url, settings: [
                AVFormatIDKey: kAudioFormatMPEG4AAC,
                AVSampleRateKey: 44_100,
                AVNumberOfChannelsKey: 1,
                AVEncoderBitRateKey: 48_000,
                AVEncoderAudioQualityKey: AVAudioQuality.medium.rawValue
            ])
            r.isMeteringEnabled = true
            guard r.record(forDuration: Self.maxDauer) else { fehler = "Aufnahme ließ sich nicht starten"; return }
            recorder = r
            datei = url
            pegel = []
            dauer = 0
            laeuft = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            takt = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
                MainActor.assumeIsolated { self?.messen() }
            }
        } catch {
            fehler = "Aufnahme ließ sich nicht starten"
        }
    }

    private func messen() {
        guard let r = recorder else { return }
        if !r.isRecording { laeuft = false; takt?.invalidate(); return }
        r.updateMeters()
        dauer = r.currentTime
        pegel.append(pow(10, Double(r.averagePower(forChannel: 0)) / 20))
    }

    /// Aufnahme beenden: Datei, Dauer und Wellenform; verwerfen = nil
    func beenden(behalten: Bool) -> (datei: URL, dauer: Double, welle: String)? {
        takt?.invalidate()
        takt = nil
        let d = recorder?.currentTime ?? dauer
        recorder?.stop()
        recorder = nil
        laeuft = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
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
