import SwiftUI
import UIKit
import AVFoundation
import PDFKit
import Observation
import FirebaseFirestore
import FirebaseStorage
import YovamoKern

/// Bilder im Chat: Vorschaubilder kommen als data-URL in der Nachricht, große Album-Bilder als eigene Nachricht
/// `chats/{cid}/msgs/{fotoId}` = `{from, img}` (`chAlGet`). Speicher-Zwischenspeicher, keine Downloads per Link.
@MainActor
final class ChatBilder {
    static let shared = ChatBilder()
    private let speicher = NSCache<NSString, UIImage>()
    private var laufend: [String: Task<UIImage?, Never>] = [:]

    private init() { speicher.totalCostLimit = 60 * 1024 * 1024 }

    /// Schon entpacktes Vorschaubild oder nil (entpackt nicht selbst)
    func bereit(_ datenURL: String) -> UIImage? {
        datenURL.isEmpty ? nil : speicher.object(forKey: "v\(datenURL.count)|\(datenURL.suffix(48))" as NSString)
    }

    /// Speicherkosten = entpackte Größe (Breite × Höhe × 4 Byte), nicht die gepackten Bytes – sonst hält der
    /// Zwischenspeicher ein Vielfaches seiner Grenze (Apple NSCache: Kosten sollen den Speicherbedarf abbilden)
    nonisolated static func kosten(_ b: UIImage) -> Int { Int(b.size.width * b.size.height * b.scale * b.scale * 4) }

    /// data-URL → Bild (kleine Vorschau, im Speicher gemerkt)
    func vorschau(_ datenURL: String) -> UIImage? {
        guard !datenURL.isEmpty else { return nil }
        let k = "v\(datenURL.count)|\(datenURL.suffix(48))" as NSString
        if let b = speicher.object(forKey: k) { return b }
        guard let d = DatenURL.daten(datenURL), let b = UIImage(data: d) else { return nil }
        speicher.setObject(b, forKey: k, cost: Self.kosten(b))
        return b
    }

    /// Vorschaubilder im Hintergrund entpacken und für die Anzeige vorbereiten (Vorladen, DatenBild).
    /// `UIImage(data:)` entpackt erst beim ersten Zeichnen – auf dem Haupt-Thread; `preparingForDisplay()` zieht das vor
    /// (Fehlerprotokoll 16.12.2026: erstes Öffnen eines Chats mit Fotos ruckelte).
    func vorbereiten(_ urls: [String]) async {
        for u in urls where !u.isEmpty {
            let k = "v\(u.count)|\(u.suffix(48))" as NSString
            if speicher.object(forKey: k) != nil { continue }
            let b = await Task.detached(priority: .utility) { () -> (UIImage, Int)? in
                guard let d = DatenURL.daten(u), let b = UIImage(data: d) else { return nil }
                let fertig = b.preparingForDisplay() ?? b
                return (fertig, Int(fertig.size.width * fertig.size.height * fertig.scale * fertig.scale * 4))
            }.value
            if let b { speicher.setObject(b.0, forKey: k, cost: b.1) }
        }
    }

    /// Bytes → anzeigebereites Bild, im Hintergrund entpackt
    nonisolated static func entpacken(_ d: Data) async -> UIImage? {
        await Task.detached(priority: .userInitiated) { UIImage(data: d).map { $0.preparingForDisplay() ?? $0 } }.value
    }

    /// Großes Album-Bild aus `msgs/{fotoId}.img`
    /// `st: 1` → Storage `chats/{cid}/img/{foto}` über die Regeln (nie downloadURL), sonst alt `msgs/{foto}.img`
    func gross(cid: String, foto: String, imSpeicher: Bool = false) async -> UIImage? {
        let k = "\(cid)/\(foto)"
        if let b = speicher.object(forKey: k as NSString) { return b }
        if let t = laufend[k] { return await t.value }
        let t = Task<UIImage?, Never> {
            if imSpeicher {
                guard let d = try? await Storage.storage().reference(withPath: "chats/\(cid)/img/\(foto)").data(maxSize: 4 * 1024 * 1024) else { return nil }
                return await Self.entpacken(d)
            }
            guard let d = try? await Firestore.firestore().collection("chats").document(cid).collection("msgs").document(foto).getDocument(),
                  let s = d.data()?["img"] as? String, let bytes = DatenURL.daten(s) else { return nil }
            return await Self.entpacken(bytes)
        }
        laufend[k] = t
        let b = await t.value
        laufend[k] = nil
        if let b { speicher.setObject(b, forKey: k as NSString, cost: Int(b.size.width * b.size.height * 4)) }
        return b
    }
}

/// Bild aus einer data-URL, sonst ein ruhiger Platzhalter
/// Entpackt wird im Hintergrund (vorher im Zeichnen auf dem Haupt-Thread); schon vorbereitete Bilder erscheinen sofort.
struct DatenBild: View {
    let datenURL: String
    @State private var bild: UIImage?
    @State private var fertig = false

