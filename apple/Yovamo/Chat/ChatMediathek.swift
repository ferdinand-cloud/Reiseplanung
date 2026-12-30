import SwiftUI
import UIKit
import Photos
import PhotosUI
import PencilKit
import AVFoundation
import YovamoKern

// Chat › Plus › Mediathek wie WhatsApp (Ferdinand 19.12.2026, Screenshots IMG_3505/3506):
// - Eigenes Raster aus der Mediathek (PhotoKit) statt der eingebetteten Auswahl von Apple. Die lief in einem eigenen
//   Prozess: im halb offenen Bereich ließ sich kein Foto antippen, und nach dem Wählen erschien kein Senden-Knopf.
// - Tipp wählt ein Foto: es schrumpft auf 88 %, blaue Reihenfolge-Nummer oben rechts (BEWEGUNG 7 Nr. 5).
// - Sobald etwas gewählt ist, steht unten die Zeile wie bei WhatsApp: links Bearbeiten (Stift),
//   Mitte „Bildunterschrift hinzufügen“, rechts Senden mit Anzahl.
// - Ohne Fotozugriff (abgelehnt) bleibt die Auswahl von Apple, mit derselben Zeile darunter.

/// Woher die gewählten Fotos kommen
enum MediathekQuelle {
    /// Kennungen aus der Mediathek (eigenes Raster, mit Fotozugriff)
    case kennungen([String])
    /// Auswahl von Apple (ohne Fotozugriff)
    case auswahl([PhotosPickerItem])
}

/// Lesen aus der Mediathek. Alles `nonisolated`: PhotoKit antwortet im Hintergrund (Swift-6-Absturzfalle, README).
enum MediathekDaten {
    /// neueste Fotos zuerst (ganze Mediathek oder ein Album)
    nonisolated static func neueste(_ hoechstens: Int = 600, album: String? = nil) -> [String] {
        let o = PHFetchOptions()
        o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        o.fetchLimit = hoechstens
        let r: PHFetchResult<PHAsset>
        if let album {
            guard let c = PHAssetCollection.fetchAssetCollections(withLocalIdentifiers: [album], options: nil).firstObject else { return [] }
            o.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            r = PHAsset.fetchAssets(in: c, options: o)
        } else {
            r = PHAsset.fetchAssets(with: .image, options: o)
        }
        return (0..<r.count).map { r.object(at: $0).localIdentifier }
    }

    /// Ein Album der Mediathek für den Reiter „Alben“ (wie WhatsApp: Titelbild, Name, Anzahl)
    nonisolated struct Album: Sendable, Identifiable {
        let id: String
        let name: String
        let anzahl: Int
        let titelbild: String?
    }

    /// Alben wie in der Fotos-App: zuerst die wichtigsten Systemalben (Zuletzt, Favoriten, Selfies, Bildschirmfotos …),
    /// dann die eigenen Alben; leere Alben fallen weg
    nonisolated static func alben() -> [Album] {
        let system: [PHAssetCollectionSubtype] = [.smartAlbumUserLibrary, .smartAlbumFavorites, .smartAlbumSelfPortraits,
                                                  .smartAlbumPanoramas, .smartAlbumScreenshots, .smartAlbumLivePhotos]
        var aus: [Album] = []
        func dazu(_ c: PHAssetCollection) {
            let o = PHFetchOptions()
            o.predicate = NSPredicate(format: "mediaType == %d", PHAssetMediaType.image.rawValue)
            o.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
            let r = PHAsset.fetchAssets(in: c, options: o)
            guard r.count > 0 else { return }
            aus.append(Album(id: c.localIdentifier, name: c.localizedTitle ?? "Album", anzahl: r.count, titelbild: r.firstObject?.localIdentifier))
        }
        for t in system {
            PHAssetCollection.fetchAssetCollections(with: .smartAlbum, subtype: t, options: nil).enumerateObjects { c, _, _ in dazu(c) }
        }
        PHCollectionList.fetchTopLevelUserCollections(with: nil).enumerateObjects { c, _, _ in
            if let a = c as? PHAssetCollection { dazu(a) }
        }
        return aus
    }

