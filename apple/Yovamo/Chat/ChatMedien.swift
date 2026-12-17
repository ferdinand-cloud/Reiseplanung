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

    /// Eigenes, eben gewähltes Foto unter dem Schlüssel seiner Vorschau ablegen: die wartende Blase und danach die fertige
    /// Nachricht zeigen es sofort und scharf (≤ 720 px statt der 260-px-Vorschau), ohne Nachladen (WhatsApp-Art, 17.12.2026)
    func merkeVorschau(_ datenURL: String, _ bild: UIImage) {
        guard !datenURL.isEmpty else { return }
        let k = "v\(datenURL.count)|\(datenURL.suffix(48))" as NSString
        speicher.setObject(bild, forKey: k, cost: Int(bild.size.width * bild.size.height * 4))
    }

    /// Eben hochgeladenes großes Bild für die Galerie merken (sonst lädt das Vollbild die eigene Datei wieder herunter)
    func merkeGross(cid: String, foto: String, jpeg: Data) {
        let k = "\(cid)/\(foto)" as NSString
        guard speicher.object(forKey: k) == nil else { return }
        Task.detached(priority: .utility) { ChatFotoAblage.ablegen(cid: cid, foto: foto, jpeg) }
        Task {
            guard let b = await Self.entpacken(jpeg) else { return }
            speicher.setObject(b, forKey: k, cost: Int(b.size.width * b.size.height * 4))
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
            // erst vom Gerät (Ablage wie WhatsApp, 17.12.2026), dann aus dem Netz – und dort ablegen
            if let d = await Task.detached(priority: .userInitiated, operation: { ChatFotoAblage.lesen(cid: cid, foto: foto) }).value,
               let b = await Self.entpacken(d) { return b }
            guard FirebaseStart.an else { return nil }
            if imSpeicher {
                guard let d = try? await Storage.storage().reference(withPath: "chats/\(cid)/img/\(foto)").data(maxSize: 4 * 1024 * 1024) else { return nil }
                Task.detached(priority: .utility) { ChatFotoAblage.ablegen(cid: cid, foto: foto, d) }
                return await Self.entpacken(d)
            }
            guard let d = try? await Firestore.firestore().collection("chats").document(cid).collection("msgs").document(foto).getDocument(),
                  let s = d.data()?["img"] as? String, let bytes = DatenURL.daten(s) else { return nil }
            Task.detached(priority: .utility) { ChatFotoAblage.ablegen(cid: cid, foto: foto, bytes) }
            return await Self.entpacken(bytes)
        }
        laufend[k] = t
        let b = await t.value
        laufend[k] = nil
        if let b { speicher.setObject(b, forKey: k as NSString, cost: Int(b.size.width * b.size.height * 4)) }
        return b
    }
}

