import SwiftUI
import UIKit
import PencilKit
import Vision
import CoreImage
import CoreImage.CIFilterBuiltins
import YovamoKern

// Zuständig: Thread „Neue Story mit Fotoraster in der iPhone-App bauen“ (19.12.2026, Zweig iphone/story-neu).
// Vollbild der „Neuen Story“ mit Bildbearbeitung (Entwurf story-neu/runde3 Bild 4, Karten Ferdinand 19.12. 19:17–19:18):
// - Ausschnitt: Foto im 9:16-Rahmen zoomen/verschieben, freie Ränder mit Farbverlauf aus dem Foto (oben/unten gemittelt).
// - Textfelder frei auf dem Bild: 3 Stile (klar, Serif kursiv, Kontur), Ausrichtung, Farbe + Pipette (Farbe aus dem Foto),
//   Gesten: ziehen, zwei Finger drehen/vergrößern; zum Löschen auf den Papierkorb ziehen; Rückgängig.
// - Sticker: Ort, Tag, Mini-Route des Tages, @Person, Uhrzeit, Wetter (MET Norway wie Start/Wetter, nur Fotos der letzten 3 Std.).
// - Licht (Helligkeit, Kontrast, Wärme), 5 ruhige Filter, Drehen/Spiegeln (Core Image).
// - Zeichnen (PencilKit, 3 Stärken), Gesichter unscharf (Vision erkennt Gesichter, Core Image zeichnet weich).
// Ort und Unterschrift sind KEIN Teil des Bilds: sie stehen live unten links (Story-Felder `pl`, `tx`), damit der Ort
// antippbar bleibt. Alles andere wird bei „Fertig“ in ein Bild 1080 × 1920 gerechnet; der Entwurf bleibt zum Weiterbearbeiten.

// MARK: Modell

/// Farbe als Zahlen (gleich, speicherbar, unabhängig von hell/dunkel)
nonisolated struct StoryFarbe: Equatable, Hashable, Sendable {
    var r: Double, g: Double, b: Double
    var farbe: Color { Color(red: r, green: g, blue: b) }
    var hell: Bool { 0.299 * r + 0.587 * g + 0.114 * b > 0.6 }
    static let weiss = StoryFarbe(r: 1, g: 1, b: 1)
    static let schwarz = StoryFarbe(r: 0.11, g: 0.11, b: 0.12)
    /// Weiß, Schwarz und gedämpfte Töne der Designsprache (Akzent Blau, Pastell-Tage)
    static let auswahl: [StoryFarbe] = [.weiss, .schwarz, StoryFarbe(r: 0.31, g: 0.45, b: 0.70), StoryFarbe(r: 0.84, g: 0.57, b: 0.54),
                                        StoryFarbe(r: 0.53, g: 0.71, b: 0.59), StoryFarbe(r: 0.85, g: 0.63, b: 0.42)]
    init(r: Double, g: Double, b: Double) { self.r = r; self.g = g; self.b = b }
    init(_ c: UIColor) {
        var r: CGFloat = 1, g: CGFloat = 1, b: CGFloat = 1, a: CGFloat = 1
        c.getRed(&r, green: &g, blue: &b, alpha: &a)
        self.init(r: Double(r), g: Double(g), b: Double(b))
    }
}

enum StoryTextStil: String, CaseIterable, Identifiable {
    case klar, serif, kontur
    var id: String { rawValue }
    var name: String {
        switch self {
        case .klar: "Klar"
        case .serif: "Serif kursiv"
        case .kontur: "Kontur"
        }
    }
    func schrift(_ groesse: CGFloat) -> Font {
        switch self {
        case .klar: .system(size: groesse, weight: .semibold)
        case .serif: .system(size: groesse, weight: .regular, design: .serif).italic()
        case .kontur: .system(size: groesse, weight: .heavy, design: .rounded)
        }
    }
}

enum StorySticker: Equatable, Hashable {
    case ort(String)
    case tag(String)
    case zeit(String)
    /// Kennung + Name: die Person gilt damit als markiert (`StoryEntwurf.personen`, 25.12.2026)
    case person(uid: String, name: String)
    case route([String])
    /// SF-Symbol, „18° · Heiter“
    case wetter(String, String)
}

/// Ein Element auf dem Bild (Text oder Sticker): Lage als Anteil des Rahmens (0…1), Größe als Faktor, Drehung im Bogenmaß
struct StoryEbene: Identifiable, Equatable {
    enum Art: Equatable { case text(String), sticker(StorySticker) }
    var id = UUID()
    var art: Art
    var stil: StoryTextStil = .klar
    var ausrichtung: TextAlignment = .center
    var farbe: StoryFarbe = .weiss
    var mitte = CGPoint(x: 0.5, y: 0.42)
    var groesse: CGFloat = 1
    var drehung: Double = 0
}

nonisolated enum StoryFilter: String, CaseIterable, Identifiable, Sendable {
    case original, warm, matt, kuehl, kraeftig, mono
    var id: String { rawValue }
    var name: String {
        switch self {
        case .original: "Original"
        case .warm: "Warm"
        case .matt: "Matt"
        case .kuehl: "Kühl"
        case .kraeftig: "Kräftig"
        case .mono: "Mono"
        }
    }
    /// Core-Image-Effekte der Fotos-App (ruhig, keine bunten Effekte)
    var ciName: String? {
        switch self {
        case .original: nil
        case .warm: "CIPhotoEffectInstant"
        case .matt: "CIPhotoEffectFade"
        case .kuehl: "CIPhotoEffectProcess"
        case .kraeftig: "CIPhotoEffectChrome"
        case .mono: "CIPhotoEffectMono"
        }
    }
}

/// Bildwerte, die Core Image rechnet (alles außer Ebenen, Ausschnitt und Zeichnung)
nonisolated struct StoryBildWerte: Equatable, Sendable {
    var vierteldrehungen = 0
    var gespiegelt = false
    var hell: Double = 0
    var kontrast: Double = 1
    var waerme: Double = 0
    var filter = "original"
    var gesichterUnscharf = false
    var istOriginal: Bool { self == StoryBildWerte() }
}

/// Ganzer Bearbeitungsstand; bleibt in „Neue Story“ erhalten, damit man später weiterbearbeiten kann
struct StoryEntwurf {
    var ebenen: [StoryEbene] = []
    var werte = StoryBildWerte()
    var zoom: CGFloat = 1
    /// Verschiebung des Fotos als Anteil der Rahmenbreite
    var versatz: CGSize = .zero
    var zeichnung = PKDrawing()
    /// Größe der Zeichenfläche beim Zeichnen (pt), für das Umrechnen in die Bildgröße
    var zeichenFlaeche: CGSize = .zero
    var geaendert: Bool {
        !ebenen.isEmpty || !werte.istOriginal || zoom != 1 || versatz != .zero || !zeichnung.strokes.isEmpty
    }
    /// Personen, die als @Sticker auf dem Foto stehen (Reihenfolge der Ebenen, doppelte möglich)
    var personen: [String] {
        ebenen.compactMap { if case let .sticker(.person(uid, _)) = $0.art { uid } else { nil } }
    }
    /// ohne die @Sticker dieser Personen (im Menü „Personen markieren“ abgewählt)
    func ohne(_ weg: Set<String>) -> StoryEntwurf {
        var e = self
        e.ebenen.removeAll { if case let .sticker(.person(uid, _)) = $0.art { weg.contains(uid) } else { false } }
        return e
    }
}