    /// Vorschaubild fürs Raster (Kante in Pixeln)
    nonisolated static func vorschau(_ kennung: String, kante: CGFloat) async -> UIImage? {
        guard let a = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: nil).firstObject else { return nil }
        let o = PHImageRequestOptions()
        o.deliveryMode = .highQualityFormat
        o.resizeMode = .fast
        o.isNetworkAccessAllowed = true
        return await withCheckedContinuation { (fertig: CheckedContinuation<UIImage?, Never>) in
            PHImageManager.default().requestImage(for: a, targetSize: CGSize(width: kante, height: kante),
                                                  contentMode: .aspectFill, options: o) { bild, _ in
                fertig.resume(returning: bild)
            }
        }
    }

    /// Ausgangsdatei (HEIC/JPEG mit Metadaten) zum Senden
    nonisolated static func daten(_ kennung: String) async -> Data? {
        guard let a = PHAsset.fetchAssets(withLocalIdentifiers: [kennung], options: nil).firstObject else { return nil }
        let o = PHImageRequestOptions()
        o.deliveryMode = .highQualityFormat
        o.version = .current
        o.isNetworkAccessAllowed = true
        return await withCheckedContinuation { (fertig: CheckedContinuation<Data?, Never>) in
            PHImageManager.default().requestImageDataAndOrientation(for: a, options: o) { d, _, _, _ in
                fertig.resume(returning: d)
            }
        }
    }
}

/// Raster der Mediathek im Plus-Bereich: drei Spalten, Tipp wählt/abwählt
struct MediathekRaster: View {
    @Binding var gewaehlt: [String]
    /// nil = ganze Mediathek (Reiter „Fotos“), sonst ein Album (Reiter „Alben“)
    var album: String? = nil
    @State private var kennungen: [String] = []
    @State private var geladen = false

    var body: some View {
        Group {
            if geladen && kennungen.isEmpty {
                Text("Keine Fotos in der Mediathek.")
                    .font(.footnote).foregroundStyle(Farbe.leise)
                    .padding(24)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
                    ForEach(kennungen, id: \.self) { k in
                        MediathekZelle(kennung: k, nummer: ChatMediathekAuswahl.nummer(gewaehlt, k)) {
                            gewaehlt = ChatMediathekAuswahl.umschalten(gewaehlt, k)
                        }
                    }
                }
            }
        }
        .sensoryFeedback(.selection, trigger: gewaehlt)
        .task(id: album) {
            if ChatPlusVorschau.beispiel {
                kennungen = (0..<60).map { "beispiel-\($0)" }
            } else {
                let a = album
                kennungen = await Task.detached(priority: .userInitiated) { MediathekDaten.neueste(album: a) }.value
            }
            geladen = true
        }
    }
}

/// Reiter „Alben“ (wie WhatsApp): zwei Spalten mit Titelbild, Name und Anzahl; zuerst die eigenen Reisefotos (Jovamo),
/// dann die Alben der Mediathek. Tipp öffnet das Album im selben Raster.
struct MediathekAlben: View {
    let reiseTitelbild: (reise: String, foto: String)?
    let oeffnen: (PlusAlbum) -> Void
    @State private var alben: [MediathekDaten.Album] = []

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 14), count: 2), alignment: .leading, spacing: 18) {
            Button { oeffnen(.reisefotos) } label: {
                karte(name: "Reisefotos", anzahl: nil) {
                    if let t = reiseTitelbild { FotoFlaeche(quelle: .reise(reise: t.reise, foto: t.foto), kante: 360) }
                    else { Image(systemName: "suitcase").fein(28).foregroundStyle(Farbe.leise) }
                }
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("chat-plus-album-reisefotos")
            ForEach(alben) { a in
                Button { oeffnen(.mediathek(id: a.id, name: a.name)) } label: {
                    karte(name: a.name, anzahl: a.anzahl) { AlbumTitelbild(kennung: a.titelbild) }
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 8)
        .task {
            guard !ChatPlusVorschau.beispiel else { return }
            alben = await Task.detached(priority: .userInitiated) { MediathekDaten.alben() }.value
        }
    }

    private func karte<B: View>(name: String, anzahl: Int?, @ViewBuilder bild: () -> B) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay { bild() }
                .background(Farbe.feld)
                .clipShape(.rect(cornerRadius: 10))
            Text(name).font(.subheadline).foregroundStyle(Farbe.text).lineLimit(1)
            if let anzahl { Text("\(anzahl)").font(.caption).foregroundStyle(Farbe.leise) }
        }
        .contentShape(Rectangle())
    }
}

