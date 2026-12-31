import SwiftUI
import UIKit
import ImageIO
import FirebaseFirestore
import YovamoKern
import FirebaseStorage

// Zuständig: Thread „Fotos und Profil in der iPhone-App bauen“ (apple/ZUSTAENDIGKEIT.md).
// Schnittstelle stabil halten: FotoLader.shared.bild(reise:foto:kante:), FotoKachel(reise:foto:kante:),
// FotoGalerie(reise:fotos:aktuell:) werden von anderen Bereichen benutzt.

/// Woher ein Bild kommt
nonisolated enum FotoQuelle: Hashable, Sendable, Identifiable {
    /// Reisefoto: Dokument `trips/{reise}/photos/{foto}`, Bild in Storage oder alt als Base64
    case reise(reise: String, foto: String)
    /// Bild aus einem Dokumentfeld: alt `data:image/…;base64,…` (oder reines Base64),
    /// neu `st:{Pfad}` = Datei in Storage (Profilbild `photoSt`, Fotos in `recs`/`pub`), gelesen über die Regeln
    case daten(String)
    /// Story-Bild: `st: 1` → Storage `stories/{von}/{story}`, sonst alt `stories/{von}/items/{story}/img/0` Feld `d` (Base64)
    case story(von: String, story: String)

    var id: String {
        switch self {
        case let .reise(r, f): return "r|\(r)|\(f)"
        case let .story(u, s): return "s|\(u)|\(s)"
        case let .daten(d): return "d|\(d.count)|\(d.hashValue)|\(d.suffix(24))"
        }
    }

    /// Kann beim nächsten Versuch da sein (Datei wird vielleicht gerade hochgeladen); Motive und Beispielfotos nicht
    @MainActor var kommtVomServer: Bool {
        guard FirebaseStart.an else { return false }
        switch self {
        case let .reise(_, f): return !f.hasPrefix("mo:") && !f.hasPrefix("bsp:")
        case let .daten(d): return d.hasPrefix("st:")
        case .story: return true
        }
    }
}

/// Reisefotos laden wie die Web-App (`phGet`/`fstLoad`): Dokument `trips/{reise}/photos/{foto}`;
/// `st: 1` → Bild aus Storage `trips/{reise}/fotos/{foto}` über die Regeln (nie downloadURL),
/// sonst alt `data` (Base64 in Firestore). Zwischenspeicher: Speicher + Gerät (Caches, löscht iOS bei Platzmangel).
@MainActor
final class FotoLader {
    static let shared = FotoLader()