    var body: some View {
        let b = bild ?? ChatBilder.shared.bereit(datenURL)
        ZStack {
            Rectangle().fill(Farbe.feld)
            if let b {
                Image(uiImage: b).resizable().scaledToFill().transition(.opacity)
            } else if fertig || datenURL.isEmpty {
                Image(systemName: "photo").foregroundStyle(Farbe.leise)
            }
        }
        .task(id: datenURL) {
            guard b == nil, !datenURL.isEmpty else { return }
            await ChatBilder.shared.vorbereiten([datenURL])
            let neu = ChatBilder.shared.bereit(datenURL)
            withAnimation(.easeOut(duration: 0.2)) { bild = neu; fertig = true }
        }
    }
}

/// Vollbild für Chat-Album: Wischen links/rechts, nach unten schließen; erst Vorschau, dann das große Bild
struct ChatGalerie: View {
    let cid: String
    let bilder: [AlbumBild]
    let unterschrift: String
    @State var aktuell: String
    @Environment(\.dismiss) private var schliessen
    @State private var zug: CGFloat = 0

    var body: some View {
        TabView(selection: $aktuell) {
            ForEach(bilder) { b in
                ChatVollBild(cid: cid, bild: b).tag(b.id)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: bilder.count > 1 ? .automatic : .never))
        .background(.black.opacity(1 - min(0.6, Double(zug) / 600)))
        .offset(y: max(0, zug))
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(.white) }.tint(.white)
                .buttonStyle(.glass)
                .padding(16)
        }
        .overlay(alignment: .bottomLeading) {
            if !unterschrift.isEmpty {
                Text(unterschrift)
                    .font(.footnote)
                    .foregroundStyle(.white.opacity(0.85))
                    .padding(20)
            }
        }
        .gesture(DragGesture(minimumDistance: 20)
            .onChanged { g in if g.translation.height > 0 && abs(g.translation.width) < g.translation.height { zug = g.translation.height } }
            .onEnded { g in
                if g.translation.height > 120 || g.predictedEndTranslation.height > 400 { schliessen() }
                else { withAnimation(.spring(duration: 0.3)) { zug = 0 } }
            })
    }
}

private struct ChatVollBild: View {
    let cid: String
    let bild: AlbumBild
    @State private var gross: UIImage?

    var body: some View {
        ZStack {
            if let gross {
                Image(uiImage: gross).resizable().scaledToFit()
            } else if let v = ChatBilder.shared.vorschau(bild.vorschau) {
                Image(uiImage: v).resizable().scaledToFit().blur(radius: 6)
                ProgressView().tint(.white)
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: bild.id) { gross = await ChatBilder.shared.gross(cid: cid, foto: bild.id, imSpeicher: bild.imSpeicher) }
    }
}

// MARK: - Sprachnachrichten

/// Spielt Sprachnachrichten: Teile `{id}`, `{id}_1` … (`aud` als data-URL) laden, zusammensetzen, abspielen (`vpLoad`).
/// iPhone-Aufnahmen sind AAC (audio/mp4); Aufnahmen aus Chrome (webm) kann iOS nicht abspielen.
@Observable
@MainActor
final class SprachSpieler: NSObject, AVAudioPlayerDelegate {
    static let shared = SprachSpieler()
    private(set) var aktuell: String?
    private(set) var spielt = false
    private(set) var laedt: String?
    private(set) var fehler: [String: String] = [:]
    /// Chat und Absender der laufenden Nachricht – für die Leiste oben, wenn man den Chat verlässt (wie WhatsApp)
    private(set) var chat: String?
    private(set) var von: String?
    @ObservationIgnored private var spieler: AVAudioPlayer?
    @ObservationIgnored private var daten: [String: Data] = [:]

    /// Abspielstelle, solange es spielt alle 0,05 s nachgeführt (statt TimelineView: kein MainActor-Zugriff beim Zeichnen im Hintergrund)
    private(set) var zeit: TimeInterval = 0
    @ObservationIgnored private var takt: Task<Void, Never>?
    var dauer: TimeInterval { spieler?.duration ?? 0 }

    func umschalten(cid: String, nachricht: String, vo: Sprachnachricht, von: String = "") {
        if aktuell == nachricht, spieler != nil {
            pauseUmschalten()
            return
        }
        stopp()
        laedt = nachricht
        Task {
            defer { if laedt == nachricht { laedt = nil } }
            guard let d = await ton(cid: cid, vo: vo) else { fehler[nachricht] = "Nicht verfügbar"; return }
            do {
                try AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
                try AVAudioSession.sharedInstance().setActive(true)
                let s = try AVAudioPlayer(data: d)
                s.delegate = self
                s.prepareToPlay()
                spieler = s
                aktuell = nachricht
                chat = cid
                self.von = von
                spielt = s.play()
                mitlaufen()
            } catch {
                fehler[nachricht] = vo.mime.contains("webm") || vo.mime.contains("ogg")
                    ? "Nur in der Web-App abspielbar" : "Lässt sich nicht abspielen"
            }
        }
    }

