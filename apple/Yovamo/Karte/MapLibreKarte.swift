import SwiftUI
import UIKit
import MapLibre
import YovamoKern

// Karte wie die Web-App (Ferdinand 13.12.2026 18:39): MapLibre Native statt Apple Karten.
// Web: 10-karte.js (STYLE_URL Positron, Globus weit rausgezoomt, globeMinZ), 13-kartenpunkte.js (Stopps), 14-wege-orte.js (Wege).
// Globus: nur im MapLibre-Globus-Build (project.yml, 2026.11.2-globe) über das Stil-Feld "projection".

/// Was die Karte zeigt. Werte statt Objekte: nur bei Änderung wird neu gezeichnet.
nonisolated struct KartenInhalt: Equatable, Sendable {
    nonisolated struct Koord: Equatable, Sendable {
        let breite: Double
        let laenge: Double
    }
    /// Stopp des Tages: nummerierter Kreis in der Tagesfarbe (Web: Punkte im SVG-Overlay)
    nonisolated struct Stopp: Equatable, Sendable {
        let id: String
        let nummer: Int
        let farbe: UInt32
        let erledigt: Bool
        let lage: Koord
        /// Name als Beschriftung rechts neben dem Punkt (Web mkLbl: ab Nähe oder gewählt)
        var name = ""
        /// eigenes Foto des Orts (Foto-ID, Web firstThumb): Fotokreis mit Nummer-Plakette statt Kreis
        var foto: String? = nil
        /// Fotospot (Web p.k==="spot"): blauer Punkt unten rechts
        var spot = false
    }
    nonisolated enum LinienArt: String, Sendable {
        case weg          // Auto: durchgezogen in der Tagesfarbe
        case wegGestrichelt   // zu Fuß/Rad: gestrichelt in der Tagesfarbe
        case fahrt        // ÖPNV-Fahrt in Linienfarbe
        case fussweg      // Fußweg einer Verbindung, grau gestrichelt
        case flug         // Flug: Großkreisbogen, dunkel gestrichelt (Web fl-line)
    }
    nonisolated struct Linie: Equatable, Sendable {
        let id: String
        let farbe: UInt32
        let art: LinienArt
        let punkte: [Koord]
        /// blass zeichnen (Web legSel: nicht gewählte Etappen 0,28)
        var blass = false
    }
    /// Weitere Orte der Reise (Kartenmenü: Gemerkt, Alle Orte, Besucht): kleiner Punkt, Tagesfarbe bzw. grau
    nonisolated struct Punkt: Equatable, Sendable {
        let id: String
        let farbe: UInt32
        let erledigt: Bool
        let lage: Koord
        /// Name neben dem Punkt (Web mkLbl: nah herangezoomt oder gewählt)
        var name = ""
        /// eigenes Foto (Foto-ID): auch rausgezoomt als Foto
        var foto: String? = nil
        /// Kategorie (Symbol am Gemerkt-Punkt, nah herangezoomt)
        var kategorie = ""
        /// gemerkt (nicht eingeplant): grau, rausgezoomt kleiner Punkt (Web mkiDot/mkiPin)
        var gemerkt = false
    }
    /// Unterkunft (Web mkiHotel): die des gezeigten Tages kräftig
    nonisolated struct Unterkunft: Equatable, Sendable {
        let id: String
        let lage: Koord
        let an: Bool
        var name = ""
    }
    /// Ziel einer Reise für „weit draußen“ (Web farItems): Fotokreis je Ziel
    nonisolated struct ReiseZiel: Equatable, Sendable {
        let reise: String
        let name: String
        let reiseName: String
        let lage: Koord
        let gewaehlt: Bool
        /// Anzahl Ziele der Reise
        let alle: Int
        let titelbild: String?
        let farbe: UInt32
        let kuerzel: String
        let istZiel: Bool
    }
    var stopps: [Stopp] = []
    var punkte: [Punkt] = []
    var linien: [Linie] = []
    var gewaehlt: String?
    var unterkuenfte: [Unterkunft] = []
    var reiseZiele: [ReiseZiel] = []
    /// Reise-ID (Fotos laden)
    var reise = ""
    /// Hauptkarte: Sammelkreise wie Apple (Web clPlan) und weit draußen Fotokreise je Ziel (Web farDraw)
    var buendeln = false
    /// Stopps gehören zu einem gewählten Tag (Stufe „Stadtteile“: bleiben einzeln)
    var einTag = false
    /// Welt-Ansicht/Globus: immer Fotokreise je Ziel
    var weltAn = false
    /// nie „weit draußen“ (Navigation, Wählmodus; Web farOn)
    var keinWeit = false
    /// Wechsel von Reise oder Tag (Web MFX.key): Route zeichnet sich, Punkte ploppen
    var wechsel = ""
}

/// Eigene Marken über der Karte (Freunde, Welt-Kreise, Suchtreffer) als SwiftUI-Ansicht
nonisolated struct KartenMarke: Equatable, Identifiable, Sendable {
    /// Schlüssel enthält alles, was die Ansicht verändert (z. B. Mitglieder einer Freundesgruppe)
    let id: String
    let lage: KartenInhalt.Koord
}