/// Was die Sticker anbieten (kommt aus „Neue Story“: angehefteter Ort, Aufnahmetag, Reise)
struct StoryStickerQuellen {
    var ort: String?
    /// „Tag 2 · Fr 18. Dez“
    var tag: String?
    /// „14:32“
    var zeit: String?
    /// Stopps des Tages für die Mini-Route
    var route: [String] = []
    /// Lage für den Wetter-Sticker: nur bei Fotos der letzten 3 Stunden (MET Norway kennt nur jetzt und später)
    var wetterLage: (breite: Double, laenge: Double)?
}

// MARK: Bildrechnung (Core Image, Vision) – außerhalb des MainActor

/// CGImage über Isolationsgrenzen reichen (unveränderlich)
nonisolated struct StoryBildKiste: @unchecked Sendable { let bild: CGImage }

enum StoryBildRechnung {
    nonisolated(unsafe) static let kontext = CIContext(options: [.cacheIntermediates: false])

    /// Foto aufrecht (Ausrichtung eingerechnet) und höchstens `kante` px lang
    static func vorbereiten(_ b: UIImage, kante: CGFloat = 2048) -> CGImage? {
        let k = min(1, kante / max(b.size.width, b.size.height))
        let g = CGSize(width: (b.size.width * k).rounded(), height: (b.size.height * k).rounded())
        let f = UIGraphicsImageRendererFormat.default(); f.scale = 1; f.opaque = true
        return UIGraphicsImageRenderer(size: g, format: f).image { _ in b.draw(in: CGRect(origin: .zero, size: g)) }.cgImage
    }

    nonisolated static func rechnen(_ kiste: StoryBildKiste, _ w: StoryBildWerte) -> StoryBildKiste? {
        var bild = CIImage(cgImage: kiste.bild)
        // Drehen (Vierteldrehungen nach rechts) und Spiegeln
        let o: CGImagePropertyOrientation = switch ((w.vierteldrehungen % 4) + 4) % 4 {
        case 1: w.gespiegelt ? .rightMirrored : .right
        case 2: w.gespiegelt ? .downMirrored : .down
        case 3: w.gespiegelt ? .leftMirrored : .left
        default: w.gespiegelt ? .upMirrored : .up
        }
        bild = bild.oriented(o)
        bild = bild.transformed(by: CGAffineTransform(translationX: -bild.extent.minX, y: -bild.extent.minY))
        // Gesichter unscharf (vor Licht/Filter, damit auch die Erkennung das unveränderte Foto sieht)
        if w.gesichterUnscharf, let cg = kontext.createCGImage(bild, from: bild.extent) {
            let flaechen = gesichter(cg)
            if !flaechen.isEmpty {
                let radius = max(bild.extent.width, bild.extent.height) * 0.018
                let weich = bild.clampedToExtent().applyingGaussianBlur(sigma: radius).cropped(to: bild.extent)
                for r in flaechen {
                    // Vision liefert Anteile, Ursprung unten links = wie Core Image; etwas größer für Haare/Kinn
                    let f = CGRect(x: r.minX * bild.extent.width, y: r.minY * bild.extent.height,
                                   width: r.width * bild.extent.width, height: r.height * bild.extent.height).insetBy(dx: -r.width * bild.extent.width * 0.25, dy: -r.height * bild.extent.height * 0.3)
                    let maske = CIFilter.radialGradient()
                    maske.center = CGPoint(x: f.midX, y: f.midY)
                    maske.radius0 = Float(min(f.width, f.height) * 0.42)
                    maske.radius1 = Float(max(f.width, f.height) * 0.62)
                    maske.color0 = .white
                    maske.color1 = .clear
                    guard let m = maske.outputImage?.cropped(to: bild.extent) else { continue }
                    let misch = CIFilter.blendWithAlphaMask()
                    misch.inputImage = weich
                    misch.backgroundImage = bild
                    misch.maskImage = m
                    if let x = misch.outputImage { bild = x }
                }
            }
        }
        // Licht
        if w.hell != 0 || w.kontrast != 1 {
            let c = CIFilter.colorControls()
            c.inputImage = bild
            c.brightness = Float(w.hell)
            c.contrast = Float(w.kontrast)
            c.saturation = 1
            if let x = c.outputImage { bild = x }
        }
        if w.waerme != 0 {
            let t = CIFilter.temperatureAndTint()
            t.inputImage = bild
            t.neutral = CIVector(x: 6500, y: 0)
            // höheres Ziel = wärmer (Weißpunkt wird nach Gelb verschoben)
            t.targetNeutral = CIVector(x: 6500 + w.waerme * 2500, y: 0)
            if let x = t.outputImage { bild = x }
        }
        if let n = StoryFilter(rawValue: w.filter)?.ciName, let f = CIFilter(name: n) {
            f.setValue(bild, forKey: kCIInputImageKey)
            if let x = f.outputImage { bild = x }
        }
        guard let cg = kontext.createCGImage(bild, from: bild.extent) else { return nil }
        return StoryBildKiste(bild: cg)
    }

    /// Gesichter im Foto (Anteile 0…1, Ursprung unten links)
    nonisolated static func gesichter(_ cg: CGImage) -> [CGRect] {
        let anfrage = VNDetectFaceRectanglesRequest()
        let h = VNImageRequestHandler(cgImage: cg, options: [:])
        try? h.perform([anfrage])
        return (anfrage.results ?? []).map(\.boundingBox)
    }

    /// Mittlere Farbe eines Streifens (oben bzw. unten) für den Farbverlauf-Rand
    nonisolated static func randFarben(_ kiste: StoryBildKiste) -> (StoryFarbe, StoryFarbe) {
        let bild = CIImage(cgImage: kiste.bild)
        let e = bild.extent
        func mittel(_ r: CGRect) -> StoryFarbe {
            let f = CIFilter.areaAverage()
            f.inputImage = bild
            f.extent = r
            var px = [UInt8](repeating: 0, count: 4)
            guard let o = f.outputImage else { return .schwarz }
            kontext.render(o, toBitmap: &px, rowBytes: 4, bounds: CGRect(x: 0, y: 0, width: 1, height: 1), format: .RGBA8, colorSpace: CGColorSpaceCreateDeviceRGB())
            // etwas abdunkeln, damit weiße Schrift auf dem Rand lesbar bleibt
            return StoryFarbe(r: Double(px[0]) / 255 * 0.85, g: Double(px[1]) / 255 * 0.85, b: Double(px[2]) / 255 * 0.85)
        }
        let s = e.height * 0.12
        // Core Image: Ursprung unten → oberer Streifen hat das größte y
        return (mittel(CGRect(x: e.minX, y: e.maxY - s, width: e.width, height: s)), mittel(CGRect(x: e.minX, y: e.minY, width: e.width, height: s)))
    }