private struct AlbumTitelbild: View {
    let kennung: String?
    @State private var bild: UIImage?
    var body: some View {
        Group {
            if let bild { Image(uiImage: bild).resizable().scaledToFill() } else { Color.clear }
        }
        .task(id: kennung) {
            guard let kennung else { return }
            bild = await MediathekDaten.vorschau(kennung, kante: 360)
        }
    }
}

private struct MediathekZelle: View {
    let kennung: String
    let nummer: Int?
    let tippen: () -> Void
    @State private var bild: UIImage?

    var body: some View {
        Button(action: tippen) {
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    if let bild { Image(uiImage: bild).resizable().scaledToFill() }
                    else if let n = ChatPlusVorschau.beispielNummer(kennung) { Farbe.tage[n % Farbe.tage.count] }
                    else { Farbe.feld }
                }
                .clipped()
                .contentShape(Rectangle())
                .scaleEffect(nummer == nil ? 1 : 0.88)
                .overlay(alignment: .topTrailing) {
                    if let nummer {
                        Text("\(nummer)")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Farbe.aufAkzent)
                            .frame(width: 24, height: 24)
                            .akzentFlaeche(Circle())
                            .overlay(Circle().stroke(.white, lineWidth: 1.5))
                            .padding(6)
                            .transition(.scale.combined(with: .opacity))
                    }
                }
                .animation(.snappy(duration: 0.22), value: nummer)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(nummer.map { "Foto \($0) ausgewählt" } ?? "Foto auswählen")
        .accessibilityIdentifier("chat-mediathek-foto")
        .task(id: kennung) {
            guard ChatPlusVorschau.beispielNummer(kennung) == nil else { return }
            bild = await MediathekDaten.vorschau(kennung, kante: 360)
        }
    }
}

/// Untere Zeile wie WhatsApp: Bearbeiten · Bildunterschrift · Senden mit Anzahl
struct MediathekSendeLeiste: View {
    let anzahl: Int
    @Binding var unterschrift: String
    /// Schalter „1“ rechts im Feld wie WhatsApp (nur bei einem Foto); an = keine Bildunterschrift
    var einmal: Binding<Bool>?
    let bearbeiten: () -> Void
    let senden: () -> Void