/// Kamera von außen bewegen (Ersatz für MapCameraPosition)
@MainActor
final class KartenSteuerung {
    weak var karte: MLNMapView?
    /// Bildschirmpunkt (Fensterkoordinaten) einer Lage, z. B. für Knöpfe neben einem Wegpunkt
    func fensterPunkt(_ l: Lage) -> CGPoint? {
        guard let m = karte else { return nil }
        return m.convert(CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge), toPointTo: nil)
    }
    /// Freie Fläche für „alles zeigen“ (Kopf oben, Bedienelemente unten)
    var rand = UIEdgeInsets(top: 150, left: 70, bottom: 230, right: 50)

    /// Zoomstufe, bei der `meter` die Bildbreite füllen (MapLibre: 512er-Kacheln)
    static func zoom(meter: Double, breite: Double, bildbreite: Double) -> Double {
        log2(40_075_016.686 * max(0.05, cos(breite * .pi / 180)) * max(100, bildbreite) / (512 * max(50, meter)))
    }

    /// Wunsch, solange die Karte noch nicht bereit ist (ohne Größe oder Stil); wird nach dem Stil-Laden ausgeführt
    private enum Ziel { case punkt(CLLocationCoordinate2D, Double), punkte([CLLocationCoordinate2D]), globus(CLLocationCoordinate2D), kamera(LetzteLage.Kamera) }
    private var wartend: Ziel?
    /// true, sobald der Stil geladen ist (setzt der Koordinator)
    var bereit = false {
        didSet { if bereit, let z = wartend { wartend = nil; ausfuehren(z, animiert: false) } }
    }

    /// Wunsch nachholen, sobald die Karte Größe hat (vorher blieb er liegen, wenn der Stil schon bereit war: Karte stand am Globus)
    func nachholen() {
        guard let z = wartend, bereit, let m = karte, m.bounds.width > 50 else { return }
        wartend = nil
        ausfuehren(z, animiert: false)
    }

    /// Kamera, die die Punkte zeigt (Web fitPoints): höchstens so nah, dass ein Bildpunkt `minM` Meter zeigt
    private func passend(_ m: MLNMapView, _ p: [CLLocationCoordinate2D], rand r: UIEdgeInsets, minM: Double) -> MLNMapCamera {
        var sw = CLLocationCoordinate2D(latitude: p.map(\.latitude).min() ?? 0, longitude: p.map(\.longitude).min() ?? 0)
        var ne = CLLocationCoordinate2D(latitude: p.map(\.latitude).max() ?? 0, longitude: p.map(\.longitude).max() ?? 0)
        // Zoom, bei dem die Punkte die freie Fläche füllen (Mercator, 512er-Kacheln); zu nah → Rahmen um die Mitte vergrößern
        func y(_ la: Double) -> Double { let s = sin(max(-85, min(85, la)) * .pi / 180); return 0.5 - log((1 + s) / (1 - s)) / (4 * .pi) }
        func la(_ y: Double) -> Double { 90 - 360 * atan(exp((y - 0.5) * 2 * .pi)) / .pi }
        let w = max(20, Double(m.bounds.width - r.left - r.right)), h = max(20, Double(m.bounds.height - r.top - r.bottom))
        let dx = max(1e-9, (ne.longitude - sw.longitude) / 360), dy = max(1e-9, y(sw.latitude) - y(ne.latitude))
        let z = log2(min(w / (512 * dx), h / (512 * dy)))
        let mitteLa = (sw.latitude + ne.latitude) / 2
        let grenze = KartenBuendel.zoom(meterProPunkt: minM, breite: mitteLa)
        if z > grenze {
            let k = pow(2, z - grenze), cx = (sw.longitude + ne.longitude) / 2, cy = (y(sw.latitude) + y(ne.latitude)) / 2
            let hx = (ne.longitude - sw.longitude) / 2 * k, hy = (y(sw.latitude) - y(ne.latitude)) / 2 * k
            sw = CLLocationCoordinate2D(latitude: la(cy + max(hy, 1e-9)), longitude: cx - max(hx, 1e-9))
            ne = CLLocationCoordinate2D(latitude: la(cy - max(hy, 1e-9)), longitude: cx + max(hx, 1e-9))
        }
        return m.camera(m.camera, fitting: MLNCoordinateBounds(sw: sw, ne: ne), edgePadding: r)
    }

    /// Kartenflug nach Entfernung (BEWEGUNG.md Block 9 Nr. 7, Web fxCam): bis 50 km gleiten 0,8 s, bis 2.000 km Bogen 1,5 s,
    /// darüber über den Globus 2,5 s; ohne Effekte (Vorschau, Bewegung reduzieren) sofort
    private func flug(_ m: MLNMapView, _ c: MLNMapCamera) {
        guard KartenPunkteEbene.effekte else { m.setCamera(c, animated: false); return }
        let a = m.centerCoordinate, b = c.centerCoordinate
        let f = KartenBuendel.flug(von: (a.latitude, a.longitude), nach: (b.latitude, b.longitude))
        switch f {
        case .kurz, .gleiten:
            m.setCamera(c, withDuration: f == .kurz ? 0.6 : f.dauer, animationTimingFunction: CAMediaTimingFunction(controlPoints: 0.25, 0.1, 0.25, 1))
        case .bogen:
            m.fly(to: c, withDuration: f.dauer, completionHandler: nil)
        case .globus:
            // über den Globus: Scheitel etwa bei Zoom 2 (Web minZoom 2)
            m.fly(to: c, withDuration: f.dauer, peakAltitude: 12_000_000, completionHandler: nil)
        }
    }

    private func ausfuehren(_ z: Ziel, animiert: Bool) {
        guard let m = karte, bereit, m.bounds.width > 50 else { wartend = z; return }
        switch z {
        case let .punkt(k, meter):
            let zoom = Self.zoom(meter: meter, breite: k.latitude, bildbreite: Double(m.bounds.width))
            let z0 = min(18, max(m.minimumZoomLevel, zoom))
            guard animiert else { m.setCenter(k, zoomLevel: z0, animated: false); return }
            // gleiche Bildbreite in Metern als Rahmen um den Punkt
            let halb = 0.5 * 78_271.517 * Double(m.bounds.width) / pow(2, z0) / (111_320 * max(0.05, cos(k.latitude * .pi / 180)))
            let c = m.camera(m.camera, fitting: MLNCoordinateBounds(sw: CLLocationCoordinate2D(latitude: k.latitude, longitude: k.longitude - halb),
                                                                     ne: CLLocationCoordinate2D(latitude: k.latitude, longitude: k.longitude + halb)),
                             edgePadding: .zero)
            flug(m, c)
        case let .punkte(p):
            let c = passend(m, p, rand: rand, minM: minM)
            if animiert { flug(m, c) } else { m.setCamera(c, animated: false) }
        case let .globus(k):
            m.setCenter(k, zoomLevel: m.minimumZoomLevel, animated: animiert)
        case let .kamera(c):
            m.setCenter(CLLocationCoordinate2D(latitude: c.breite, longitude: c.laenge), zoomLevel: c.zoom,
                        direction: c.richtung, animated: false)
            if c.neigung > 1 { let k = m.camera; k.pitch = c.neigung; m.setCamera(k, animated: false) }
        }
    }

    func fliegen(zu k: CLLocationCoordinate2D, meter: Double) {
        ausfuehren(.punkt(k, meter), animiert: true)
    }

    /// Ort zeigen, den gleich eine Ortskarte von unten halb verdeckt (Web kvgo → revealPoint(p, 16, true), Ferdinand 20.12.2026:
    /// Tipp in der Tagesleiste öffnete die Ortskarte, die Karte zoomte nicht hin). Mindestens Zoom `zoom` (näher bleibt),
    /// der Punkt kommt in die Mitte der freien Fläche zwischen Kopfleiste und Oberkante des Bereichs `blattY` (globale Punkte;
    /// nil = Ortskarte noch nicht da → halbe Höhe, ihre Öffnungsstufe).
    func ortZeigen(_ k: CLLocationCoordinate2D, zoom: Double, blattY: CGFloat?) {
        guard let m = karte, bereit, m.bounds.width > 50 else { fliegen(zu: k, meter: 900); return }
        let z0 = min(18, max(m.zoomLevel, zoom))
        let h = m.bounds.height
        let oben = m.safeAreaInsets.top + 64
        var unten = h * 0.5
        if let y = blattY { unten = max(0, h - m.convert(CGPoint(x: 0, y: y), from: nil).y) }
        if h - oben - unten < 80 { unten = max(0, h - oben - 80) }
        // Mitte so weit verschieben, dass der Punkt `ab` über der Bildmitte liegt (Mercator, 512er-Kacheln; Drehung beachtet).
        // camera(_:fitting:edgePadding:) verschob die Mitte nicht (Mac-Prüfung 20.12.2026: Punkt blieb in der Bildmitte unter der Ortskarte, Zoom 15,64)
        let ab = Double(h / 2 - (oben + h - unten) / 2)
        let welt = 512 * pow(2, z0), dir = m.direction * .pi / 180
        let x = (k.longitude + 180) / 360 * welt - ab * sin(dir)
        let r = k.latitude * .pi / 180
        let y = (1 - log(tan(r) + 1 / cos(r)) / .pi) / 2 * welt + ab * cos(dir)
        let mitte = CLLocationCoordinate2D(latitude: atan(sinh(.pi * (1 - 2 * y / welt))) * 180 / .pi, longitude: x / welt * 360 - 180)
        let c = MLNMapCamera(lookingAtCenter: mitte, altitude: MLNAltitudeForZoomLevel(z0, 0, mitte.latitude, m.bounds.size), pitch: 0, heading: m.direction)
        flug(m, c)
    }

    /// Lage eines Orts auf dem Bildschirm (global) und Zoom, für den Oberflächentest „Ort aus der Tagesleiste“
    func lageAufBild(_ k: CLLocationCoordinate2D) -> (punkt: CGPoint, zoom: Double)? {
        guard let m = karte, bereit else { return nil }
        return (m.convert(m.convert(k, toPointTo: m), to: nil), m.zoomLevel)
    }

    /// Mindestmaßstab beim Einpassen (Web fitPoints minM: 1,6 für Reise/Tag, 1,2 für Sammelkreise)
    private var minM = 1.6

    /// Alle Punkte ins Bild (Web: k2Fit/zfit/fitPoints), Flug nach Entfernung
    func zeigen(_ p: [CLLocationCoordinate2D], minM: Double = 1.6) {
        guard !p.isEmpty else { return }
        if p.count == 1 { fliegen(zu: p[0], meter: 1500); return }
        self.minM = minM
        ausfuehren(.punkte(p), animiert: true)
    }

    /// Mitte verschieben, Zoom bleibt (Ortskarte seitlich wischen)
    func mitte(_ k: CLLocationCoordinate2D) {
        guard let m = karte, bereit else { return }
        m.setCenter(k, animated: true)
    }

    /// Ausschnitt merken/wiederherstellen (Web rp-last · mapSnap)
    var kamera: LetzteLage.Kamera? {
        guard let m = karte, bereit else { return nil }
        return .init(breite: m.centerCoordinate.latitude, laenge: m.centerCoordinate.longitude, zoom: m.zoomLevel,
                     richtung: m.direction, neigung: Double(m.camera.pitch))
    }

    func kameraSetzen(_ c: LetzteLage.Kamera) {
        ausfuehren(.kamera(c), animiert: false)
    }

    /// ÖPNV-Linien im Bild (Kartenmenü, Linien einzeln)
    var linienImBild: [(schluessel: String, name: String, farbe: String)] {
        guard let m = karte else { return [] }
        return LinienkarteEbene.imBild(m)
    }

    /// Nächste gezeichnete Station zu einem Ort (Ortskarte › ÖPNV-Zeile)
    func naechsteHaltestelle(breite: Double, laenge: Double) -> (Haltestelle, Double)? {
        guard let m = karte else { return nil }
        return LinienkarteEbene.naechste(m, bei: CLLocationCoordinate2D(latitude: breite, longitude: laenge))
    }

    /// 3D-Ansicht (Web k23d): Karte neigen bzw. wieder flach
    var istDreiD: Bool { (karte?.camera.pitch ?? 0) > 1 }

    /// Navigation: Karte folgt dem Standort, in Fahrtrichtung gedreht und geneigt (Web navRender, Kompass = Norden oben)
    func fuehren(_ k: CLLocationCoordinate2D, richtung: Double?, geneigt: Bool) {
        guard let m = karte, bereit else { return }
        let c = MLNMapCamera(lookingAtCenter: k, altitude: geneigt ? 520 : 900, pitch: geneigt ? 50 : 0, heading: richtung ?? 0)
        m.setCamera(c, withDuration: 0.8, animationTimingFunction: CAMediaTimingFunction(name: .easeInEaseOut))
    }

    func dreiD(_ an: Bool) {
        guard let m = karte else { return }
        let c = m.camera
        c.pitch = an ? 60 : 0
        m.setCamera(c, withDuration: 0.6, animationTimingFunction: CAMediaTimingFunction(name: .easeInEaseOut))
    }

    /// Weit raus auf den Globus (Welt-Ansicht), Mitte auf `k`
    func globus(_ k: CLLocationCoordinate2D) {
        ausfuehren(.globus(k), animiert: true)
    }

    /// Sichtbare Breite in Metern (Bündeln der Freunde)
    var breiteMeter: Double {
        guard let m = karte else { return 20_000 }
        let b = m.visibleCoordinateBounds
        let breite = (b.ne.latitude + b.sw.latitude) / 2
        return abs(b.ne.longitude - b.sw.longitude) * 111_320 * max(0.05, cos(breite * .pi / 180))
    }
}