    /// Farbe an einer Stelle eines Bilds (Pipette)
    static func farbe(_ cg: CGImage, bei p: CGPoint) -> StoryFarbe? {
        guard p.x >= 0, p.y >= 0, p.x < CGFloat(cg.width), p.y < CGFloat(cg.height) else { return nil }
        var px = [UInt8](repeating: 0, count: 4)
        guard let k = CGContext(data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4, space: CGColorSpaceCreateDeviceRGB(),
                                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        k.translateBy(x: -p.x.rounded(.down), y: -(CGFloat(cg.height) - 1 - p.y.rounded(.down)))
        k.draw(cg, in: CGRect(x: 0, y: 0, width: cg.width, height: cg.height))
        return StoryFarbe(r: Double(px[0]) / 255, g: Double(px[1]) / 255, b: Double(px[2]) / 255)
    }
}

// MARK: Leinwand (zeigt und rechnet dasselbe Bild)

/// Der 9:16-Rahmen: Farbverlauf, Foto (Ausschnitt), Zeichnung, Ebenen. `auswahl`/`ziehen` nur am Bildschirm.
struct StoryLeinwand: View {
    let foto: UIImage?
    let rand: (StoryFarbe, StoryFarbe)
    let entwurf: StoryEntwurf
    var zeichnungZeigen = true
    var ebenenZeigen = true
    /// gerade bearbeitete Ebene (unsichtbar, das Textfeld liegt darüber)
    var versteckt: UUID? = nil

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            ZStack {
                LinearGradient(colors: [rand.0.farbe, rand.1.farbe], startPoint: .top, endPoint: .bottom)
                if let foto {
                    Image(uiImage: foto)
                        .resizable()
                        .scaledToFit()
                        .frame(width: g.size.width, height: g.size.height)
                        .scaleEffect(entwurf.zoom)
                        .offset(x: entwurf.versatz.width * w, y: entwurf.versatz.height * w)
                }
                if zeichnungZeigen, !entwurf.zeichnung.strokes.isEmpty, entwurf.zeichenFlaeche.width > 0 {
                    Image(uiImage: StoryLeinwand.zeichnungsBild(entwurf, breite: w))
                        .resizable()
                        .frame(width: g.size.width, height: g.size.height)
                }
                if ebenenZeigen {
                    ForEach(entwurf.ebenen) { e in
                        StoryEbeneInhalt(ebene: e, breite: w)
                            .scaleEffect(e.groesse)
                            .rotationEffect(.radians(e.drehung))
                            .position(x: e.mitte.x * w, y: e.mitte.y * g.size.height)
                            .opacity(e.id == versteckt ? 0 : 1)
                    }
                }
            }
            .frame(width: g.size.width, height: g.size.height)
            .clipped()
        }
    }

    static func zeichnungsBild(_ e: StoryEntwurf, breite: CGFloat) -> UIImage {
        var bild = UIImage()
        // helle Darstellung: PencilKit dreht Farben im dunklen Modus sonst um
        UITraitCollection(userInterfaceStyle: .light).performAsCurrent {
            bild = e.zeichnung.image(from: CGRect(origin: .zero, size: e.zeichenFlaeche), scale: max(1, breite / e.zeichenFlaeche.width) * 2)
        }
        return bild
    }
}

/// Darstellung einer Ebene in Grundgröße (Schrift wächst mit der Rahmenbreite, damit Bildschirm und Bild gleich aussehen)
struct StoryEbeneInhalt: View {
    let ebene: StoryEbene
    let breite: CGFloat

    private var e: CGFloat { breite / 390 }

    var body: some View {
        switch ebene.art {
        case let .text(t):
            StoryTextAnsicht(text: t, stil: ebene.stil, ausrichtung: ebene.ausrichtung, farbe: ebene.farbe, groesse: 30 * e)
                .frame(maxWidth: breite * 0.86)
                .fixedSize(horizontal: false, vertical: true)
        case let .sticker(s):
            sticker(s)
        }
    }

    @ViewBuilder private func sticker(_ s: StorySticker) -> some View {
        switch s {
        case let .ort(n): kapsel("mappin", n)
        case let .tag(t): kapsel("calendar", t)
        case let .zeit(z): kapsel("clock", z)
        case let .person(_, n): kapsel(nil, "@" + n)
        case let .wetter(symbol, t): kapsel(symbol, t)
        case let .route(l):
            // Mini-Route: Punkte mit Linie, Namen darunter (höchstens 4)
            VStack(alignment: .leading, spacing: 6 * e) {
                HStack(spacing: 0) {
                    ForEach(Array(l.prefix(4).enumerated()), id: \.offset) { i, _ in
                        if i > 0 { Rectangle().fill(Farbe.akzent).frame(width: 26 * e, height: 2 * e) }
                        Circle().fill(i == 0 ? Farbe.akzent : .white).frame(width: 11 * e, height: 11 * e)
                            .overlay(Circle().stroke(Farbe.akzent, lineWidth: 2 * e))
                    }
                }
                Text(l.prefix(4).joined(separator: " · "))
                    .font(.system(size: 13 * e, weight: .semibold)).foregroundStyle(Color(white: 0.11)).lineLimit(2)
            }
            .padding(.horizontal, 14 * e).padding(.vertical, 10 * e)
            .background(.white.opacity(0.92), in: RoundedRectangle(cornerRadius: 16 * e, style: .continuous))
            .frame(maxWidth: breite * 0.8)
            .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Kapsel hell mit dunkler Schrift (kein Glas: wird mit ins Bild gerechnet)
    private func kapsel(_ symbol: String?, _ t: String) -> some View {
        HStack(spacing: 6 * e) {
            if let symbol { Image(systemName: symbol).font(.system(size: 15 * e, weight: .semibold)).foregroundStyle(Farbe.akzent) }
            Text(t).font(.system(size: 16 * e, weight: .semibold)).foregroundStyle(Color(white: 0.11)).lineLimit(1)
        }
        .padding(.horizontal, 14 * e).frame(height: 38 * e)
        .background(.white.opacity(0.92), in: Capsule())
        .fixedSize()
    }
}

/// Text in einem der drei Stile
struct StoryTextAnsicht: View {
    let text: String
    let stil: StoryTextStil
    let ausrichtung: TextAlignment
    let farbe: StoryFarbe
    let groesse: CGFloat

    var body: some View {
        let t = Text(text).font(stil.schrift(groesse)).multilineTextAlignment(ausrichtung)
        switch stil {
        case .kontur:
            // Kontur: Schrift in der Farbe, Rand in Schwarz bzw. Weiß (acht Versätze ergeben eine gleichmäßige Linie)
            let rand: Color = farbe.hell ? Color(white: 0.1) : .white
            let d = max(1.2, groesse * 0.055)
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    let a = Double(i) * .pi / 4
                    t.foregroundStyle(rand).offset(x: cos(a) * d, y: sin(a) * d)
                }
                t.foregroundStyle(farbe.farbe)
            }
        default:
            t.foregroundStyle(farbe.farbe)
                .shadow(color: .black.opacity(farbe.hell ? 0.35 : 0), radius: groesse * 0.15, y: 1)
        }
    }
}

/// Ort und Unterschrift unten links (Vorschau, Vollbild): Nadel + Ort, darunter die Unterschrift; weiß mit weichem Schatten
struct StoryOrtUnterschrift: View {
    let ort: String?
    let unterschrift: String
    var gross = true