    var body: some View {
        HStack(alignment: .bottom, spacing: 10) {
            Button(action: bearbeiten) {
                Image(systemName: "pencil")
                    .font(.system(size: 21, weight: .regular))
                    .foregroundStyle(.white)
                    .frame(width: 48, height: 48)
                    .background(Color(white: 0.2), in: .rect(cornerRadius: 12))
            }
            .buttonStyle(FlaechenStil())
            .accessibilityLabel("Fotos bearbeiten")
            .accessibilityIdentifier("chat-mediathek-bearbeiten")

            TextField(einmal?.wrappedValue == true ? "Einmalansicht" : "Bildunterschrift hinzufügen", text: $unterschrift, axis: .vertical)
                .lineLimit(1...4)
                .disabled(einmal?.wrappedValue == true)
                .padding(.leading, 16)
                .padding(.trailing, einmal == nil ? 16 : 48)
                .padding(.vertical, 13)
                .overlay(alignment: .trailing) {
                    if let einmal { EinmalSchalter(an: einmal, groesse: 26).padding(.trailing, 2) }
                }
                .frame(minHeight: 48)
                .glassEffect(.regular, in: .rect(cornerRadius: 24))
                .accessibilityIdentifier("chat-mediathek-unterschrift")

            SendenKnopf(anzahl: anzahl, senden: senden)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

/// Runder Senden-Knopf mit Anzahl oben rechts (WhatsApp)
struct SendenKnopf: View {
    let anzahl: Int
    let senden: () -> Void

    var body: some View {
        Button(action: senden) {
            Image(systemName: "paperplane.fill")
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(Farbe.aufAkzent)
                .frame(width: 50, height: 50)
                .akzentFlaeche(Circle())
                .overlay(alignment: .topTrailing) {
                    Text("\(anzahl)")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(Farbe.aufAkzent)
                        .frame(minWidth: 21, minHeight: 21)
                        .akzentFlaeche(Circle())
                        .overlay(Circle().stroke(.white, lineWidth: 1.5))
                        .offset(x: 5, y: -5)
                }
        }
        .buttonStyle(FlaechenStil())
        .accessibilityLabel(anzahl == 1 ? "Foto senden" : "\(anzahl) Fotos senden")
        .accessibilityIdentifier("chat-mediathek-senden")
    }
}

/// Bearbeiten vor dem Senden (Stift in der unteren Zeile, wie WhatsApp): Fotos blättern, drehen, zeichnen, entfernen,
/// Bildunterschrift, HD bleibt wie gewählt. × schließt, die Fotos bleiben im Entwurf über dem Eingabefeld.
struct ChatFotoBearbeiten: View {
    @Binding var fotos: [EntwurfFoto]
    @Binding var unterschrift: String
    let hd: Bool
    let senden: () -> Void
    @Environment(\.dismiss) private var schliessen
    @State private var seite: UUID?
    @State private var zeichnen = false
    @State private var zeichnung = PKDrawing()
    @State private var farbe = 0
    @State private var arbeitet = false
    @State private var flaeche: CGSize = .zero
    @State private var gezoomt = false

    private static let farben: [UIColor] = [.white, .black, .systemRed, .systemYellow, .systemGreen, .systemBlue]

    private var index: Int? {
        guard !fotos.isEmpty else { return nil }
        return fotos.firstIndex { $0.id == seite } ?? 0
    }

    var body: some View {
        VStack(spacing: 0) {
            kopf
            if zeichnen { farbReihe }
            GeometryReader { geo in
                ZStack {
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(fotos) { f in
                                // In der Auflösung, in der es verschickt wird (1600 px, HD 2048 px), und zoombar wie in der
                                // Fotoansicht – vorher nur die 720-px-Vorschau, verpixelt (Ferdinand 19.12.2026, wie WhatsApp)
                                BearbeitenSeite(foto: f, zoom: !zeichnen && !arbeitet, gezoomt: $gezoomt)
                                    .frame(width: geo.size.width, height: geo.size.height)
                                    .id(f.id)
                            }
                        }
                        .scrollTargetLayout()
                    }
                    .scrollGrundAus()
                    .scrollIndicators(.hidden)
                    .scrollTargetBehavior(.paging)
                    .scrollPosition(id: $seite)
                    .scrollDisabled(zeichnen || arbeitet || gezoomt)

                    if zeichnen, let i = index {
                        let r = AVMakeRect(aspectRatio: fotos[i].anzeige.size, insideRect: CGRect(origin: .zero, size: geo.size))
                        ZeichenFlaeche(zeichnung: $zeichnung, farbe: Self.farben[farbe])
                            .frame(width: r.width, height: r.height)
                            .position(x: r.midX, y: r.midY)
                    }
                    if arbeitet { ProgressView().tint(.white) }
                }
                .onAppear { flaeche = geo.size }
                .onChange(of: geo.size) { _, s in flaeche = s }
            }
            fuss
        }
        .background(Color.black.ignoresSafeArea())
        .environment(\.colorScheme, .dark)
        .onAppear { if seite == nil { seite = fotos.first?.id } }
        .onChange(of: fotos.isEmpty) { _, leer in if leer { schliessen() } }
    }

    private var kopf: some View {
        HStack(spacing: 6) {
            if zeichnen {
                rund("arrow.uturn.backward", "Rückgängig") {
                    if !zeichnung.strokes.isEmpty { zeichnung.strokes.removeLast() }
                }
                .disabled(zeichnung.strokes.isEmpty)
                Spacer()
                Button("Fertig") { Task { await zeichnungAnwenden(); zeichnen = false } }
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 44)
                    .glassEffect(.regular.interactive(), in: .capsule)
                    .disabled(arbeitet)
            } else {
                rund("rotate.left", "Drehen") { Task { await drehen() } }
                rund("scribble", "Zeichnen") { zeichnung = PKDrawing(); zeichnen = true }
                    .accessibilityIdentifier("chat-bearbeiten-zeichnen")
                rund("trash", "Foto entfernen") { entfernen() }
                Spacer()
                rund("xmark", "Schließen") { schliessen() }
            }
        }
        .disabled(arbeitet)
        .padding(.horizontal, 12)
        .padding(.top, 6)
        .padding(.bottom, 8)
    }