struct MapLibreKarte: UIViewRepresentable {
    static let stilAdresse = URL(string: "https://tiles.openfreemap.org/styles/positron")!

    let inhalt: KartenInhalt
    let steuerung: KartenSteuerung
    var marken: [KartenMarke] = []
    var markenAnsicht: (KartenMarke) -> AnyView = { _ in AnyView(EmptyView()) }
    var stoppGetippt: (String?) -> Void = { _ in }
    /// Sammelkreis angetippt (Web clTap): IDs der Orte darin
    var sammelGetippt: ([String]) -> Void = { _ in }
    /// Reise-Fotokreis weit draußen angetippt (Web farTap)
    var reiseGetippt: (KartenBuendel.ReiseKreis) -> Void = { _ in }
    var markeGetippt: (KartenMarke) -> Void = { _ in }
    /// Marke halten und ziehen (Wegpunkte): darf diese Marke gezogen werden, neue Lage nach dem Loslassen
    var markeZiehbar: (KartenMarke) -> Bool = { _ in false }
    var markeGezogen: (KartenMarke, Double, Double) -> Void = { _, _, _ in }
    /// Orte der Grundkarte (Cafés, Lokale, Sehenswertes … aus OpenStreetMap) zeigen (Kartenmenü „Cafés, Lokale & Sehenswertes“)
    var orteZeigen = false
    /// Kartenmenü: 3D gesperrt (Kippen mit zwei Fingern aus)
    var kippenAus = false
    /// Kartenmenü „Bezirke“: Grenzen des Reiseziels (BezirkeModell) und ob sie gezeigt werden
    var bezirke: Bezirke.Stand?
    var bezirkeZeigen = false
    var bezirkeHervor: Set<String> = []
    /// Kartenmenü ÖPNV ⌄ › Leihrad: Stationen mit Live-Stand (LeihradModell)
    var leihrad: Leihrad.Stand?
    var leihradZeigen = false
    /// ÖPNV-Linien der Linienkarte (Kartenmenü „ÖPNV“)
    var oepnvZeigen = false
    /// Kartenmenü ÖPNV ⌄: ausgeschaltete Verkehrsmittel (LinienkarteEbene.arten)
    var oepnvAus: Set<String> = []
    /// Kartenmenü Cafés … ⌄: ausgeschaltete Gruppen der Orte-Ebene
    var orteAus: Set<String> = []
    /// Tipp auf einen Ort der Grundkarte: Name, Lage, Web-Kategorie
    var ortGetippt: (String, Double, Double, String) -> Void = { _, _, _, _ in }
    /// Tipp auf eine Station der Linienkarte (Web dstAt → rtCard)
    var haltestelleGetippt: (Haltestelle) -> Void = { _ in }
    var leihradGetippt: (String) -> Void = { _ in }
    var bezirkGetippt: (String) -> Void = { _ in }
    /// Länder als Fläche (Profil-Weltkarte, Web wml/wmlp): bereist grün gefüllt, geplant gestrichelt; nil = aus
    var laender: KartenLaender?
    var kameraFertig: () -> Void = {}
    /// Leere Karte lange halten (Web lpFire, 750 ms): Lage des Fingers; nil = abgeschaltet (z. B. Welt-Ansicht)
    var langGedrueckt: ((Double, Double) -> Void)?
    /// Wählmodus (z. B. Wegpunkte setzen, Web viaPick): jeder Tipp auf die Karte liefert nur die Lage, Marken bleiben antippbar
    var kartenTipp: ((Double, Double) -> Void)?
    /// Eigenen Ort halten (0,3 s) und ziehen (Web mvStart/mvEnd): darf dieser Punkt verschoben werden?
    var kannVerschieben: (String) -> Bool = { _ in false }
    /// Loslassen an neuer Stelle: Punkt-ID, neue Lage, Fingerstelle im Fenster (für „in die Tageslinie ziehen“)
    var verschoben: (String, Double, Double, CGPoint) -> Void = { _, _, _, _ in }
    /// Während des Ziehens: Fingerstelle im Fenster, nil = losgelassen/abgebrochen
    var ziehtBei: (CGPoint?) -> Void = { _ in }