    var body: some View {
        VStack(alignment: .leading, spacing: gross ? 4 : 2) {
            if let ort, !ort.isEmpty {
                Label(ort, systemImage: "mappin")
                    .font(.system(size: gross ? 17 : 13, weight: .semibold))
                    .labelStyle(.titleAndIcon)
                    .lineLimit(1)
            }
            if !unterschrift.isEmpty {
                Text(unterschrift).font(.system(size: gross ? 15 : 12)).lineLimit(gross ? 4 : 3)
            }
        }
        .foregroundStyle(.white)
        .shadow(color: .black.opacity(0.55), radius: 5, y: 1)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

// MARK: Vollbild

struct StoryBearbeiten: View {
    let original: UIImage
    @Binding var entwurf: StoryEntwurf
    @Binding var unterschrift: String
    let ort: String?
    let quellen: StoryStickerQuellen
    let ich: String
    /// fertiges Bild (1080 × 1920) bzw. nil = unverändert (dann bleibt das Originalfoto)
    let fertig: (UIImage?) -> Void

    private enum Werkzeug: Equatable { case keins, text(UUID), zuschnitt, licht, filter, zeichnen, pipette(UUID) }

    @Environment(\.dismiss) private var schliessen
    @State private var arbeit = StoryEntwurf()
    @State private var verlauf: [StoryEntwurf] = []
    @State private var werkzeug: Werkzeug = .keins
    @State private var basis: StoryBildKiste?
    @State private var foto: UIImage?
    @State private var rand: (StoryFarbe, StoryFarbe) = (.schwarz, .schwarz)
    @State private var filterBilder: [String: UIImage] = [:]
    @State private var textEntwurf = ""
    @State private var stickerOffen = false
    @State private var personWahl = false
    @State private var person: Set<String> = []
    @State private var ziehtEbene: UUID?
    @State private var ueberPapierkorb = false
    @State private var hinweis: String?
    @State private var verwerfenFrage = false
    @State private var rechnet = false
    @State private var stifte = 1
    @State private var stiftFarbe = StoryFarbe.weiss
    @State private var flaeche: CGSize = .zero
    @State private var wetter: MetWetter.Jetzt?
    @State private var wetterLaedt = false
    // laufende Gesten am Ausschnitt
    @State private var zoomStart: CGFloat?
    @State private var versatzStart: CGSize?
    @FocusState private var textFokus: Bool

    private static let stiftBreiten: [CGFloat] = [4, 9, 18]

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            GeometryReader { geo in
                let r = Self.rahmen(geo.size)
                ZStack {
                    leinwand(r.size)
                        .frame(width: r.width, height: r.height)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                        .position(x: r.midX, y: r.midY)
                    if werkzeug == .zeichnen {
                        StoryZeichenFlaeche(zeichnung: $arbeit.zeichnung, farbe: UIColor(stiftFarbe.farbe), breite: Self.stiftBreiten[stifte])
                            .frame(width: r.width, height: r.height)
                            .position(x: r.midX, y: r.midY)
                            .onAppear { if arbeit.zeichenFlaeche == .zero { arbeit.zeichenFlaeche = r.size } }
                    }
                    if case let .text(id) = werkzeug { textEingabe(id, r) }
                }
                .onAppear { flaeche = r.size }
                .onChange(of: geo.size) { _, s in flaeche = Self.rahmen(s).size }
            }
            .ignoresSafeArea(.keyboard)
        }
        .overlay(alignment: .top) { kopf }
        .overlay(alignment: .topTrailing) { if werkzeug == .keins { werkzeugLeiste } }
        .overlay(alignment: .bottom) { fuss }
        .statusBarHidden()
        .presentationBackground(.black)
        .environment(\.colorScheme, .dark)
        .sheet(isPresented: $stickerOffen) { Group { stickerWahl }.blattGrund() }
        .sheet(isPresented: $personWahl, onDismiss: personUebernehmen) { Group {
            PersonenWahl(ich: ich, gewaehlt: $person, titel: "Person", hoechstens: 1)
        }.blattGrund() }
        .confirmationDialog("Änderungen verwerfen?", isPresented: $verwerfenFrage, titleVisibility: .visible) {
            Button("Verwerfen", role: .destructive) { schliessen() }
            Button("Weiter bearbeiten", role: .cancel) {}
        }
        .task {
            arbeit = entwurf
            if let cg = StoryBildRechnung.vorbereiten(original) { basis = StoryBildKiste(bild: cg) }
            await neuRechnen()
            await filterVorschauen()
        }
        .onChange(of: arbeit.werte) { _, _ in Task { await neuRechnen() } }
        .sensoryFeedback(.impact(weight: .medium), trigger: ueberPapierkorb) { _, neu in neu }
    }

    /// 9:16-Rahmen im verfügbaren Platz (oben Platz für den Kopf, unten für Leisten)
    static func rahmen(_ s: CGSize) -> CGRect {
        let h = min(s.height, s.width * 16 / 9)
        let w = h * 9 / 16
        return CGRect(x: (s.width - w) / 2, y: (s.height - h) / 2, width: w, height: h)
    }

    // MARK: Leinwand mit Gesten

    @ViewBuilder private func leinwand(_ g: CGSize) -> some View {
        let bearbeitet: UUID? = if case let .text(id) = werkzeug { id } else { nil }
        ZStack {
            StoryLeinwand(foto: foto, rand: rand, entwurf: arbeit, zeichnungZeigen: werkzeug != .zeichnen, ebenenZeigen: false)
                .contentShape(Rectangle())
                .gesture(ausschnittGeste(g), including: werkzeug == .zuschnitt ? .all : .none)
                .onTapGesture { p in hintergrundTipp(p, g) }
            // Ebenen einzeln greifbar (ziehen, zwei Finger drehen/vergrößern, Tipp = Text bearbeiten)
            ForEach(arbeit.ebenen) { e in
                StoryEbeneGreifbar(ebene: e, flaeche: g, aktiv: werkzeug == .keins,
                                   ziehen: { ort in ebeneZieht(e.id, ort, g) },
                                   ende: { neu, ort in ebeneLosgelassen(neu, ort, g) },
                                   tippen: { ebeneTipp(e) })
                    .opacity(e.id == bearbeitet ? 0 : 1)
            }
            // Ort und Unterschrift wie in der fertigen Story (nicht Teil des Bilds)
            VStack {
                Spacer()
                StoryOrtUnterschrift(ort: ort, unterschrift: unterschrift)
                    .padding(.horizontal, 16).padding(.bottom, 22)
            }
            .allowsHitTesting(false)
            .opacity(werkzeug == .keins || werkzeug == .zuschnitt ? 1 : 0.35)
            if case .pipette = werkzeug {
                Text("Tippe aufs Foto, um die Farbe zu übernehmen")
                    .font(.footnote.weight(.medium)).foregroundStyle(.white)
                    .padding(.horizontal, 12).frame(height: 32)
                    .glassEffect(.regular, in: Capsule())
                    .allowsHitTesting(false)
            }
        }
        .coordinateSpace(.named("leinwand"))
    }

    private func ausschnittGeste(_ g: CGSize) -> some Gesture {
        SimultaneousGesture(
            DragGesture(minimumDistance: 0)
                .onChanged { v in
                    if versatzStart == nil { versatzStart = arbeit.versatz; merken() }
                    let s = versatzStart ?? .zero
                    arbeit.versatz = CGSize(width: s.width + v.translation.width / g.width, height: s.height + v.translation.height / g.width)
                }
                .onEnded { _ in versatzStart = nil },
            MagnifyGesture()
                .onChanged { v in
                    if zoomStart == nil { zoomStart = arbeit.zoom }
                    arbeit.zoom = min(5, max(0.5, (zoomStart ?? 1) * v.magnification))
                }
                .onEnded { _ in
                    zoomStart = nil
                    // kleiner als randlos-passend federt zurück (BEWEGUNG 7 Nr. 4)
                    if arbeit.zoom < 1 { withAnimation(Bewegung.bereich) { arbeit.zoom = 1 } }
                }
        )
    }