    /// Anhalten/Weiter für die laufende Nachricht (Blase und Leiste oben)
    func pauseUmschalten() {
        guard let s = spieler else { return }
        if s.isPlaying { s.pause(); spielt = false; zeit = s.currentTime } else { s.play(); spielt = true; mitlaufen() }
    }

    func springen(anteil: Double) {
        guard let s = spieler else { return }
        s.currentTime = max(0, min(1, anteil)) * s.duration
        zeit = s.currentTime
    }

    private func mitlaufen() {
        takt?.cancel()
        takt = Task { [weak self] in
            while !Task.isCancelled {
                guard let self, self.spielt, let s = self.spieler else { return }
                self.zeit = s.currentTime
                try? await Task.sleep(for: .milliseconds(50))
            }
        }
    }

    func stopp() {
        spieler?.stop()
        spieler = nil
        takt?.cancel()
        zeit = 0
        aktuell = nil
        chat = nil
        von = nil
        spielt = false
    }

    private func ton(cid: String, vo: Sprachnachricht) async -> Data? {
        if let d = daten[vo.id] { return d }
        if vo.imSpeicher {
            guard let d = try? await Storage.storage().reference(withPath: "chats/\(cid)/vo/\(vo.id)").data(maxSize: 6 * 1024 * 1024) else { return nil }
            daten[vo.id] = d
            return d
        }
        let ref = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        var teile: [String] = []
        for id in vo.teilIds {
            guard let d = try? await ref.document(id).getDocument(), let a = d.data()?["aud"] as? String else { return nil }
            teile.append(a)
        }
        // wie die Web-App: alle Teile aneinander, dann einmal Base64 lesen
        guard let d = DatenURL.daten(teile.joined()) else { return nil }
        daten[vo.id] = d
        return d
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            self.spielt = false
            self.aktuell = nil
            self.chat = nil
            self.von = nil
            self.takt?.cancel()
            self.zeit = 0
        }
    }
}

// MARK: - PDF

/// PDF aus Storage `chats/{cid}/docs/{id}` über die Regeln (nie downloadURL), als Bereich von unten
struct ChatPDF: View {
    let cid: String
    let dokument: ChatDokument
    @Environment(\.dismiss) private var schliessen
    @State private var datei: URL?
    @State private var fehler = false

    var body: some View {
        NavigationStack {
            Group {
                if let datei {
                    PDFAnsicht(url: datei)
                } else if fehler {
                    ContentUnavailableView("PDF nicht verfügbar", systemImage: "doc", description: Text("Das Dokument ließ sich nicht laden."))
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(dokument.name.isEmpty ? "Dokument" : dokument.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                // links bleibt frei, × rechts (Prüfliste); Teilen daneben
                ToolbarItem(placement: .topBarTrailing) {
                    if let datei { ShareLink(item: datei) }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }.tint(Farbe.text)
                }
            }
        }
        .task {
            let ziel = FileManager.default.temporaryDirectory
                .appendingPathComponent("chat-\(dokument.id)")
                .appendingPathExtension("pdf")
            if FileManager.default.fileExists(atPath: ziel.path) { datei = ziel; return }
            do {
                let d = try await Storage.storage().reference(withPath: "chats/\(cid)/docs/\(dokument.id)").data(maxSize: 10 * 1024 * 1024)
                try d.write(to: ziel, options: .atomic)
                datei = ziel
            } catch {
                fehler = true
            }
        }
    }
}

private struct PDFAnsicht: UIViewRepresentable {
    let url: URL
    func makeUIView(context: Context) -> PDFView {
        let v = PDFView()
        v.autoScales = true
        v.document = PDFDocument(url: url)
        return v
    }
    func updateUIView(_ v: PDFView, context: Context) {}
}

/// Alte Einzelbild-Nachricht (`img`) im Vollbild, nach unten wegwischen
struct EinzelBild: View {
    let datenURL: String
    @Environment(\.dismiss) private var schliessen
    @State private var zug: CGFloat = 0

    var body: some View {
        ZStack {
            Color.black.opacity(1 - min(0.6, Double(zug) / 600)).ignoresSafeArea()
            if let b = ChatBilder.shared.vorschau(datenURL) {
                Image(uiImage: b).resizable().scaledToFit().offset(y: max(0, zug))
            }
        }
        .overlay(alignment: .topTrailing) {
            Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(.white) }.tint(.white)
                .buttonStyle(.glass)
                .padding(16)
        }
        .gesture(DragGesture(minimumDistance: 20)
            .onChanged { g in if g.translation.height > 0 { zug = g.translation.height } }
            .onEnded { g in
                if g.translation.height > 120 || g.predictedEndTranslation.height > 400 { schliessen() }
                else { withAnimation(.spring(duration: 0.3)) { zug = 0 } }
            })
    }
}