    private var farbReihe: some View {
        HStack(spacing: 14) {
            ForEach(Self.farben.indices, id: \.self) { i in
                Button { farbe = i } label: {
                    Circle().fill(Color(uiColor: Self.farben[i]))
                        .frame(width: 26, height: 26)
                        .overlay(Circle().stroke(.white, lineWidth: farbe == i ? 3 : 1))
                        .scaleEffect(farbe == i ? 1.15 : 1)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Farbe \(i + 1)")
            }
        }
        .animation(.snappy(duration: 0.2), value: farbe)
        .padding(.bottom, 8)
    }

    private var fuss: some View {
        VStack(spacing: 10) {
            if fotos.count > 1 {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(fotos) { f in
                            Button { withAnimation(.smooth) { seite = f.id } } label: {
                                Image(uiImage: f.anzeige).resizable().scaledToFill()
                                    .frame(width: 48, height: 48)
                                    .clipShape(.rect(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(f.id == fotos[index ?? 0].id ? Farbe.akzent : .clear, lineWidth: 2))
                            }
                            .buttonStyle(FlaechenStil())
                            .accessibilityLabel("Foto \((fotos.firstIndex { $0.id == f.id } ?? 0) + 1) von \(fotos.count)")
                        }
                    }
                    .padding(.horizontal, 12)
                }
                .scrollGrundAus()
                .disabled(zeichnen || arbeitet)
            }
            HStack(alignment: .bottom, spacing: 10) {
                TextField("Bildunterschrift hinzufügen", text: $unterschrift, axis: .vertical)
                    .lineLimit(1...4)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 13)
                    .frame(minHeight: 48)
                    .glassEffect(.regular, in: .rect(cornerRadius: 24))
                SendenKnopf(anzahl: fotos.count) {
                    Task {
                        if zeichnen { await zeichnungAnwenden(); zeichnen = false }
                        schliessen()
                        senden()
                    }
                }
                .disabled(arbeitet)
            }
            .padding(.horizontal, 12)
        }
        .padding(.bottom, 8)
    }

    private func rund(_ symbol: String, _ name: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .regular))
                .foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: Circle())
        }
        .buttonStyle(FlaechenStil())
        .accessibilityLabel(name)
    }

    // MARK: Bearbeiten

    /// Grundlage zum Bearbeiten: Ausgangsdatei (≤ 2048 px), sonst das Anzeigebild
    private func basis(_ f: EntwurfFoto) -> UIImage {
        f.original.flatMap { EntwurfFoto.verkleinert($0, max: 2048) } ?? f.anzeige
    }

    private func entfernen() {
        guard let i = index else { return }
        let naechste = fotos.indices.contains(i + 1) ? fotos[i + 1].id : (i > 0 ? fotos[i - 1].id : nil)
        fotos.remove(at: i)
        seite = naechste
    }

    /// 90° nach links drehen (wie WhatsApp)
    private func drehen() async {
        guard let i = index else { return }
        let b = basis(fotos[i])
        let s = CGSize(width: b.size.height, height: b.size.width)
        let format = UIGraphicsImageRendererFormat()
        format.scale = b.scale
        let neu = UIGraphicsImageRenderer(size: s, format: format).image { k in
            k.cgContext.translateBy(x: 0, y: s.height)
            k.cgContext.rotate(by: -.pi / 2)
            b.draw(in: CGRect(origin: .zero, size: b.size))
        }
        await ersetzen(fotos[i].id, durch: neu)
    }

    /// Zeichnung ins Foto übernehmen (in voller Größe, Farben wie gezeichnet)
    private func zeichnungAnwenden() async {
        guard let i = index, !zeichnung.strokes.isEmpty else { return }
        let b = basis(fotos[i])
        let r = AVMakeRect(aspectRatio: fotos[i].anzeige.size, insideRect: CGRect(origin: .zero, size: flaeche))
        guard r.width > 0 else { return }
        var ueber = UIImage()
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            ueber = zeichnung.image(from: CGRect(origin: .zero, size: r.size), scale: b.size.width * b.scale / r.width)
        }
        let format = UIGraphicsImageRendererFormat()
        format.scale = b.scale
        let neu = UIGraphicsImageRenderer(size: b.size, format: format).image { _ in
            let voll = CGRect(origin: .zero, size: b.size)
            b.draw(in: voll)
            ueber.draw(in: voll)
        }
        await ersetzen(fotos[i].id, durch: neu)
        zeichnung = PKDrawing()
    }

    /// Bearbeitetes Bild neu vorbereiten; Aufnahmeort (aus der Ausgangsdatei) bleibt am Foto
    private func ersetzen(_ id: UUID, durch b: UIImage) async {
        arbeitet = true
        defer { arbeitet = false }
        guard let d = b.jpegData(compressionQuality: 0.92), var n = await EntwurfFoto.vorbereiten(d, hd: hd),
              let i = fotos.firstIndex(where: { $0.id == id }) else { return }
        n.ortBreite = fotos[i].ortBreite
        n.ortLaenge = fotos[i].ortLaenge
        fotos[i] = n
        seite = n.id
    }
}