    private func hintergrundTipp(_ p: CGPoint, _ g: CGSize) {
        if case let .pipette(id) = werkzeug {
            Task { await farbeAufnehmen(p, g, fuer: id) }
            return
        }
        if werkzeug == .keins { neuerText(bei: CGPoint(x: 0.5, y: min(0.8, max(0.15, p.y / g.height)))) }
    }

    private func ebeneZieht(_ id: UUID, _ ort: CGPoint, _ g: CGSize) {
        if ziehtEbene != id { ziehtEbene = id; merken() }
        // Papierkorb unten mittig (Entwurf 4): Finger im unteren Streifen nahe der Mitte
        let drueber = ort.y > g.height - 110 && abs(ort.x - g.width / 2) < 90
        if drueber != ueberPapierkorb { withAnimation(Bewegung.ploppen) { ueberPapierkorb = drueber } }
    }

    private func ebeneLosgelassen(_ neu: StoryEbene, _ ort: CGPoint, _ g: CGSize) {
        defer { ziehtEbene = nil; ueberPapierkorb = false }
        if ueberPapierkorb {
            withAnimation(Bewegung.ruhig) { arbeit.ebenen.removeAll { $0.id == neu.id } }
            return
        }
        if let i = arbeit.ebenen.firstIndex(where: { $0.id == neu.id }) {
            if ziehtEbene == nil { merken() }
            arbeit.ebenen[i] = neu
            // zuletzt angefasste Ebene nach oben
            let e = arbeit.ebenen.remove(at: i)
            arbeit.ebenen.append(e)
        }
    }

    private func ebeneTipp(_ e: StoryEbene) {
        guard werkzeug == .keins, case let .text(t) = e.art else { return }
        merken()
        textEntwurf = t
        werkzeug = .text(e.id)
        textFokus = true
    }

    // MARK: Text

    private func neuerText(bei mitte: CGPoint = CGPoint(x: 0.5, y: 0.42)) {
        merken()
        let e = StoryEbene(art: .text(""), mitte: mitte)
        arbeit.ebenen.append(e)
        textEntwurf = ""
        werkzeug = .text(e.id)
        textFokus = true
    }

    private func ebene(_ id: UUID) -> StoryEbene? { arbeit.ebenen.first { $0.id == id } }

    private func aendern(_ id: UUID, _ f: (inout StoryEbene) -> Void) {
        guard let i = arbeit.ebenen.firstIndex(where: { $0.id == id }) else { return }
        f(&arbeit.ebenen[i])
    }

    /// Schreiben direkt auf dem Bild: abgedunkelt, Text in Stil/Farbe der Ebene mittig über der Tastatur
    @ViewBuilder private func textEingabe(_ id: UUID, _ r: CGRect) -> some View {
        if let e = ebene(id) {
            Color.black.opacity(0.35).ignoresSafeArea()
                .onTapGesture { textFertig() }
            TextField("", text: $textEntwurf, prompt: Text("Text …").foregroundStyle(.white.opacity(0.6)), axis: .vertical)
                .font(e.stil.schrift(30 * r.width / 390))
                .foregroundStyle(e.farbe.farbe)
                .tint(.white)
                .multilineTextAlignment(e.ausrichtung)
                .lineLimit(1...8)
                .focused($textFokus)
                .padding(.horizontal, 24)
                .frame(width: r.width)
                .position(x: r.midX, y: r.minY + r.height * 0.36)
                .onChange(of: textEntwurf) { _, t in if t.count > 200 { textEntwurf = String(t.prefix(200)) } }
                .accessibilityLabel("Text auf dem Bild")
                .accessibilityIdentifier("story-textfeld")
        }
    }

    private func textFertig() {
        guard case let .text(id) = werkzeug else { return }
        let t = textEntwurf.trimmingCharacters(in: .whitespacesAndNewlines)
        if t.isEmpty {
            arbeit.ebenen.removeAll { $0.id == id }
        } else {
            aendern(id) { $0.art = .text(t) }
            if !UserDefaults.standard.bool(forKey: "rp-story-gesten") {
                UserDefaults.standard.set(true, forKey: "rp-story-gesten")
                zeigeHinweis("Zwei Finger: verschieben, drehen, vergrößern")
            }
        }
        textFokus = false
        werkzeug = .keins
    }

    /// „Gesichter“ an: sagen, was gefunden wurde. Ohne Fund glaubte man sonst, das Foto sei schon geschützt
    private func gesichterMelden() {
        guard let b = basis else { zeigeHinweis("Erkannte Gesichter werden unscharf"); return }
        Task {
            let n = await Task.detached(priority: .userInitiated) { StoryBildRechnung.gesichter(b.bild).count }.value
            guard arbeit.werte.gesichterUnscharf else { return }
            zeigeHinweis(n == 0 ? "Kein Gesicht erkannt, nichts wurde unscharf" : n == 1 ? "1 Gesicht wird unscharf" : "\(n) Gesichter werden unscharf")
        }
    }

    private func zeigeHinweis(_ t: String) {
        withAnimation(Bewegung.ruhig) { hinweis = t }
        Task {
            try? await Task.sleep(for: .seconds(2.5))
            withAnimation(Bewegung.ruhig) { if hinweis == t { hinweis = nil } }
        }
    }

    /// Pipette: Farbe an der getippten Stelle des Fotos (so, wie es auf dem Rahmen steht)
    private func farbeAufnehmen(_ p: CGPoint, _ g: CGSize, fuer id: UUID) async {
        let r = ImageRenderer(content: StoryLeinwand(foto: foto, rand: rand, entwurf: arbeit, ebenenZeigen: false).frame(width: g.width, height: g.height))
        r.scale = 1
        if let cg = r.cgImage, let f = StoryBildRechnung.farbe(cg, bei: p) {
            aendern(id) { $0.farbe = f }
        }
        werkzeug = .text(id)
        textFokus = true
    }

    // MARK: Kopf, Werkzeuge, Fuß

    private var titel: String {
        switch werkzeug {
        case .keins: "Bearbeiten"
        case .text, .pipette: "Text"
        case .zuschnitt: "Ausschnitt"
        case .licht: "Licht"
        case .filter: "Filter"
        case .zeichnen: "Zeichnen"
        }
    }

