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
    }
    var stopps: [Stopp] = []
    var punkte: [Punkt] = []
    var linien: [Linie] = []
    var gewaehlt: String?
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

    private func ausfuehren(_ z: Ziel, animiert: Bool) {
        guard let m = karte, bereit, m.bounds.width > 50 else { wartend = z; return }
        switch z {
        case let .punkt(k, meter):
            let zoom = Self.zoom(meter: meter, breite: k.latitude, bildbreite: Double(m.bounds.width))
            m.setCenter(k, zoomLevel: min(18, max(m.minimumZoomLevel, zoom)), animated: animiert)
        case let .punkte(p):
            var c = p
            m.setVisibleCoordinates(&c, count: UInt(c.count), edgePadding: rand, animated: animiert)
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

    /// Alle Punkte ins Bild (Web: k2Fit/zfit)
    func zeigen(_ p: [CLLocationCoordinate2D]) {
        guard !p.isEmpty else { return }
        if p.count == 1 { fliegen(zu: p[0], meter: 1500); return }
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

        func stilLaden(_ m: MLNMapView) {
            // Stil holen und Globus einschalten (Web: map.setProjection({type:"globe"}))
            Task { [weak m] in
                var json: String?
                if let antwort = try? await URLSession.shared.data(from: MapLibreKarte.stilAdresse),
                   (antwort.1 as? HTTPURLResponse)?.statusCode == 200,
                   var stil = (try? JSONSerialization.jsonObject(with: antwort.0)) as? [String: Any] {
                    stil["projection"] = ["type": "globe"]
                    // Kamera bestimmt die Seite, nicht der Stil (sonst springt sie beim Laden auf dessen Mitte)
                    for k in ["center", "zoom", "bearing", "pitch"] { stil.removeValue(forKey: k) }
                    if let neu = try? JSONSerialization.data(withJSONObject: stil) { json = String(data: neu, encoding: .utf8) }
                }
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
                let k = m.convert(p, toCoordinateFrom: m)
                t(k.latitude, k.longitude)
                return
            }
            let r = CGRect(x: p.x - 14, y: p.y - 14, width: 28, height: 28)
            let f = m.visibleFeatures(in: r, styleLayerIdentifiers: [Ebene.stoppKreis, Ebene.punktKreis])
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
            eltern?.stoppGetippt(f.first?.attribute(forKey: "id") as? String)
        }

        // MARK: Verschieben (02 Nr. 1)

        private var zieht: (id: String, ansicht: UIView)?

        /// Punkt-ID unter dem Finger, wenn er verschoben werden darf
        func verschiebbar(_ m: MLNMapView, _ p: CGPoint) -> String? {
            guard stilFertig, let e = eltern else { return nil }
            let r = CGRect(x: p.x - 16, y: p.y - 16, width: 32, height: 32)
            for f in m.visibleFeatures(in: r, styleLayerIdentifiers: [Ebene.stoppKreis, Ebene.punktKreis]) {
                if let id = f.attribute(forKey: "id") as? String, e.kannVerschieben(id) { return id }
            }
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
            let r = CGRect(x: p.x - 14, y: p.y - 14, width: 28, height: 28)
            guard m.visibleFeatures(in: r, styleLayerIdentifiers: [Ebene.stoppKreis, Ebene.punktKreis]).isEmpty else { return }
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
            (stil.source(withIdentifier: Ebene.stoppQuelle) as? MLNShapeSource)?.shape = Self.stoppForm(e.inhalt)
            (stil.source(withIdentifier: Ebene.linienQuelle) as? MLNShapeSource)?.shape = Self.linienForm(e.inhalt)
            (stil.source(withIdentifier: Ebene.punktQuelle) as? MLNShapeSource)?.shape = Self.punktForm(e.inhalt)
        }

        // MARK: Ebenen

        enum Ebene {
            static let stoppQuelle = "yv-stopps"
            static let linienQuelle = "yv-linien"
            static let stoppKreis = "yv-stopp-kreis"
            static let orte = "yv-orte"
            static let punktQuelle = "yv-punkte"
            static let punktKreis = "yv-punkt-kreis"
            static let stoppZahl = "yv-stopp-zahl"
            static let stoppName = "yv-stopp-name"
            static let punktName = "yv-punkt-name"
            static let wegVoll = "yv-weg-voll"
            static let wegStrich = "yv-weg-strich"
            static let fahrtRand = "yv-fahrt-rand"
            static let fahrt = "yv-fahrt"
            static let fussweg = "yv-fussweg"
            static let flug = "yv-flug"
        }

        func ebenenAnlegen(_ stil: MLNStyle) {
            let sq = MLNShapeSource(identifier: Ebene.stoppQuelle, shape: nil, options: nil)
            let lq = MLNShapeSource(identifier: Ebene.linienQuelle, shape: nil, options: nil)
            stil.addSource(sq)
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

            // weitere Orte der Reise unter den Stopps (Web: kleine Punkte für Gemerkt/andere Tage)
            let pq = MLNShapeSource(identifier: Ebene.punktQuelle, shape: nil, options: nil)
            stil.addSource(pq)
            let punkt = MLNCircleStyleLayer(identifier: Ebene.punktKreis, source: pq)
            punkt.circleRadius = NSExpression(mglJSONObject: ["case", ["get", "gewaehlt"], 9, 6])
            punkt.circleColor = farbe
            punkt.circleStrokeColor = NSExpression(forConstantValue: UIColor.white)
            punkt.circleStrokeWidth = NSExpression(forConstantValue: 2)
            punkt.circleOpacity = NSExpression(mglJSONObject: ["case", ["get", "erledigt"], 0.55, 1])
            punkt.circleStrokeOpacity = punkt.circleOpacity
            punkt.circlePitchAlignment = NSExpression(forConstantValue: "viewport")
            stil.addLayer(punkt)

            let kreis = MLNCircleStyleLayer(identifier: Ebene.stoppKreis, source: sq)
            kreis.circleRadius = NSExpression(mglJSONObject: ["case", ["get", "gewaehlt"], 16, 13])
            kreis.circleColor = farbe
            kreis.circleStrokeColor = NSExpression(forConstantValue: UIColor.white)
            kreis.circleStrokeWidth = NSExpression(forConstantValue: 2)
            kreis.circleOpacity = NSExpression(mglJSONObject: ["case", ["get", "erledigt"], 0.55, 1])
            kreis.circleStrokeOpacity = kreis.circleOpacity
            kreis.circlePitchAlignment = NSExpression(forConstantValue: "viewport")
            stil.addLayer(kreis)

            let zahl = MLNSymbolStyleLayer(identifier: Ebene.stoppZahl, source: sq)
            zahl.text = NSExpression(mglJSONObject: ["to-string", ["get", "nummer"]])
            zahl.textFontNames = NSExpression(forConstantValue: ["Noto Sans Bold"])
            zahl.textFontSize = NSExpression(forConstantValue: 12)
            zahl.textColor = NSExpression(forConstantValue: UIColor.white)
            zahl.textAllowsOverlap = NSExpression(forConstantValue: true)
            zahl.textIgnoresPlacement = NSExpression(forConstantValue: true)
            zahl.textOpacity = kreis.circleOpacity
            stil.addLayer(zahl)

            // Namen neben Stopps und weiteren Orten wie Web mkLbl (13-kartenpunkte): nah herangezoomt alle
            // (ohne Überlappung, Stopps zuerst), der gewählte immer
            Self.namenEbene(stil, id: Ebene.punktName, quelle: pq, vorrang: 2, abstand: 0.9)
            Self.namenEbene(stil, id: Ebene.stoppName, quelle: sq, vorrang: 1, abstand: 1.6)
        }

        static func namenEbene(_ stil: MLNStyle, id: String, quelle: MLNSource, vorrang: Int, abstand: CGFloat) {
            let name = MLNSymbolStyleLayer(identifier: id, source: quelle)
            name.text = NSExpression(mglJSONObject: ["get", "name"])
            name.textFontNames = NSExpression(forConstantValue: ["Noto Sans Bold"])
            // unter Zoom 15 nur der gewählte (Größe 0 = keine Kollisionsbox); Zoom muss außen stehen
            name.textFontSize = NSExpression(mglJSONObject: ["step", ["zoom"], ["case", ["get", "gewaehlt"], 12, 0],
                                                             15, ["case", ["get", "gewaehlt"], 12, 11.5]])
            name.textColor = NSExpression(forConstantValue: UIColor(red: 0.09, green: 0.13, blue: 0.17, alpha: 1))
            name.textHaloColor = NSExpression(forConstantValue: UIColor.white.withAlphaComponent(0.92))
            name.textHaloWidth = NSExpression(forConstantValue: 2)
            name.textAnchor = NSExpression(forConstantValue: "left")
            name.textOffset = NSExpression(forConstantValue: NSValue(cgVector: CGVector(dx: abstand, dy: 0)))
            name.textOptional = NSExpression(forConstantValue: true)
            // text-allow-overlap ist nicht datengesteuert: der gewählte bekommt stattdessen Vorrang beim Platzieren
            name.symbolSortKey = NSExpression(mglJSONObject: ["case", ["get", "gewaehlt"], 0, vorrang])
            name.textOpacity = NSExpression(mglJSONObject: ["case", ["get", "gewaehlt"], 1, ["get", "erledigt"], 0.55, 0.9])
            stil.addLayer(name)
        }

        static func hex(_ f: UInt32) -> String { String(format: "#%06X", f) }

        static func form(_ features: [[String: Any]]) -> MLNShape? {
            let fc: [String: Any] = ["type": "FeatureCollection", "features": features]
            guard let d = try? JSONSerialization.data(withJSONObject: fc) else { return nil }
            return try? MLNShape(data: d, encoding: String.Encoding.utf8.rawValue)
        }

        static func stoppForm(_ i: KartenInhalt) -> MLNShape? {
            form(i.stopps.map { s in
                ["type": "Feature",
                 "geometry": ["type": "Point", "coordinates": [s.lage.laenge, s.lage.breite]],
                 "properties": ["id": s.id, "nummer": s.nummer, "farbe": hex(s.farbe), "name": String(s.name.prefix(26)),
                                "erledigt": s.erledigt, "gewaehlt": s.id == i.gewaehlt]]
            })
        }

        static func punktForm(_ i: KartenInhalt) -> MLNShape? {
            form(i.punkte.map { p in
                ["type": "Feature",
                 "geometry": ["type": "Point", "coordinates": [p.lage.laenge, p.lage.breite]],
                 "properties": ["id": p.id, "farbe": hex(p.farbe), "erledigt": p.erledigt, "gewaehlt": p.id == i.gewaehlt,
                                "name": String(p.name.prefix(26))]]
            })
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
        ebenenAnlegen(style)
        bezirkeGezeigt = nil
        leihradGezeigt = nil
        laenderGezeigt = nil
        stilFertig = true
        mindestZoom(mapView)
        anwenden(mapView)
        eltern?.steuerung.bereit = true
        linienAbgleichen(mapView)
    }

    func mapView(_ mapView: MLNMapView, regionDidChangeAnimated animated: Bool) {
        linienAbgleichen(mapView)
        // Kompass auch bei nur geneigter Karte zeigen (Web: gedreht ODER gekippt)
        let gekippt: MLNOrnamentVisibility = mapView.camera.pitch > 1 ? .visible : .adaptive
        if mapView.compassView.compassVisibility != gekippt { mapView.compassView.compassVisibility = gekippt }
        eltern?.kameraFertig()
        dreiDBeimZoomen(mapView)
    }

    func mapView(_ mapView: MLNMapView, regionWillChangeWith reason: MLNCameraChangeReason, animated: Bool) {
        zoomGeste = !reason.intersection([.gesturePinch, .gestureZoomIn, .gestureOneFingerZoom]).isEmpty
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