/// Chat-Fotos auf dem Gerät wie bei WhatsApp (Ferdinand 17.12.2026): große Bilder bleiben nach dem ersten Laden bzw.
/// Senden auf dem iPhone (nicht in der Mediathek), damit sie nach einem Neustart und offline sofort da sind und nicht
/// erneut aus Firebase geladen werden. Ordner Application Support/chatfotos (iOS leert ihn NICHT von selbst, anders als
/// Caches). Seit 17.12.2026 IM normalen iPhone-iCloud-Backup (Ferdinand, Speicherkonzept: der Server hält Chat-Fotos
/// später nur 30 Tage, danach gibt es sie nur noch auf den Geräten); die frühere Ausnahme wird beim Start zurückgenommen.
/// Obergrenze 500 MB (Ferdinand), darüber werden die am längsten nicht angesehenen zuerst gelöscht.
/// Größe und Leeren: Einstellungen › Offline und Speicher.
nonisolated enum ChatFotoAblage {
    static let grenze: Int64 = 500 * 1024 * 1024
    /// nach dem Aufräumen höchstens so viel (Luft, damit nicht bei jedem Foto aufgeräumt wird)
    static let ziel: Int64 = 450 * 1024 * 1024
    private static let sperre = NSLock()

    static var ordner: URL {
        let u = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent("chatfotos", isDirectory: true)
        if !FileManager.default.fileExists(atPath: u.path) {
            try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        }
        return u
    }

    /// Frühere Ausnahme vom iCloud-Backup zurücknehmen (einmal beim Start, gilt für den Ordner samt Inhalt)
    static func insBackup() {
        var u = ordner
        if (try? u.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup) == true {
            var v = URLResourceValues()
            v.isExcludedFromBackup = false
            try? u.setResourceValues(v)
        }
    }

    static func datei(cid: String, foto: String) -> URL {
        let name = "\(cid)_\(foto)".map { $0.isLetter || $0.isNumber || $0 == "_" || $0 == "-" ? $0 : "_" }
        return ordner.appendingPathComponent(String(name) + ".jpg")
    }

    /// Bytes vom Gerät; merkt sich „zuletzt angesehen“ (Änderungsdatum) für das Aufräumen
    static func lesen(cid: String, foto: String) -> Data? {
        let u = datei(cid: cid, foto: foto)
        guard let d = try? Data(contentsOf: u) else { return nil }
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: u.path)
        return d
    }

    static func ablegen(cid: String, foto: String, _ d: Data) {
        guard !d.isEmpty else { return }
        try? d.write(to: datei(cid: cid, foto: foto), options: .atomic)
        aufraeumen()
    }

    /// Belegter Platz in Bytes
    static func groesse() -> Int64 { dateien().reduce(0) { $0 + $1.groesse } }

    static func leeren() {
        sperre.lock(); defer { sperre.unlock() }
        try? FileManager.default.removeItem(at: ordner)
    }

    /// über der Grenze: die am längsten nicht angesehenen zuerst löschen, bis höchstens `ziel` belegt ist
    static func aufraeumen(grenze: Int64 = grenze, ziel: Int64 = ziel) {
        sperre.lock(); defer { sperre.unlock() }
        let alle = dateien()
        var summe = alle.reduce(0) { $0 + $1.groesse }
        guard summe > grenze else { return }
        for f in alle.sorted(by: { $0.zuletzt < $1.zuletzt }) {
            guard summe > ziel else { break }
            if (try? FileManager.default.removeItem(at: f.url)) != nil { summe -= f.groesse }
        }
    }

    private static func dateien() -> [(url: URL, groesse: Int64, zuletzt: Date)] {
        let k: [URLResourceKey] = [.totalFileAllocatedSizeKey, .contentModificationDateKey]
        let liste = (try? FileManager.default.contentsOfDirectory(at: ordner, includingPropertiesForKeys: k)) ?? []
        return liste.map { u in
            let v = try? u.resourceValues(forKeys: Set(k))
            return (u, Int64(v?.totalFileAllocatedSize ?? 0), v?.contentModificationDate ?? .distantPast)
        }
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
    /// gezoomtes Bild: kein Blättern, kein Nach-unten-Schließen (sonst kämpfen die Gesten)
    @State private var gezoomt = false

    var body: some View {
        TabView(selection: $aktuell) {
            ForEach(bilder) { b in
                ChatVollBild(cid: cid, bild: b, gezoomt: $gezoomt).tag(b.id)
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
        .scrollDisabled(gezoomt)
        .gesture(DragGesture(minimumDistance: 20)
            .onChanged { g in if g.translation.height > 0 && abs(g.translation.width) < g.translation.height { zug = g.translation.height } }
            .onEnded { g in
                if g.translation.height > 120 || g.predictedEndTranslation.height > 400 { schliessen() }
                else { withAnimation(.spring(duration: 0.3)) { zug = 0 } }
            }, isEnabled: !gezoomt)
    }
}

private struct ChatVollBild: View {
    let cid: String
    let bild: AlbumBild
    @Binding var gezoomt: Bool
    @State private var gross: UIImage?

    var body: some View {
        ZStack {
            if let gross {
                // zwei Finger zoomen, Doppeltipp vergrößert/zurück, gezoomt verschieben (wie WhatsApp/Fotos, 17.12.2026)
                ChatZoomBild(bild: gross, gezoomt: $gezoomt)
            } else if let v = ChatBilder.shared.vorschau(bild.vorschau) {
                Image(uiImage: v).resizable().scaledToFit().blur(radius: 6)
                ProgressView().tint(.white)
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: bild.id) {
            // Vorschau/Oberflächentests ohne Firebase: Vorschaubild als großes Bild (zoombar)
            guard FirebaseStart.an else { gross = ChatBilder.shared.vorschau(bild.vorschau); return }
            gross = await ChatBilder.shared.gross(cid: cid, foto: bild.id, imSpeicher: bild.imSpeicher)
        }
    }
}

/// Zoombares Bild mit UIScrollView (Apples eigene Zoom-Physik): Zusammenziehen 1–4×, Doppeltipp 2,5× an der Stelle bzw. zurück.
/// Solange gezoomt ist, sperrt die Galerie Blättern und Nach-unten-Schließen (`gezoomt`).
struct ChatZoomBild: UIViewRepresentable {
    let bild: UIImage
    @Binding var gezoomt: Bool

    func makeCoordinator() -> Koordinator { Koordinator(gezoomt: $gezoomt) }

    /// legt das Bild bei jeder Größenänderung (Drehen, erstes Layout) neu in die Fläche, solange nicht gezoomt ist
    final class Flaeche: UIScrollView {
        weak var bildAnsicht: UIImageView?
        override func layoutSubviews() {
            super.layoutSubviews()
            guard zoomScale <= 1.001, let v = bildAnsicht, bounds.size != .zero else { return }
            v.frame = CGRect(origin: .zero, size: bounds.size)
            contentSize = bounds.size
        }
    }

    func makeUIView(context: Context) -> UIScrollView {
        let s = Flaeche()
        s.delegate = context.coordinator
        s.minimumZoomScale = 1
        s.maximumZoomScale = 4
        s.bouncesZoom = true
        s.showsVerticalScrollIndicator = false
        s.showsHorizontalScrollIndicator = false
        s.contentInsetAdjustmentBehavior = .never
        s.backgroundColor = .clear
        let v = UIImageView(image: bild)
        v.contentMode = .scaleAspectFit
        v.isUserInteractionEnabled = true
        s.addSubview(v)
        s.bildAnsicht = v
        context.coordinator.bildAnsicht = v
        let doppel = UITapGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.doppeltipp(_:)))
        doppel.numberOfTapsRequired = 2
        s.addGestureRecognizer(doppel)
        s.accessibilityIdentifier = "foto-zoom"
        return s
    }

    func updateUIView(_ s: UIScrollView, context: Context) {
        guard let v = context.coordinator.bildAnsicht else { return }
        if v.image !== bild { v.image = bild }
    }

    @MainActor
    final class Koordinator: NSObject, UIScrollViewDelegate {
        var bildAnsicht: UIImageView?
        let gezoomt: Binding<Bool>
        init(gezoomt: Binding<Bool>) { self.gezoomt = gezoomt }

        func viewForZooming(in scrollView: UIScrollView) -> UIView? { bildAnsicht }

        func scrollViewDidZoom(_ s: UIScrollView) {
            let z = s.zoomScale > 1.01
            if gezoomt.wrappedValue != z { gezoomt.wrappedValue = z }
        }

        @objc func doppeltipp(_ g: UITapGestureRecognizer) {
            guard let s = g.view as? UIScrollView, let v = bildAnsicht else { return }
            if s.zoomScale > 1.01 {
                s.setZoomScale(1, animated: true)
            } else {
                let p = g.location(in: v), k: CGFloat = 2.5
                let w = s.bounds.width / k, h = s.bounds.height / k
                s.zoom(to: CGRect(x: p.x - w / 2, y: p.y - h / 2, width: w, height: h), animated: true)
            }
        }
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
        // erst vom Gerät (Ablage wie WhatsApp, Speicherkonzept 17.12.2026), dann aus dem Netz – und dort ablegen
        if let d = await Task.detached(priority: .userInitiated, operation: { ChatTonAblage.lesen(cid: cid, id: vo.id) }).value {
            daten[vo.id] = d
            return d
        }
        guard let d = await Self.tonLaden(cid: cid, vo: vo) else { return nil }
        daten[vo.id] = d
        Task.detached(priority: .utility) { ChatTonAblage.ablegen(cid: cid, id: vo.id, d) }
        return d
    }

    /// Ton aus dem Netz: Storage-Datei (`st: 1`) oder alte Base64-Teile in `msgs`
    static func tonLaden(cid: String, vo: Sprachnachricht) async -> Data? {
        if vo.imSpeicher {
            return try? await Storage.storage().reference(withPath: "chats/\(cid)/vo/\(vo.id)").data(maxSize: 6 * 1024 * 1024)
        }
        let ref = Firestore.firestore().collection("chats").document(cid).collection("msgs")
        var teile: [String] = []
        for id in vo.teilIds {
            guard let d = try? await ref.document(id).getDocument(), let a = d.data()?["aud"] as? String else { return nil }
            teile.append(a)
        }
        // wie die Web-App: alle Teile aneinander, dann einmal Base64 lesen
        return DatenURL.daten(teile.joined())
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