    private var kopf: some View {
        VStack(spacing: 10) {
            HStack(spacing: 8) {
                if werkzeug == .keins {
                    rund("xmark", "Verwerfen") { if arbeit.geaendert && !verlauf.isEmpty { verwerfenFrage = true } else { schliessen() } }
                    if !verlauf.isEmpty { rund("arrow.uturn.backward", "Rückgängig") { rueckgaengig() } }
                } else if werkzeug == .zeichnen {
                    rund("arrow.uturn.backward", "Strich zurück") { if !arbeit.zeichnung.strokes.isEmpty { arbeit.zeichnung.strokes.removeLast() } }
                        .disabled(arbeit.zeichnung.strokes.isEmpty)
                }
                Spacer()
                Text(titel).font(.headline).foregroundStyle(.white)
                Spacer()
                Button("Fertig") { fertigTippen() }
                    .font(.body.weight(.semibold)).foregroundStyle(.white)
                    .padding(.horizontal, 16).frame(height: 44)
                    .glassEffect(.regular.interactive(), in: Capsule())
                    .disabled(rechnet)
                    .accessibilityIdentifier("story-bearbeiten-fertig")
            }
            if case let .text(id) = werkzeug, let e = ebene(id) { textWerkzeuge(e) }
            if werkzeug == .zeichnen { stiftWerkzeuge }
        }
        .padding(.horizontal, 14).padding(.top, 6)
    }