/// Zeichenfläche (PencilKit) über dem Foto, Finger zeichnet
private struct ZeichenFlaeche: UIViewRepresentable {
    @Binding var zeichnung: PKDrawing
    let farbe: UIColor

    func makeUIView(context: Context) -> PKCanvasView {
        let v = PKCanvasView()
        v.backgroundColor = .clear
        v.isOpaque = false
        v.drawingPolicy = .anyInput
        v.overrideUserInterfaceStyle = .light
        v.delegate = context.coordinator
        v.drawing = zeichnung
        v.tool = PKInkingTool(.pen, color: farbe, width: 8)
        return v
    }

    func updateUIView(_ v: PKCanvasView, context: Context) {
        context.coordinator.eltern = self
        v.tool = PKInkingTool(.pen, color: farbe, width: 8)
        if v.drawing.strokes.count != zeichnung.strokes.count { v.drawing = zeichnung }
    }

    func makeCoordinator() -> Koordinator { Koordinator(self) }

    final class Koordinator: NSObject, PKCanvasViewDelegate {
        var eltern: ZeichenFlaeche
        init(_ e: ZeichenFlaeche) { eltern = e }
        func canvasViewDrawingDidChange(_ v: PKCanvasView) {
            if v.drawing.strokes.count != eltern.zeichnung.strokes.count { eltern.zeichnung = v.drawing }
        }
    }
}


/// Eine Seite in „Fotos bearbeiten“: zuerst die Vorschau, dann das Bild in Sendeauflösung (aus `jpeg`, im Hintergrund
/// entpackt); zoombar mit Aufziehen/Doppeltipp wie die Fotoansicht (`ChatZoomBild`). Beim Zeichnen ohne Zoom, damit die
/// Zeichenfläche genau auf dem Foto liegt.
private struct BearbeitenSeite: View {
    let foto: EntwurfFoto
    let zoom: Bool
    @Binding var gezoomt: Bool
    @State private var gross: UIImage?
    @State private var geladenFuer: Data?

    var body: some View {
        let b = gross ?? foto.anzeige
        Group {
            if zoom {
                ChatZoomBild(bild: b, gezoomt: $gezoomt)
            } else {
                Image(uiImage: b).resizable().scaledToFit()
            }
        }
        // Prüfstelle für den Oberflächentest (Breite des gezeigten Bilds); eigenes Element, damit „foto-zoom“ bleibt
        .overlay(alignment: .topLeading) {
            Color.clear.frame(width: 1, height: 1)
                .accessibilityElement()
                .accessibilityLabel("Foto")
                .accessibilityIdentifier("chat-bearbeiten-foto")
                .accessibilityValue(Text(verbatim: gross == nil ? "vorschau" : String(Int(max(b.size.width, b.size.height) * b.scale))))
                .allowsHitTesting(false)
        }
        .task(id: foto.jpeg) {
            guard geladenFuer != foto.jpeg else { return }
            let d = foto.jpeg
            let bild = await Task.detached(priority: .userInitiated) { UIImage(data: d)?.preparingForDisplay() }.value
            gross = bild
            geladenFuer = d
        }
        .onChange(of: zoom) { _, z in if !z { gezoomt = false } }
    }
}