    private let speicher = NSCache<NSString, UIImage>()
    private var laufend: [String: Task<UIImage?, Never>] = [:]
    private let ordner: URL = {
        let u = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("fotos", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }()

    private init() { speicher.totalCostLimit = 80 * 1024 * 1024 }

    /// Größe der Fotos im Gerätespeicher (Einstellungen › Offline und Speicher)
    nonisolated static func geraeteGroesse() -> Int64 {
        let u = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("fotos", isDirectory: true)
        guard let e = FileManager.default.enumerator(at: u, includingPropertiesForKeys: [.totalFileAllocatedSizeKey]) else { return 0 }
        var summe: Int64 = 0
        for case let f as URL in e {
            summe += Int64((try? f.resourceValues(forKeys: [.totalFileAllocatedSizeKey]).totalFileAllocatedSize) ?? 0)
        }
        return summe
    }

    /// Fotos aus dem Gerätespeicher löschen (werden bei Bedarf neu geladen)
    func geraetLeeren() {
        speicher.removeAllObjects()
        try? FileManager.default.removeItem(at: ordner)
        try? FileManager.default.createDirectory(at: ordner, withIntermediateDirectories: true)
    }

    /// Vorschaubild (kurze Seite ~ `kante` pt) oder volles Bild (`kante` = nil)
    func bild(reise: String, foto: String, kante: CGFloat? = nil) async -> UIImage? {
        await bild(.reise(reise: reise, foto: foto), kante: kante)
    }

    /// Bild aus beliebiger Quelle, gleicher Zwischenspeicher
    func bild(_ quelle: FotoQuelle, kante: CGFloat? = nil) async -> UIImage? {
        let schluessel = "\(quelle.id)|\(kante.map { Int($0) } ?? 0)"
        if let b = speicher.object(forKey: schluessel as NSString) { return b }
        if let t = laufend[schluessel] { return await t.value }
        let netz = FirebaseStart.an   // Vorschau ohne Firebase: nur Gerät und Base64
        // Ganz im Hintergrund: Datei lesen, Base64, Entpacken, Verkleinern (vorher lief das auf dem Haupt-Thread,
        // weil der Lader am MainActor hängt – erstes Öffnen von Chats/Profil ruckelte, Fehlerprotokoll 16.12.2026)
        let t = Task.detached(priority: .userInitiated) { [ordner] () async -> UIImage? in
            let daten: Data?
            switch quelle {
            // Titelbild-Kennungen (Entwurf A, 20.12.2026): gezeichnetes Motiv aus den Assets, Mediathek-Titelbild aus Storage
            case let .reise(_, foto) where foto.hasPrefix("mo:"):
                guard let b = UIImage(named: "titel-" + String(foto.dropFirst(3))) else { return nil }
                return b.preparingForDisplay() ?? b
            // Beispielreise im Rundgang: Foto aus dem App-Paket
            case let .daten(text) where text.hasPrefix("bsp:"):
                guard let b = UIImage(named: "beispiel-" + String(text.dropFirst(4))) else { return nil }
                return b.preparingForDisplay() ?? b
            case let .reise(_, foto) where foto.hasPrefix("bsp:"):
                guard let b = UIImage(named: "beispiel-" + String(foto.dropFirst(4))) else { return nil }
                return b.preparingForDisplay() ?? b
            case let .reise(_, foto) where foto.hasPrefix("st:"):
                daten = await Self.ausSpeicher(String(foto.dropFirst(3)), ordner: ordner, netz: netz)
            case let .reise(reise, foto): daten = await Self.daten(reise: reise, foto: foto, ordner: ordner, netz: netz)
            case let .daten(text):
                if text.hasPrefix("st:") {
                    daten = await Self.ausSpeicher(String(text.dropFirst(3)), ordner: ordner, netz: netz)
                } else {
                    daten = Self.dekodieren(text)
                }
            case let .story(von, story):
                daten = netz ? await Self.story(von: von, story: story, ordner: ordner) : nil
            }
            guard let daten else { return nil }
            // Vorschau direkt in Zielgröße entpacken (ImageIO), nicht erst das volle Foto (bis ~48 MB) und dann verkleinern
            // (Apple WWDC18 „Image and Graphics Best Practices“: Downsampling mit CGImageSourceCreateThumbnailAtIndex)
            if let kante, let klein = Self.verkleinert(daten, kurzeSeitePx: kante * 3) { return klein }
            guard let voll = UIImage(data: daten) else { return nil }
            return voll.preparingForDisplay() ?? voll
        }
        laufend[schluessel] = t
        let b = await t.value
        laufend[schluessel] = nil
        if let b { speicher.setObject(b, forKey: schluessel as NSString, cost: Int(b.size.width * b.size.height * b.scale * b.scale * 4)) }
        return b
    }

    /// Foto mit kurzer Seite ≈ `kurzeSeitePx` entpacken, ohne das volle Bild in den Speicher zu holen.
    /// nil, wenn das Foto ohnehin kleiner ist (dann normal entpacken) oder ImageIO es nicht lesen kann.
    nonisolated static func verkleinert(_ daten: Data, kurzeSeitePx: CGFloat) -> UIImage? {
        let ohneZwischenspeicher = [kCGImageSourceShouldCache: false] as CFDictionary
        guard let quelle = CGImageSourceCreateWithData(daten as CFData, ohneZwischenspeicher),
              let eig = CGImageSourceCopyPropertiesAtIndex(quelle, 0, nil) as? [CFString: Any],
              let b = (eig[kCGImagePropertyPixelWidth] as? NSNumber)?.doubleValue,
              let h = (eig[kCGImagePropertyPixelHeight] as? NSNumber)?.doubleValue, b > 0, h > 0 else { return nil }
        let kurz = min(b, h), lang = max(b, h)
        guard kurz > kurzeSeitePx else { return nil }
        let optionen = [kCGImageSourceCreateThumbnailFromImageAlways: true,
                        kCGImageSourceCreateThumbnailWithTransform: true,
                        kCGImageSourceShouldCacheImmediately: true,
                        kCGImageSourceThumbnailMaxPixelSize: Int((lang * kurzeSeitePx / kurz).rounded(.up))] as CFDictionary
        guard let cg = CGImageSourceCreateThumbnailAtIndex(quelle, 0, optionen) else { return nil }
        return UIImage(cgImage: cg)
    }

    /// Eben hochgeladenes Reisefoto gleich auf dem Gerät ablegen (kein zweiter Download)
    func vormerken(reise: String, foto: String, jpeg: Data) {
        let datei = ordner.appendingPathComponent(foto.replacingOccurrences(of: "/", with: "_") + ".jpg")
        try? jpeg.write(to: datei, options: .atomic)
    }

    /// Eben hochgeladene Storage-Datei („trips/…/titel/…“) gleich auf dem Gerät ablegen, gleicher Name wie `ausSpeicher`
    func vormerken(speicher pfad: String, daten: Data) {
        let datei = ordner.appendingPathComponent("st_" + pfad.replacingOccurrences(of: "/", with: "_"))
        try? daten.write(to: datei, options: .atomic)
    }

    /// Eigene Story, die gerade geteilt wird: sofort zeigen, ohne Server und ohne zweiten Download
    func vormerken(story: String, von: String, jpeg: Data) {
        vormerken(speicher: "stories/\(von)/\(story)", daten: jpeg)
        guard let b = UIImage(data: jpeg) else { return }
        speicher.setObject(b, forKey: "\(FotoQuelle.story(von: von, story: story).id)|0" as NSString, cost: Int(b.size.width * b.size.height * 4))
    }

    /// Schon geladen? (für sofortiges Zeichnen ohne Ladeumriss)
    func sofort(_ quelle: FotoQuelle, kante: CGFloat? = nil) -> UIImage? {
        speicher.object(forKey: "\(quelle.id)|\(kante.map { Int($0) } ?? 0)" as NSString)
    }

    /// „data:image/jpeg;base64,…“ oder reines Base64
    nonisolated static func dekodieren(_ text: String) -> Data? {
        let teil = text.split(separator: ",", maxSplits: 1).last.map(String.init) ?? text
        return Data(base64Encoded: teil, options: .ignoreUnknownCharacters)
    }

    /// Datei aus Storage über die Regeln (nie downloadURL), auf dem Gerät zwischengespeichert.
    /// Nur Pfade unserer Bereiche, kein „..“.
    nonisolated private static func ausSpeicher(_ pfad: String, ordner: URL, netz: Bool = true) async -> Data? {
        let erlaubt = ["profiles/", "recs/", "pub/", "stories/", "trips/", "chats/"]
        guard erlaubt.contains(where: pfad.hasPrefix), !pfad.contains("..") else { return nil }
        let datei = ordner.appendingPathComponent("st_" + pfad.replacingOccurrences(of: "/", with: "_"))
        if let d = try? Data(contentsOf: datei) { return d }
        guard netz else { return nil }
        guard let d = try? await Storage.storage().reference(withPath: pfad).data(maxSize: 4 * 1024 * 1024) else { return nil }
        try? d.write(to: datei, options: .atomic)
        return d
    }

    /// Story: Dokument lesen; `st: 1` → Storage, sonst alt img/0. Unbekannt → erst img/0, dann Storage.
    nonisolated private static func story(von: String, story: String, ordner: URL) async -> Data? {
        guard Kennung.gueltig(von), Kennung.gueltig(story) else { return nil }
        let item = Firestore.firestore().collection("stories").document(von).collection("items").document(story)
        let v = (try? await item.getDocument())?.data()
        if v?["st"] != nil {
            return await ausSpeicher("stories/\(von)/\(story)", ordner: ordner)
        }
        let alt = (try? await item.collection("img").document("0").getDocument())?.data()?["d"] as? String
        if let d = alt.flatMap(dekodieren) { return d }
        return await ausSpeicher("stories/\(von)/\(story)", ordner: ordner)
    }

    nonisolated private static func daten(reise: String, foto: String, ordner: URL, netz: Bool) async -> Data? {
        let datei = ordner.appendingPathComponent(foto.replacingOccurrences(of: "/", with: "_") + ".jpg")
        if let d = try? Data(contentsOf: datei) { return d }
        guard netz, Kennung.gueltig(reise), Kennung.gueltig(foto) else { return nil }
        do {
            let dok = try await Firestore.firestore().collection("trips").document(reise)
                .collection("photos").document(foto).getDocument()
            let v = dok.data() ?? [:]
            var d: Data?
            if let alt = v["data"] as? String {
                d = dekodieren(alt)
            } else if v["st"] != nil {
                d = try await Storage.storage().reference(withPath: "trips/\(reise)/fotos/\(foto)").data(maxSize: 4 * 1024 * 1024)
            }
            if let d { try? d.write(to: datei, options: .atomic) }
            return d
        } catch {
            return nil
        }
    }
}

/// Quadratisches Vorschaubild, lädt selbst (Reisefoto)
struct FotoKachel: View {
    let reise: String
    let foto: String
    var kante: CGFloat = 64