    /// Stile, Ausrichtung, Farben mit Pipette (Entwurf 4)
    private func textWerkzeuge(_ e: StoryEbene) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 4) {
                ForEach(StoryTextStil.allCases) { s in
                    Button { aendern(e.id) { $0.stil = s } } label: {
                        StoryTextAnsicht(text: "Aa", stil: s, ausrichtung: .center, farbe: e.stil == s ? .schwarz : .weiss, groesse: 17)
                            .frame(width: 40, height: 34)
                            .background(e.stil == s ? AnyShapeStyle(.white) : AnyShapeStyle(.clear), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(s.name)
                    .accessibilityAddTraits(e.stil == s ? .isSelected : [])
                }
                Divider().frame(height: 22).overlay(.white.opacity(0.4)).padding(.horizontal, 4)
                Button {
                    aendern(e.id) { $0.ausrichtung = $0.ausrichtung == .center ? .leading : ($0.ausrichtung == .leading ? .trailing : .center) }
                } label: {
                    Image(systemName: e.ausrichtung == .center ? "text.aligncenter" : (e.ausrichtung == .leading ? "text.alignleft" : "text.alignright"))
                        .font(.system(size: 17)).foregroundStyle(.white).frame(width: 40, height: 34)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Ausrichtung")
            }
            .padding(4)
            .glassEffect(.regular, in: Capsule())
            HStack(spacing: 10) {
                Button { textFokus = false; werkzeug = .pipette(e.id) } label: {
                    Image(systemName: "eyedropper").font(.system(size: 16)).foregroundStyle(.white).frame(width: 30, height: 30)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Pipette: Farbe aus dem Foto")
                ForEach(StoryFarbe.auswahl, id: \.self) { f in
                    Button { aendern(e.id) { $0.farbe = f } } label: {
                        Circle().fill(f.farbe).frame(width: 26, height: 26)
                            .overlay(Circle().stroke(.white, lineWidth: e.farbe == f ? 3 : 1))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Farbe")
                    .accessibilityAddTraits(e.farbe == f ? .isSelected : [])
                }
                ColorPicker("Eigene Farbe", selection: Binding(get: { e.farbe.farbe }, set: { c in aendern(e.id) { $0.farbe = StoryFarbe(UIColor(c)) } }), supportsOpacity: false)
                    .labelsHidden()
            }
            .padding(.horizontal, 10).padding(.vertical, 5)
            .glassEffect(.regular, in: Capsule())
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var stiftWerkzeuge: some View {
        HStack(spacing: 10) {
            ForEach(Self.stiftBreiten.indices, id: \.self) { i in
                Button { stifte = i } label: {
                    Circle().fill(.white).frame(width: 6 + CGFloat(i) * 5, height: 6 + CGFloat(i) * 5)
                        .frame(width: 30, height: 30)
                        .background(stifte == i ? AnyShapeStyle(.white.opacity(0.25)) : AnyShapeStyle(.clear), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(["Fein", "Mittel", "Breit"][i])
            }
            Divider().frame(height: 22).overlay(.white.opacity(0.4))
            ForEach(StoryFarbe.auswahl, id: \.self) { f in
                Button { stiftFarbe = f } label: {
                    Circle().fill(f.farbe).frame(width: 24, height: 24)
                        .overlay(Circle().stroke(.white, lineWidth: stiftFarbe == f ? 3 : 1))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Farbe")
            }
        }
        .padding(.horizontal, 10).padding(.vertical, 5)
        .glassEffect(.regular, in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Runde Glas-Knöpfe rechts mit Namen darunter (Entwurf 4)
    private var werkzeugLeiste: some View {
        VStack(spacing: 10) {
            werkzeugKnopf("textformat", "Text") { neuerText() }
            werkzeugKnopf("face.smiling", "Sticker") { stickerOffen = true }
            werkzeugKnopf("crop", "Ausschnitt") { merken(); werkzeug = .zuschnitt }
            werkzeugKnopf("sun.max", "Licht") { merken(); werkzeug = .licht }
            werkzeugKnopf("camera.filters", "Filter") { merken(); werkzeug = .filter }
            werkzeugKnopf("scribble", "Zeichnen") { merken(); werkzeug = .zeichnen }
            werkzeugKnopf(arbeit.werte.gesichterUnscharf ? "face.dashed.fill" : "face.dashed", "Gesichter", an: arbeit.werte.gesichterUnscharf) {
                merken()
                arbeit.werte.gesichterUnscharf.toggle()
                if arbeit.werte.gesichterUnscharf { gesichterMelden() }
            }
        }
        .padding(.trailing, 12).padding(.top, 64)
    }

    private func werkzeugKnopf(_ symbol: String, _ name: String, an: Bool = false, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            VStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 18)).foregroundStyle(an ? Color.black : .white)
                    .frame(width: 44, height: 44)
                    .glassEffect(an ? .regular.tint(.white) : .regular, in: Circle())
                Text(name).font(.system(size: 11, weight: .medium)).foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.5), radius: 3)
            }
        }
        .buttonStyle(FlaechenStil())
        .accessibilityLabel(name)
        .accessibilityAddTraits(an ? .isSelected : [])
        .accessibilityIdentifier("story-werkzeug-\(name)")
    }

    private func rund(_ symbol: String, _ name: String, _ tun: @escaping () -> Void) -> some View {
        Button(action: tun) {
            Image(systemName: symbol).font(.system(size: 17, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 44, height: 44)
                .glassEffect(.regular.interactive(), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
    }

    @ViewBuilder private var fuss: some View {
        VStack(spacing: 10) {
            if let hinweis {
                Text(hinweis).font(.footnote.weight(.medium)).foregroundStyle(.white)
                    .padding(.horizontal, 14).frame(height: 32)
                    .glassEffect(.regular, in: Capsule())
                    .transition(.opacity)
            }
            if ziehtEbene != nil {
                // Lösch-Ziel nur während des Ziehens (Entwurf 4)
                Label("Zum Löschen hierher ziehen", systemImage: "trash")
                    .font(.subheadline.weight(.medium)).foregroundStyle(ueberPapierkorb ? Farbe.loeschen : .white)
                    .padding(.horizontal, 16).frame(height: 44)
                    .glassEffect(.regular, in: Capsule())
                    .scaleEffect(ueberPapierkorb ? 1.12 : 1)
                    .transition(.opacity)
            }
            switch werkzeug {
            case .licht: lichtLeiste
            case .filter: filterLeiste
            case .zuschnitt: zuschnittLeiste
            default: EmptyView()
            }
        }
        .padding(.horizontal, 14).padding(.bottom, 10)
        .animation(Bewegung.ruhig, value: ziehtEbene)
    }

    private var lichtLeiste: some View {
        VStack(spacing: 6) {
            regler("sun.max", "Helligkeit", $arbeit.werte.hell, -0.3...0.3, 0)
            regler("circle.lefthalf.filled", "Kontrast", $arbeit.werte.kontrast, 0.7...1.3, 1)
            regler("thermometer.medium", "Wärme", $arbeit.werte.waerme, -1...1, 0)
        }
        .padding(12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private func regler(_ symbol: String, _ name: String, _ wert: Binding<Double>, _ bereich: ClosedRange<Double>, _ null: Double) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(.white).frame(width: 24)
            Slider(value: wert, in: bereich).tint(.white).accessibilityLabel(name)
            Button { wert.wrappedValue = null } label: {
                Image(systemName: "arrow.counterclockwise").font(.system(size: 13)).foregroundStyle(.white.opacity(wert.wrappedValue == null ? 0.3 : 1))
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(name) zurücksetzen")
        }
    }

    private var filterLeiste: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(StoryFilter.allCases) { f in
                    Button { arbeit.werte.filter = f.rawValue } label: {
                        VStack(spacing: 4) {
                            Group {
                                if let b = filterBilder[f.rawValue] { Image(uiImage: b).resizable().scaledToFill() } else { Color.white.opacity(0.1) }
                            }
                            .frame(width: 58, height: 76)
                            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).stroke(.white, lineWidth: arbeit.werte.filter == f.rawValue ? 2.5 : 0))
                            Text(f.name).font(.system(size: 11, weight: .medium)).foregroundStyle(.white)
                        }
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Filter \(f.name)")
                    .accessibilityAddTraits(arbeit.werte.filter == f.rawValue ? .isSelected : [])
                }
            }
            .padding(.horizontal, 12).padding(.vertical, 10)
        }
        .scrollGrundAus()
        .scrollIndicators(.hidden)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var zuschnittLeiste: some View {
        VStack(spacing: 8) {
            Text("Zwei Finger: zoomen · ein Finger: verschieben").font(.footnote).foregroundStyle(.white.opacity(0.85))
            HStack(spacing: 14) {
                rund("rotate.right", "Drehen") { arbeit.werte.vierteldrehungen = (arbeit.werte.vierteldrehungen + 1) % 4 }
                rund("arrow.left.and.right.righttriangle.left.righttriangle.right", "Spiegeln") { arbeit.werte.gespiegelt.toggle() }
                Button("Zurücksetzen") {
                    withAnimation(Bewegung.bereich) { arbeit.zoom = 1; arbeit.versatz = .zero; arbeit.werte.vierteldrehungen = 0; arbeit.werte.gespiegelt = false }
                }
                .font(.subheadline.weight(.semibold)).foregroundStyle(.white)
                .padding(.horizontal, 14).frame(height: 44)
                .glassEffect(.regular.interactive(), in: Capsule())
            }
        }
    }

    // MARK: Sticker

    private var stickerWahl: some View {
        NavigationStack {
            List {
                stickerZeile("mappin", "Ort", quellen.ort ?? "Erst einen Ort anheften", da: quellen.ort != nil) { quellen.ort.map { .ort($0) } }
                stickerZeile("calendar", "Tag", quellen.tag ?? "Kein Aufnahmetag bekannt", da: quellen.tag != nil) { quellen.tag.map { .tag($0) } }
                stickerZeile("point.topleft.down.to.point.bottomright.curvepath", "Route des Tages",
                             quellen.route.isEmpty ? "Kein Tagesplan zu diesem Foto" : quellen.route.prefix(4).joined(separator: " · "),
                             da: !quellen.route.isEmpty) { quellen.route.isEmpty ? nil : .route(quellen.route) }
                stickerZeile("clock", "Uhrzeit", quellen.zeit ?? "Keine Aufnahmezeit bekannt", da: quellen.zeit != nil) { quellen.zeit.map { .zeit($0) } }
                Button {
                    stickerOffen = false
                    person = []
                    Task { try? await Task.sleep(for: .milliseconds(350)); personWahl = true }
                } label: {
                    stickerInhalt("at", "Person", "Freund auf dem Foto erwähnen")
                }
                if let w = wetter, let t = w.temperatur {
                    let text = "\(t)°" + (w.text.isEmpty ? "" : " · " + w.text)
                    stickerZeile(MetWetter.sfSymbol(w.symbol), "Wetter", text + " · Wetter: MET Norway", da: true) { .wetter(MetWetter.sfSymbol(w.symbol), text) }
                } else {
                    stickerInhalt("cloud.sun", "Wetter", wetterLaedt ? "Lädt …" : (quellen.wetterLage == nil ? "Nur für Fotos der letzten Stunden mit Ort" : "Gerade nicht erreichbar"))
                        .opacity(0.45)
                }
            }
            .navigationTitle("Sticker")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { stickerOffen = false } label: { Image(systemName: "xmark") }
                }
            }
        }
        .presentationDetents([.medium])
        .environment(\.colorScheme, .light)
        .task {
            guard wetter == nil, let l = quellen.wetterLage else { return }
            wetterLaedt = true
            wetter = await Wetter.shared.stand(breite: l.breite, laenge: l.laenge).jetzt
            wetterLaedt = false
        }
    }

    private func stickerZeile(_ symbol: String, _ titel: String, _ unter: String, da: Bool, _ s: @escaping () -> StorySticker?) -> some View {
        Button {
            guard let x = s() else { return }
            stickerHinzu(x)
            stickerOffen = false
        } label: {
            stickerInhalt(symbol, titel, unter)
        }
        .disabled(!da)
    }

    private func stickerInhalt(_ symbol: String, _ titel: String, _ unter: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).fein(16).foregroundStyle(Farbe.text)
                .frame(width: 32, height: 32).background(Farbe.feld, in: Circle())
            VStack(alignment: .leading, spacing: 1) {
                Text(titel).foregroundStyle(Farbe.text)
                Text(unter).font(.subheadline).foregroundStyle(Farbe.leise).lineLimit(1)
            }
        }
    }

    private func stickerHinzu(_ s: StorySticker) {
        merken()
        withAnimation(Bewegung.ploppen) { arbeit.ebenen.append(StoryEbene(art: .sticker(s), mitte: CGPoint(x: 0.5, y: 0.3))) }
    }

    private func personUebernehmen() {
        guard let u = person.first else { return }
        stickerHinzu(.person(uid: u, name: ProfilLader.shared.name(u)))
    }

    // MARK: Ablauf

    private func merken() {
        verlauf.append(arbeit)
        if verlauf.count > 40 { verlauf.removeFirst() }
    }

    private func rueckgaengig() {
        guard let v = verlauf.popLast() else { return }
        withAnimation(Bewegung.ruhig) { arbeit = v }
    }

    private func fertigTippen() {
        switch werkzeug {
        case .text: textFertig()
        case .pipette(let id): werkzeug = .text(id); textFokus = true
        case .zeichnen:
            if arbeit.zeichenFlaeche == .zero { arbeit.zeichenFlaeche = flaeche }
            werkzeug = .keins
        case .zuschnitt, .licht, .filter: werkzeug = .keins
        case .keins: Task { await abschliessen() }
        }
    }

    /// Bild 1080 × 1920 rechnen (gleiche Leinwand wie am Bildschirm), Entwurf zurückgeben, schließen
    private func abschliessen() async {
        guard arbeit.geaendert else { entwurf = arbeit; fertig(nil); schliessen(); return }
        rechnet = true
        defer { rechnet = false }
        // Das gezeigte Foto kann der letzten Änderung noch hinterherhinken: „Gesichter unscharf“ und gleich „Fertig“ gab das
        // Bild mit erkennbaren Gesichtern heraus (Analyse 31.12.2026). Darum hier mit dem letzten Stand rechnen.
        if !arbeit.werte.istOriginal || foto == nil {
            if basis == nil { basis = StoryBildRechnung.vorbereiten(original).map { StoryBildKiste(bild: $0) } }
            guard let basis, let e = await Self.werteRechnen(basis, arbeit.werte) else {
                zeigeHinweis("Das Bild konnte nicht gerechnet werden. Bitte noch einmal.")
                return
            }
            foto = UIImage(cgImage: e.0.bild)
            rand = (e.1, e.2)
        }
        entwurf = arbeit
        fertig(Self.leinwandBild(foto: foto, rand: rand, entwurf: arbeit))
        schliessen()
    }

    private static func leinwandBild(foto: UIImage?, rand: (StoryFarbe, StoryFarbe), entwurf: StoryEntwurf) -> UIImage? {
        let breite: CGFloat = 390
        let r = ImageRenderer(content: StoryLeinwand(foto: foto, rand: rand, entwurf: entwurf).frame(width: breite, height: breite * 16 / 9))
        r.scale = 1080 / breite
        r.isOpaque = true
        return r.uiImage
    }

    /// Bild eines Entwurfs ohne offenes Vollbild rechnen (@Sticker im Menü abgewählt); nil = nicht gelungen
    static func rechnen(original: UIImage, entwurf: StoryEntwurf) async -> UIImage? {
        guard entwurf.geaendert else { return original }
        guard let cg = StoryBildRechnung.vorbereiten(original),
              let e = await werteRechnen(StoryBildKiste(bild: cg), entwurf.werte) else { return nil }
        return leinwandBild(foto: UIImage(cgImage: e.0.bild), rand: (e.1, e.2), entwurf: entwurf)
    }

    private static func werteRechnen(_ basis: StoryBildKiste, _ w: StoryBildWerte) async -> (StoryBildKiste, StoryFarbe, StoryFarbe)? {
        await Task.detached(priority: .userInitiated) { () -> (StoryBildKiste, StoryFarbe, StoryFarbe)? in
            guard let k = StoryBildRechnung.rechnen(basis, w) else { return nil }
            let (o, u) = StoryBildRechnung.randFarben(k)
            return (k, o, u)
        }.value
    }

    private func neuRechnen() async {
        guard let basis else { return }
        let w = arbeit.werte
        guard let ergebnis = await Self.werteRechnen(basis, w), w == arbeit.werte else { return }
        foto = UIImage(cgImage: ergebnis.0.bild)
        rand = (ergebnis.1, ergebnis.2)
    }

    /// kleine Vorschauen je Filter (aus einem 240-px-Bild)
    private func filterVorschauen() async {
        guard let klein = StoryBildRechnung.vorbereiten(original, kante: 240) else { return }
        let k = StoryBildKiste(bild: klein)
        for f in StoryFilter.allCases {
            var w = StoryBildWerte()
            w.filter = f.rawValue
            if let x = await Task.detached(priority: .utility, operation: { StoryBildRechnung.rechnen(k, w) }).value {
                filterBilder[f.rawValue] = UIImage(cgImage: x.bild)
            }
        }
    }
}

