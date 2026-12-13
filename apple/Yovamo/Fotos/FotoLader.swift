import SwiftUI
import UIKit
import FirebaseFirestore
import FirebaseStorage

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

    /// Vorschaubild (kurze Seite ~ `kante` pt) oder volles Bild (`kante` = nil)
    func bild(reise: String, foto: String, kante: CGFloat? = nil) async -> UIImage? {
        let schluessel = "\(foto)|\(kante.map { Int($0) } ?? 0)"
        if let b = speicher.object(forKey: schluessel as NSString) { return b }
        if let t = laufend[schluessel] { return await t.value }
        let t = Task<UIImage?, Never> { [ordner] in
            guard let daten = await Self.daten(reise: reise, foto: foto, ordner: ordner),
                  let voll = UIImage(data: daten) else { return nil }
            guard let kante else { return voll }
            let skala: CGFloat = 3
            let f = kante * skala / max(1, min(voll.size.width, voll.size.height))
            if f >= 1 { return voll }
            return await voll.byPreparingThumbnail(ofSize: CGSize(width: voll.size.width * f, height: voll.size.height * f)) ?? voll
        }
        laufend[schluessel] = t
        let b = await t.value
        laufend[schluessel] = nil
        if let b { speicher.setObject(b, forKey: schluessel as NSString, cost: Int(b.size.width * b.size.height * b.scale * b.scale * 4)) }
        return b
    }

    private static func daten(reise: String, foto: String, ordner: URL) async -> Data? {
        let datei = ordner.appendingPathComponent(foto.replacingOccurrences(of: "/", with: "_") + ".jpg")
        if let d = try? Data(contentsOf: datei) { return d }
        do {
            let dok = try await Firestore.firestore().collection("trips").document(reise)
                .collection("photos").document(foto).getDocument()
            let v = dok.data() ?? [:]
            var d: Data?
            if let alt = v["data"] as? String {
                // „data:image/jpeg;base64,…“ oder reines Base64
                let teil = alt.split(separator: ",", maxSplits: 1).last.map(String.init) ?? alt
                d = Data(base64Encoded: teil)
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

/// Quadratisches Vorschaubild, lädt selbst
struct FotoKachel: View {
    let reise: String
    let foto: String
    var kante: CGFloat = 64
    @State private var bild: UIImage?
    @State private var fehlt = false

    var body: some View {
        ZStack {
            Rectangle().fill(Farbe.feld)
            if let bild {
                Image(uiImage: bild).resizable().scaledToFill()
            } else if fehlt {
                Image(systemName: "photo").foregroundStyle(Farbe.leise)
            } else {
                ProgressView().controlSize(.small)
            }
        }
        .frame(width: kante, height: kante)
        .clipShape(RoundedRectangle(cornerRadius: 10))
        .task(id: foto) {
            bild = await FotoLader.shared.bild(reise: reise, foto: foto, kante: kante)
            fehlt = bild == nil
        }
    }
}

/// Vollbild-Galerie: Wischen links/rechts, nach unten schließen (wie die Web-App)
struct FotoGalerie: View {
    let reise: String
    let fotos: [String]
    @State var aktuell: String
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        TabView(selection: $aktuell) {
            ForEach(fotos, id: \.self) { f in
                VollFoto(reise: reise, foto: f).tag(f)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: fotos.count > 1 ? .automatic : .never))
        .background(.black)
        .ignoresSafeArea()
        .overlay(alignment: .topTrailing) {
            Button(role: .close) { schliessen() }
                .buttonStyle(.glass)
                .padding(16)
        }
        .gesture(DragGesture(minimumDistance: 30).onEnded { g in
            if g.translation.height > 120 && abs(g.translation.width) < 80 { schliessen() }
        })
    }
}

struct VollFoto: View {
    let reise: String
    let foto: String
    @State private var bild: UIImage?

    var body: some View {
        ZStack {
            if let bild {
                Image(uiImage: bild).resizable().scaledToFit()
            } else {
                ProgressView().tint(.white)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task(id: foto) { bild = await FotoLader.shared.bild(reise: reise, foto: foto) }
    }
}