    var body: some View {
        FotoFlaeche(quelle: .reise(reise: reise, foto: foto), kante: kante)
            .frame(width: kante, height: kante)
            .clipShape(RoundedRectangle(cornerRadius: 10))
    }
}

/// Füllt den gegebenen Rahmen mit dem Bild (beschnitten). Laden: ruhiger Umriss, Bild blendet weich ein (BEWEGUNG.md 8.1).
struct FotoFlaeche: View {
    let quelle: FotoQuelle
    /// Kante des Vorschaubilds in pt (nil = volles Bild)
    var kante: CGFloat? = 64
    @State private var bild: UIImage?
    @State private var fehlt = false
    /// Sekunden bis zum nächsten Versuch
    private static let nachsehen: [Double] = [0, 5, 10, 20, 40, 60, 60]

    var body: some View {
        Rectangle().fill(Farbe.feld)
            .overlay {
                if let bild {
                    Image(uiImage: bild).resizable().scaledToFill()
                        .transition(.opacity)
                } else if fehlt {
                    Image(systemName: "photo").foregroundStyle(Farbe.leise)
                }
            }
            .clipped()
            // .clipped() schneidet nur das Bild ab, nicht die Tippfläche: ohne
            // contentShape fängt ein hohes Foto Tipps über seiner Zelle ab
            // (Profil: Reiter über dem Raster öffnete das Foto, 14.12.)
            .contentShape(Rectangle())
            .task(id: quelle) {
                if let b = FotoLader.shared.sofort(quelle, kante: kante) { bild = b; return }
                // Neues Foto anderer: Die Reise nennt es schon, die Datei kommt erst nach dem Hochladen an. Solange die Fläche
                // zu sehen ist, selbst noch einmal nachsehen statt für immer „fehlt“ zu zeigen (Web `phSpaeter`, 31.12.2026)
                for warten in Self.nachsehen {
                    if warten > 0 {
                        try? await Task.sleep(for: .seconds(warten))
                        guard !Task.isCancelled else { return }
                        if !Netz.shared.online { continue }
                    }
                    let b = await FotoLader.shared.bild(quelle, kante: kante)
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeOut(duration: 0.25)) { bild = b }
                    fehlt = b == nil
                    if b != nil || !quelle.kommtVomServer { return }
                }
            }
    }
}