    func makeCoordinator() -> Koordinator { Koordinator() }

    func makeUIView(context: Context) -> MLNMapView {
        let m = MLNMapView(frame: .zero)
        m.delegate = context.coordinator
        // Hinweis „© OpenStreetMap“ zeigt die Seite selbst als Text (sichtbar ohne Antippen, Lizenzprüfung 12.12.)
        m.logoView.isHidden = true
        m.attributionButton.isHidden = true
        // Kompass wie Web rechts bei den Kartenknöpfen (über Ebenen/Standort), erscheint nur bei gedrehter Karte
        m.compassViewPosition = .bottomRight
        m.compassViewMargins = CGPoint(x: 16, y: 232)
        // Tipp auf den Kompass: nach Norden UND flach (Web: Kompass setzt Drehung und Neigung zurück)
        m.compassView.addGestureRecognizer(UITapGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.kompass(_:))))
        let tipp = UITapGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.getippt(_:)))
        for g in m.gestureRecognizers ?? [] where (g as? UITapGestureRecognizer)?.numberOfTapsRequired == 2 {
            tipp.require(toFail: g)
        }
        m.addGestureRecognizer(tipp)
        let halten = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.gehalten(_:)))
        halten.minimumPressDuration = 0.75
        m.addGestureRecognizer(halten)
        // Verschieben beginnt nur auf einem eigenen Punkt (Delegat prüft), dann hat es Vorrang vor dem Markieren
        let ziehen = UILongPressGestureRecognizer(target: context.coordinator, action: #selector(Koordinator.ziehen(_:)))
        ziehen.minimumPressDuration = 0.3
        ziehen.delegate = context.coordinator
        m.addGestureRecognizer(ziehen)
        halten.require(toFail: ziehen)
        steuerung.karte = m
        context.coordinator.eltern = self
        context.coordinator.stilLaden(m)
        return m
    }

    func updateUIView(_ m: MLNMapView, context: Context) {
        context.coordinator.eltern = self
        context.coordinator.anwenden(m)
    }

    // MARK: Koordinator

    final class Koordinator: NSObject {
        var eltern: MapLibreKarte?
        /// „3D beim Hineinzoomen“ (Web v3d/v3dMoveEnd, Fotos/Profil-Thread): letzte Bewegung war ein Zoom mit den Fingern, schon einmal gekippt
        var zoomGeste = false
        var dreiDFertig = false
        private var stilFertig = false
        private let linien = LinienkarteEbene()
        private var oepnvGezeigt: Bool?
        private var oepnvAusGezeigt: Set<String> = []
        private var orteAusGezeigt: Set<String> = []
        private var bezirkeGezeigt: String?
        private var laenderGezeigt: KartenLaender??
        private var leihradGezeigt: (Leihrad.Stand?, Bool)?
        func linienAbgleichen(_ m: MLNMapView) {
            guard stilFertig, let e = eltern else { return }
            oepnvGezeigt = e.oepnvZeigen
            oepnvAusGezeigt = e.oepnvAus
            linien.abgleichen(m, an: e.oepnvZeigen, unter: Ebene.wegVoll, aus: e.oepnvAus)
        }
        private var gezeichnet: KartenInhalt?
        private var markenStand: [String: MarkenPunkt] = [:]

        /// Stil im Dunkelmodus geladen? Wechselt das Erscheinungsbild, lädt die Karte den Stil neu (Web: darkMQ change → setStyle)
        var dunkelGeladen = false
        private var erscheinungBeobachtet = false

        func stilLaden(_ m: MLNMapView) {
            if !erscheinungBeobachtet {
                erscheinungBeobachtet = true
                m.registerForTraitChanges([UITraitUserInterfaceStyle.self]) { [weak self] (v: MLNMapView, _: UITraitCollection) in
                    guard let self, self.stilFertig, (v.traitCollection.userInterfaceStyle == .dark) != self.dunkelGeladen else { return }
                    self.stilFertig = false
                    self.stilLaden(v)
                }
            }
            // Stil mit Globus (Web: map.setProjection({type:"globe"})) aus dem Gerätespeicher, sofort ohne Netz;
            // nur beim allerersten Start aus dem Netz (Leistung/KartenStil.swift, wie der Service Worker der Web-App)
            if let json = KartenStil.sofort() {
                m.styleJSON = json
                KartenStil.auffrischen()
                return
            }
            Task { [weak m] in
                let json = await KartenStil.json()
                guard let m else { return }
                if let json { m.styleJSON = json } else { m.styleURL = MapLibreKarte.stilAdresse }
            }
        }

        /// Weitestes Rauszoomen: Globus etwa 90 % der kürzeren Bildseite (Web: globeMinZ)
        func mindestZoom(_ m: MLNMapView) {
            let s = min(m.bounds.width, m.bounds.height)
            guard s > 50 else { return }
            m.minimumZoomLevel = max(0, log2(1.02 * Double(s) * .pi / 512))
        }

        @objc func getippt(_ g: UITapGestureRecognizer) {
            guard let m = g.view as? MLNMapView, stilFertig else { return }
            let p = g.location(in: m)
            if let t = eltern?.kartenTipp {
                // Wählmodus „Weg lenken“: Tipp auf eine Marke (Wegpunkt) geht an die Marke, nicht als Kartentipp
                // (der eigene Tipp-Erkenner gewinnt, MapLibre meldet didSelect hier nicht; 20.12.2026)
                var v = m.hitTest(p, with: nil)
                while let w = v, !(w is MLNAnnotationView) { v = w.superview }
                if let mk = ((v as? MLNAnnotationView)?.annotation as? MarkenPunkt)?.marke { eltern?.markeGetippt(mk); return }
                let k = m.convert(p, toCoordinateFrom: m)
                t(k.latitude, k.longitude)
                return
            }
            let r = CGRect(x: p.x - 14, y: p.y - 14, width: 28, height: 28)
            if let t = punkte.treffer(m, bei: p) {
                switch t {
                case .ort(let id): eltern?.stoppGetippt(id)
                case .sammel(let ids): eltern?.sammelGetippt(ids)
                case .reise(let k): eltern?.reiseGetippt(k)
                }
                return
            }
            let f = punkte.ortId(m, bei: p, rand: 6)
            if f.isEmpty, eltern?.orteZeigen == true,
               let o = m.visibleFeatures(in: r, styleLayerIdentifiers: [Ebene.orte]).first,
               let name = (o.attribute(forKey: "name:latin") ?? o.attribute(forKey: "name")) as? String, !name.isEmpty {
                let k = o.coordinate
                let gruppe = OrteEbene.gruppe(klasse: o.attribute(forKey: "class") as? String, unter: o.attribute(forKey: "subclass") as? String)
                eltern?.ortGetippt(name, k.latitude, k.longitude, gruppe == "food" ? "shop" : gruppe)
                return
            }
            if f.isEmpty, eltern?.leihradZeigen == true, let id = LeihradEbene.station(m, bei: p) {
                eltern?.leihradGetippt(id)
                return
            }
            if f.isEmpty, eltern?.oepnvZeigen == true, let h = LinienkarteEbene.station(m, bei: p) {
                eltern?.haltestelleGetippt(h)
                return
            }
            // Tipp auf den Flugbogen selbst (Web: Klick auf die Fluglinie öffnet dasselbe Pop-up wie das Flugzeug)
            if f.isEmpty, let l = m.visibleFeatures(in: r, styleLayerIdentifiers: [Ebene.flug]).first,
               let id = l.attribute(forKey: "id") as? String, id.hasPrefix("fl|") {
                let k = m.convert(p, toCoordinateFrom: m)
                eltern?.markeGetippt(KartenMarke(id: "p|0|" + id.dropFirst(3), lage: .init(breite: k.latitude, laenge: k.longitude)))
                return
            }
            // Bezirk antippen (nur bei eingeschalteten Grenzen, Web Karte „nb:“)
            if f.isEmpty, eltern?.bezirkeZeigen == true, let n = BezirkeEbene.bezirk(m, bei: p) {
                eltern?.bezirkGetippt(n)
                return
            }
            eltern?.stoppGetippt(f.first)
        }

        // MARK: Verschieben (02 Nr. 1)

        private var zieht: (id: String, ansicht: UIView)?

        /// Punkt-ID unter dem Finger, wenn er verschoben werden darf
        func verschiebbar(_ m: MLNMapView, _ p: CGPoint) -> String? {
            guard stilFertig, let e = eltern else { return nil }
            let r = CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)
            for id in punkte.ortId(m, bei: p, rand: 16) where e.kannVerschieben(id) { return id }
            // Ort der Grundkarte (Café …) in die Tageslinie ziehen (Web kvDropAt mit id "poi"): Kennung trägt Name, Lage, Kategorie
            if e.orteZeigen, let o = m.visibleFeatures(in: r, styleLayerIdentifiers: [Ebene.orte]).first,
               let name = (o.attribute(forKey: "name:latin") ?? o.attribute(forKey: "name")) as? String, !name.isEmpty {
                let gruppe = OrteEbene.gruppe(klasse: o.attribute(forKey: "class") as? String, unter: o.attribute(forKey: "subclass") as? String)
                let k = o.coordinate
                let id = "poi|\(gruppe == "food" ? "shop" : gruppe)|\(k.latitude)|\(k.longitude)|\(name)"
                if e.kannVerschieben(id) { return id }
            }
            return nil
        }

        @objc func ziehen(_ g: UILongPressGestureRecognizer) {
            guard let m = g.view as? MLNMapView else { return }
            // Punkt schwebt etwas über dem Finger, damit man sieht, wo er landet
            let p = g.location(in: m)
            let ziel = CGPoint(x: p.x, y: p.y - 28)
            switch g.state {
            case .began:
                guard let id = verschiebbar(m, p) else { g.isEnabled = false; g.isEnabled = true; return }
                m.isScrollEnabled = false   // Karte bleibt stehen, solange der Punkt am Finger hängt
                UIImpactFeedbackGenerator(style: .medium).impactOccurred()
                let v = UIView(frame: CGRect(x: 0, y: 0, width: 30, height: 30))
                v.layer.cornerRadius = 15
                v.backgroundColor = UIColor(Farbe.akzent)
                v.layer.borderColor = UIColor.white.cgColor
                v.layer.borderWidth = 3
                v.layer.shadowOpacity = 0.3
                v.layer.shadowRadius = 6
                v.layer.shadowOffset = CGSize(width: 0, height: 3)
                v.center = p
                v.isUserInteractionEnabled = false
                m.addSubview(v)
                UIView.animate(withDuration: 0.2) { v.center = ziel; v.transform = CGAffineTransform(scaleX: 1.25, y: 1.25) }
                zieht = (id, v)
            case .changed:
                zieht?.ansicht.center = ziel
                if zieht != nil { eltern?.ziehtBei(g.location(in: nil)) }
            case .ended:
                m.isScrollEnabled = true
                guard let z = zieht else { return }
                zieht = nil
                let k = m.convert(ziel, toCoordinateFrom: m)
                UIView.animate(withDuration: 0.18, animations: { z.ansicht.transform = .identity; z.ansicht.alpha = 0 }) { _ in z.ansicht.removeFromSuperview() }
                UISelectionFeedbackGenerator().selectionChanged()
                eltern?.ziehtBei(nil)
                eltern?.verschoben(z.id, k.latitude, k.longitude, g.location(in: nil))
            default:
                m.isScrollEnabled = true
                if zieht != nil { eltern?.ziehtBei(nil) }
                zieht?.ansicht.removeFromSuperview()
                zieht = nil
            }
        }

        @objc func kompass(_ g: UITapGestureRecognizer) {
            guard let m = eltern?.steuerung.karte else { return }
            let c = m.camera
            c.heading = 0
            c.pitch = 0
            m.setCamera(c, withDuration: 0.4, animationTimingFunction: CAMediaTimingFunction(name: .easeInEaseOut))
        }

        /// Halten auf leerer Karte = „Markierter Punkt“; auf eigenen Punkten nicht (dort später Verschieben, 02 Nr. 1)
        @objc func gehalten(_ g: UILongPressGestureRecognizer) {
            guard g.state == .began, let m = g.view as? MLNMapView, stilFertig, let rueck = eltern?.langGedrueckt else { return }
            let p = g.location(in: m)
            guard punkte.ortId(m, bei: p, rand: 14).isEmpty, punkte.treffer(m, bei: p) == nil else { return }
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            let k = m.convert(p, toCoordinateFrom: m)
            rueck(k.latitude, k.longitude)
        }

        func anwenden(_ m: MLNMapView) {
            mindestZoom(m)
            if let e = eltern, m.allowsTilting == e.kippenAus { m.allowsTilting = !e.kippenAus }
            markenAbgleichen(m)
            if stilFertig, let e = eltern, let l = m.style?.layer(withIdentifier: Ebene.orte), l.isVisible != e.orteZeigen {
                l.isVisible = e.orteZeigen
            }
            if stilFertig, let e = eltern, oepnvGezeigt != e.oepnvZeigen || oepnvAusGezeigt != e.oepnvAus { linienAbgleichen(m) }
            if stilFertig, let e = eltern, orteAusGezeigt != e.orteAus, let stil = m.style {
                orteAusGezeigt = e.orteAus
                OrteEbene.filtern(stil, aus: e.orteAus)
            }
            if stilFertig, let e = eltern, let stil = m.style {
                let k = "\(e.bezirkeZeigen)|\(e.bezirke?.zeit ?? 0)|\(e.bezirke?.stadt ?? "")|\(e.bezirkeHervor.sorted())"
                if bezirkeGezeigt != k {
                    bezirkeGezeigt = k
                    let namen = stil.layers.first { $0 is MLNSymbolStyleLayer }?.identifier
                    BezirkeEbene.abgleichen(stil, stand: e.bezirke, an: e.bezirkeZeigen, hervor: e.bezirkeHervor, unter: namen)
                }
            }
            if stilFertig, let e = eltern, let stil = m.style, laenderGezeigt != .some(e.laender) {
                laenderGezeigt = .some(e.laender)
                LaenderEbene.abgleichen(stil, laender: e.laender, unter: stil.layers.first { $0 is MLNSymbolStyleLayer }?.identifier)
            }
            if stilFertig, let e = eltern, let stil = m.style, leihradGezeigt.map({ $0.0 != e.leihrad || $0.1 != e.leihradZeigen }) ?? true {
                leihradGezeigt = (e.leihrad, e.leihradZeigen)
                LeihradEbene.abgleichen(stil, stand: e.leihrad, an: e.leihradZeigen)
            }
            guard stilFertig, let e = eltern, gezeichnet != e.inhalt, let stil = m.style else { return }
            gezeichnet = e.inhalt
            (stil.source(withIdentifier: Ebene.linienQuelle) as? MLNShapeSource)?.shape = Self.linienForm(e.inhalt)
            punkte.neuZeichnen = { [weak self, weak m] in
                guard let self, let m, let i = self.gezeichnet else { return }
                self.punkte.setzen(i, m)
            }
            punkte.weitGeaendert = { [weak self, weak m] w in
                guard let self, let m else { return }
                self.routeSichtbar(m, !w)
            }
            punkte.setzen(e.inhalt, m)
            // Reise/Tag gewechselt (nicht beim ersten Zeichnen, nicht weit draußen): Route zeichnet sich, Punkte ploppen.
            // Die neue Reise lädt oft erst nach dem Wechsel: dann, sobald ihre Punkte da sind.
            let w = e.inhalt.wechsel
            if (introFuer ?? "").isEmpty || punkte.weit || !KartenPunkteEbene.effekte {
                introFuer = w
            } else if w != introFuer, !w.isEmpty, !punkte.gezeichnet.isEmpty {
                introFuer = w
                introStarten(m, e.inhalt)
            }
        }

        // MARK: Punkte, weit draußen, Intro

        let punkte = KartenPunkteEbene()
        private var intro: KartenIntro?
        private var introFuer: String?
        private var routeAn = true

        /// Weit draußen ist die Route aus (Web farOn: Route ausgeblendet)
        func routeSichtbar(_ m: MLNMapView, _ an: Bool) {
            routeAn = an
            for id in [Ebene.wegVoll, Ebene.wegStrich] { m.style?.layer(withIdentifier: id)?.isVisible = an }
        }

        private func introStarten(_ m: MLNMapView, _ i: KartenInhalt) {
            intro?.abbrechen()
            guard let stil = m.style else { return }
            let linien: [KartenIntro.Linie] = i.linien.filter { ($0.art == .weg || $0.art == .wegGestrichelt) && $0.punkte.count > 1 }.map { l in
                .init(punkte: l.punkte.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) },
                      farbe: UIColor(hex: l.farbe).withAlphaComponent(l.blass ? 0.28 : 1),
                      breite: l.art == .weg ? 4 : 3.5, strich: l.art == .weg ? nil : [0.6, 1.8])
            }
            let pins: [KartenIntro.Pin] = punkte.gezeichnet.compactMap { g in punkte.bilder[g.bild].map { .init(lage: g.lage, bild: $0) } }
            let ebenen = [Ebene.wegVoll, Ebene.wegStrich, KartenPunkteEbene.Id.punkte, KartenPunkteEbene.Id.namen, KartenPunkteEbene.Id.namenGewaehlt]
                .compactMap { stil.layer(withIdentifier: $0) }
            intro = KartenIntro.starten(auf: m, linien: linien, pins: pins) { [weak self] in
                for l in ebenen { l.isVisible = l is MLNLineStyleLayer ? (self?.routeAn ?? true) : true }
                self?.intro = nil
            }
            if intro != nil { for l in ebenen { l.isVisible = false } }
        }

        // MARK: Ebenen

        enum Ebene {
            static let linienQuelle = "yv-linien"
            static let orte = "yv-orte"
            static let wegVoll = "yv-weg-voll"
            static let wegStrich = "yv-weg-strich"
            static let fahrtRand = "yv-fahrt-rand"
            static let fahrt = "yv-fahrt"
            static let fussweg = "yv-fussweg"
            static let flug = "yv-flug"
        }

        func ebenenAnlegen(_ stil: MLNStyle) {
            let lq = MLNShapeSource(identifier: Ebene.linienQuelle, shape: nil, options: nil)
            stil.addSource(lq)
            // Unter die ersten Beschriftungen der Grundkarte, damit Straßennamen lesbar bleiben (Web: Route unter den Namen)
            let namen = stil.layers.first { ($0 as? MLNSymbolStyleLayer) != nil }

            func linie(_ id: String, art: [String], farbe: NSExpression, breite: Double, strich: [Double]? = nil, deckkraft: Double = 1) -> MLNLineStyleLayer {
                let l = MLNLineStyleLayer(identifier: id, source: lq)
                l.predicate = NSPredicate(format: "art IN %@", art)
                l.lineColor = farbe
                l.lineWidth = NSExpression(forConstantValue: breite)
                l.lineCap = NSExpression(forConstantValue: "round")
                l.lineJoin = NSExpression(forConstantValue: "round")
                l.lineOpacity = NSExpression(mglJSONObject: ["case", ["==", ["get", "blass"], true], deckkraft * 0.28, deckkraft])
                if let strich { l.lineDashPattern = NSExpression(forConstantValue: strich) }
                return l
            }
            let farbe = NSExpression(mglJSONObject: ["to-color", ["get", "farbe"]])
            let ebenen: [MLNStyleLayer] = [
                linie(Ebene.wegVoll, art: [KartenInhalt.LinienArt.weg.rawValue], farbe: farbe, breite: 4),
                linie(Ebene.wegStrich, art: [KartenInhalt.LinienArt.wegGestrichelt.rawValue], farbe: farbe, breite: 3.5, strich: [0.6, 1.8]),
                linie(Ebene.fahrtRand, art: [KartenInhalt.LinienArt.fahrt.rawValue], farbe: NSExpression(forConstantValue: UIColor.white), breite: 7.5),
                linie(Ebene.fahrt, art: [KartenInhalt.LinienArt.fahrt.rawValue], farbe: farbe, breite: 5),
                linie(Ebene.fussweg, art: [KartenInhalt.LinienArt.fussweg.rawValue], farbe: NSExpression(forConstantValue: UIColor(hex: 0x7E8088)), breite: 3, strich: [0.6, 2]),
                linie(Ebene.flug, art: [KartenInhalt.LinienArt.flug.rawValue], farbe: NSExpression(forConstantValue: UIColor.label), breite: 1.8, strich: [3, 2.5], deckkraft: 0.55)
            ]
            for l in ebenen {
                if let namen { stil.insertLayer(l, below: namen) } else { stil.addLayer(l) }
            }
            orteAusGezeigt = eltern?.orteAus ?? []
            OrteEbene.anlegen(stil, sichtbar: eltern?.orteZeigen ?? false, aus: orteAusGezeigt)

            // Punkte, Sammelkreise, Fotokreise und Namen als Kartenbilder (Web mk/mk-lbl, KartenPunkteEbene)
            punkte.anlegen(stil)
        }

        static func hex(_ f: UInt32) -> String { String(format: "#%06X", f) }

        static func form(_ features: [[String: Any]]) -> MLNShape? {
            let fc: [String: Any] = ["type": "FeatureCollection", "features": features]
            guard let d = try? JSONSerialization.data(withJSONObject: fc) else { return nil }
            return try? MLNShape(data: d, encoding: String.Encoding.utf8.rawValue)
        }

        static func linienForm(_ i: KartenInhalt) -> MLNShape? {
            form(i.linien.filter { $0.punkte.count > 1 }.map { l in
                ["type": "Feature",
                 "geometry": ["type": "LineString", "coordinates": l.punkte.map { [$0.laenge, $0.breite] }],
                 "properties": ["id": l.id, "farbe": hex(l.farbe), "art": l.art.rawValue, "blass": l.blass]]
            })
        }

        // MARK: Marken (SwiftUI über der Karte)

        func markenAbgleichen(_ m: MLNMapView) {
            guard let e = eltern else { return }
            let neu = Dictionary(e.marken.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let weg = markenStand.filter { neu[$0.key] == nil }
            if !weg.isEmpty { m.removeAnnotations(Array(weg.values)) }
            for k in weg.keys { markenStand[k] = nil }
            var dazu: [MarkenPunkt] = []
            // gleiche Kennung, neue Lage (z. B. Wegpunkt nach Löschen eines anderen): Marke versetzen statt stehen lassen
            for (k, mk) in neu {
                guard let p = markenStand[k], p.marke?.lage != mk.lage else { continue }
                p.marke = mk
                p.coordinate = CLLocationCoordinate2D(latitude: mk.lage.breite, longitude: mk.lage.laenge)
            }
            for (k, mk) in neu where markenStand[k] == nil {
                let p = MarkenPunkt()
                p.marke = mk
                p.coordinate = CLLocationCoordinate2D(latitude: mk.lage.breite, longitude: mk.lage.laenge)
                markenStand[k] = p
                dazu.append(p)
            }
            if !dazu.isEmpty { m.addAnnotations(dazu) }
        }
    }
}