/// Eine Ebene am Bildschirm mit Gesten: ein Finger zieht, zwei Finger drehen und vergrößern, Tipp bearbeitet
private struct StoryEbeneGreifbar: View {
    let ebene: StoryEbene
    let flaeche: CGSize
    let aktiv: Bool
    let ziehen: (CGPoint) -> Void
    let ende: (StoryEbene, CGPoint) -> Void
    let tippen: () -> Void
    @State private var verschub: CGSize = .zero
    @State private var faktor: CGFloat = 1
    @State private var winkel: Double = 0
    @State private var letzterOrt: CGPoint = .zero

    var body: some View {
        StoryEbeneInhalt(ebene: ebene, breite: flaeche.width)
            .padding(14)
            .contentShape(Rectangle())
            .scaleEffect(ebene.groesse * faktor)
            .rotationEffect(.radians(ebene.drehung + winkel))
            .position(x: ebene.mitte.x * flaeche.width + verschub.width, y: ebene.mitte.y * flaeche.height + verschub.height)
            .gesture(
                SimultaneousGesture(
                    DragGesture(minimumDistance: 2, coordinateSpace: .named("leinwand"))
                        .onChanged { v in
                            verschub = v.translation
                            letzterOrt = v.location
                            ziehen(v.location)
                        }
                        .onEnded { v in fertig(v.location) },
                    SimultaneousGesture(
                        MagnifyGesture().onChanged { v in faktor = v.magnification }.onEnded { _ in fertig(letzterOrt) },
                        RotateGesture().onChanged { v in winkel = v.rotation.radians }.onEnded { _ in fertig(letzterOrt) }
                    )
                ),
                including: aktiv ? .all : .none
            )
            .onTapGesture { tippen() }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isButton)
            .accessibilityIdentifier("story-ebene")
    }

    private func fertig(_ ort: CGPoint) {
        guard verschub != .zero || faktor != 1 || winkel != 0 else { return }
        var e = ebene
        e.mitte = CGPoint(x: min(1, max(0, e.mitte.x + verschub.width / flaeche.width)), y: min(1, max(0, e.mitte.y + verschub.height / flaeche.height)))
        e.groesse = min(6, max(0.3, e.groesse * faktor))
        e.drehung += winkel
        verschub = .zero; faktor = 1; winkel = 0
        ende(e, ort)
    }
}

/// Zeichenfläche (PencilKit) über dem Rahmen
private struct StoryZeichenFlaeche: UIViewRepresentable {
    @Binding var zeichnung: PKDrawing
    let farbe: UIColor
    let breite: CGFloat

    func makeUIView(context: Context) -> PKCanvasView {
        let v = PKCanvasView()
        v.backgroundColor = .clear
        v.isOpaque = false
        v.drawingPolicy = .anyInput
        v.overrideUserInterfaceStyle = .light
        v.delegate = context.coordinator
        v.drawing = zeichnung
        v.tool = PKInkingTool(.pen, color: farbe, width: breite)
        return v
    }

    func updateUIView(_ v: PKCanvasView, context: Context) {
        context.coordinator.eltern = self
        v.tool = PKInkingTool(.pen, color: farbe, width: breite)
        if v.drawing.strokes.count != zeichnung.strokes.count { v.drawing = zeichnung }
    }

    func makeCoordinator() -> Koordinator { Koordinator(self) }

    final class Koordinator: NSObject, PKCanvasViewDelegate {
        var eltern: StoryZeichenFlaeche
        init(_ e: StoryZeichenFlaeche) { eltern = e }
        func canvasViewDrawingDidChange(_ v: PKCanvasView) {
            if v.drawing.strokes.count != eltern.zeichnung.strokes.count { eltern.zeichnung = v.drawing }
        }
    }
}