/// Anmerkung mit der zugehörigen Marke. nonisolated: MLNPointAnnotation ist nicht an den MainActor gebunden
/// (sonst passen die geerbten init() nicht, Swift 6 mit MainActor-Standard)
nonisolated final class MarkenPunkt: MLNPointAnnotation {
    nonisolated(unsafe) var marke: KartenMarke?
}

/// Hält eine SwiftUI-Ansicht als Anmerkung auf der Karte
final class MarkenAnsicht: MLNAnnotationView {
    private var host: UIHostingController<AnyView>?
    /// ziehbare Marke (Wegpunkt, Web Wegpunkt halten und ziehen): neue Lage nach dem Loslassen
    var gezogen: ((CLLocationCoordinate2D) -> Void)?

    override func setDragState(_ dragState: MLNAnnotationViewDragState, animated: Bool) {
        super.setDragState(dragState, animated: animated)
        switch dragState {
        case .starting:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            UIView.animate(withDuration: 0.18) { self.transform = CGAffineTransform(scaleX: 1.35, y: 1.35) }
        case .ending, .canceling:
            UIView.animate(withDuration: 0.18) { self.transform = .identity }
            if dragState == .ending, let sv = superview, let m = Self.karte(von: self) {
                gezogen?(m.convert(center, toCoordinateFrom: sv))
            }
        default: break
        }
    }

    private static func karte(von v: UIView) -> MLNMapView? {
        var s = v.superview
        while let x = s { if let m = x as? MLNMapView { return m }; s = x.superview }
        return nil
    }

    func setzen(_ v: AnyView) {
        let h: UIHostingController<AnyView>
        if let alt = host { alt.rootView = v; h = alt } else {
            h = UIHostingController(rootView: v)
            h.view.backgroundColor = .clear
            h.sizingOptions = .intrinsicContentSize
            addSubview(h.view)
            host = h
        }
        let s = h.view.intrinsicContentSize
        let g = CGSize(width: max(1, s.width), height: max(1, s.height))
        frame = CGRect(origin: frame.origin, size: g)
        h.view.frame = CGRect(origin: .zero, size: g)
        isUserInteractionEnabled = true
        h.view.isUserInteractionEnabled = false
    }
}

extension MapLibreKarte.Koordinator: @MainActor UIGestureRecognizerDelegate {
    /// Verschieben nur auf einem eigenen Punkt beginnen, sonst bleibt das Halten fürs Markieren frei
    func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
        guard let m = g.view as? MLNMapView else { return false }
        return verschiebbar(m, g.location(in: m)) != nil
    }
}

extension MapLibreKarte.Koordinator: @MainActor MLNMapViewDelegate {
    func mapView(_ mapView: MLNMapView, didFinishLoading style: MLNStyle) {
        Messen.punkt("stil")   // Messmodus (Leistung/Messen.swift): Stil geladen, Zeit seit Start
        // Papier/Dunkel wie Web, vor den eigenen Ebenen (KartenFarben.swift)
        dunkelGeladen = mapView.traitCollection.userInterfaceStyle == .dark
        KartenFarben.anwenden(style, dunkel: dunkelGeladen)
        ebenenAnlegen(style)
        gezeichnet = nil
        bezirkeGezeigt = nil
        leihradGezeigt = nil
        laenderGezeigt = nil
        stilFertig = true
        mindestZoom(mapView)
        anwenden(mapView)
        eltern?.steuerung.bereit = true
        linienAbgleichen(mapView)
    }

    /// Messmodus: gezeichnete Kartenbilder zählen (in Ruhe soll es 0 sein)
    func mapViewDidFinishRenderingFrame(_ mapView: MLNMapView, fullyRendered: Bool) {
        Messen.kartenBild(voll: fullyRendered)
        eltern?.steuerung.nachholen()
    }

    /// Während Zoomen/Drehen nur bei deutlichem Maßstabssprung neu bündeln, sonst wenn die Karte ruht (mit Übergang)
    func mapViewRegionIsChanging(_ mapView: MLNMapView) {
        punkte.kamera(mapView, ruhend: false)
    }

    func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
        punkte.kamera(mapView, ruhend: true)
        linienAbgleichen(mapView)
        // Kompass auch bei nur geneigter Karte zeigen (Web: gedreht ODER gekippt)
        let gekippt: MLNOrnamentVisibility = mapView.camera.pitch > 1 ? .visible : .adaptive
        if mapView.compassView.compassVisibility != gekippt { mapView.compassView.compassVisibility = gekippt }
        eltern?.kameraFertig()
        dreiDBeimZoomen(mapView)
    }

    func mapView(_ mapView: MLNMapView, regionWillChangeWith reason: MLNCameraChangeReason, animated: Bool) {
        zoomGeste = !reason.intersection([.gesturePinch, .gestureZoomIn, .gestureOneFingerZoom]).isEmpty
        // Karte selbst bewegt: Mülleimer/× neben einem Wegpunkt schließen (Web viaAskClose bei movestart)
        if WegpunkteWahl.shared.loeschFrage != nil,
           !reason.intersection([.gesturePan, .gesturePinch, .gestureRotate, .gestureZoomIn, .gestureZoomOut, .gestureOneFingerZoom, .gestureTilt]).isEmpty {
            WegpunkteWahl.shared.loeschFrage = nil
        }
    }

    /// Wie Web v3dMoveEnd: ab Zoom 15 kippt die Karte nach einem Finger-Zoom einmal weich (Gebäude), unter 13,5 wieder flach.
    /// Aus bei Einstellung „3D beim Hineinzoomen“ aus, 3D-Sperre im Kartenmenü oder laufender Navigation.
    private func dreiDBeimZoomen(_ m: MLNMapView) {
        let z = m.zoomLevel, geste = zoomGeste
        zoomGeste = false
        if z < 14.5 { dreiDFertig = false }
        guard geste, KartenEinstellung.dreiDZoom, eltern?.kippenAus != true, !NavigationModell.shared.laeuft else { return }
        let pitch = m.camera.pitch
        let neu: CGFloat? = z < 13.5 && pitch > 1 ? 0 : (!dreiDFertig && z >= 15 && pitch < 5 ? 50 : nil)
        guard let neu else { return }
        if neu > 0 { dreiDFertig = true }
        // nicht direkt im Ereignis bewegen (Web: easeTo in moveend stört die Gesten)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak m] in
            guard let m else { return }
            let c = m.camera
            c.pitch = neu
            m.setCamera(c, withDuration: neu > 0 ? 0.6 : 0.4, animationTimingFunction: CAMediaTimingFunction(name: .easeInEaseOut))
        }
    }

    func mapView(_ mapView: MLNMapView, viewFor annotation: MLNAnnotation) -> MLNAnnotationView? {
        guard let p = annotation as? MarkenPunkt, let mk = p.marke, let e = eltern else { return nil }
        let v = MarkenAnsicht(annotation: annotation, reuseIdentifier: nil)
        v.setzen(e.markenAnsicht(mk))
        if e.markeZiehbar(mk) {
            v.isDraggable = true
            v.gezogen = { [weak self, weak p] k in
                guard let p, let mk = p.marke else { return }
                self?.eltern?.markeGezogen(mk, k.latitude, k.longitude)
            }
        }
        return v
    }

    func mapView(_ mapView: MLNMapView, annotationCanShowCallout annotation: MLNAnnotation) -> Bool { false }

    func mapView(_ mapView: MLNMapView, didSelect annotation: MLNAnnotation) {
        mapView.deselectAnnotation(annotation, animated: false)
        if let p = annotation as? MarkenPunkt, let mk = p.marke { eltern?.markeGetippt(mk) }
    }
}
