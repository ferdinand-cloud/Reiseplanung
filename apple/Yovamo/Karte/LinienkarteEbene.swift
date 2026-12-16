import UIKit
import MapLibre
import CoreLocation

// ÖPNV-Linien wie die Web-App (12-kartenebenen.js lkIndex/lkHere/lkApply, Stil OV in 10-karte.js):
// eine PMTiles-Datei je Land (GitHub Action „Linienkarte“, Zweig linienkarte), gelesen per Range-Anfrage.
// MapLibre Native liest PMTiles über das Präfix „pmtiles://https://…“ (seit Core 2025, im Globus-Build enthalten).
// Bahn, Tram, U-Bahn, Fähre in Linienfarbe, Linien auf gemeinsamer Strecke nebeneinander (Feld o = Platz), weißer Rand darunter.
// Busse kommen in der Web-App aus Transitland/Stadtpaketen – hier noch nicht.
// Lizenz: Linienkarte ist eine ODbL-Ableitung von OpenStreetMap → Hinweis „© OpenStreetMap“ steht schon unten links.
@MainActor
final class LinienkarteEbene {
    nonisolated static let basis = "https://raw.githubusercontent.com/ferdinand-cloud/Reiseplanung/linienkarte/"
    private struct Land { let id: String; let bb: [Double] }
    private var laender: [Land]?
    private var laedt = false
    /// ausgeschaltete Verkehrsmittel (Kartenmenü ÖPNV ⌄)
    private var aus: Set<String> = []

    /// Gruppen im Menü (Web lTr-Gruppen): Name, Verkehrsmittel
    static let arten: [(String, [String])] = [("U-Bahn", ["metro"]), ("S-Bahn", ["sbahn"]), ("Stadtbahn", ["light"]), ("Tram", ["tram"]),
                                              ("Bahn", ["reg", "train", "long"]), ("Fähre", ["ferry"]), ("Seilbahn", ["funi"])]

    /// Farben je Verkehrsmittel (OV.col.mode), Fähre fein in Petrolblau
    static let farben: [String: String] = ["metro": "#C8102E", "light": "#2A9D8F", "tram": "#D99A00", "sbahn": "#3F8A5A",
                                           "reg": "#7A6A9B", "long": "#9A3B3B", "train": "#5B6B7A", "funi": "#8A5A2B", "ferry": "#08809A"]
    /// ab welcher Zoomstufe ein Verkehrsmittel erscheint (OV.z.mode)
    static let abZoom: [(String, Double)] = [("long", 7), ("reg", 8), ("train", 8), ("sbahn", 9), ("metro", 9),
                                             ("light", 10), ("ferry", 11), ("tram", 12), ("funi", 12)]

    /// Länder im Ausschnitt nachladen und Sichtbarkeit setzen.
    /// `unter` ist nur der Name der Ebene, über der die Linien liegen sollen: der Stil kann sich zwischen Aufruf und
    /// Laden des Index ändern (neu geladen) – eine festgehaltene Ebene aus dem alten Stil lässt insertLayer abstürzen
    /// (NSException, Mac-Prüfer 13.12. main 03bcb656). Darum immer im aktuellen Stil nachsehen.
    func abgleichen(_ m: MLNMapView, an: Bool, unter: String?, aus neuAus: Set<String> = []) {
        guard let stil = m.style else { return }
        if neuAus != aus {
            aus = neuAus
            let p = praedikat
            let sp = stationPraedikat
            for l in laender ?? [] {
                for e in ["lk-\(l.id)-rand", "lk-\(l.id)-ln"] { (stil.layer(withIdentifier: e) as? MLNLineStyleLayer)?.predicate = p }
                (stil.layer(withIdentifier: "lk-\(l.id)-st") as? MLNCircleStyleLayer)?.predicate = sp
                (stil.layer(withIdentifier: "lk-\(l.id)-stn") as? MLNSymbolStyleLayer)?.predicate = sp
            }
        }
        if laender == nil { indexLaden(m, an: an, unter: unter); return }
        let b = m.visibleCoordinateBounds
        let hier = m.zoomLevel >= 5 ? (laender ?? []).filter { l in
            l.bb.count == 4 && !(l.bb[0] > b.ne.longitude || l.bb[2] < b.sw.longitude || l.bb[1] > b.ne.latitude || l.bb[3] < b.sw.latitude)
        } : []
        if an {
            for l in hier where stil.layer(withIdentifier: "lk-\(l.id)-ln") == nil { anlegen(stil, l.id, unter: unter) }
        }
        for l in laender ?? [] {
            let sichtbar = an && hier.contains { $0.id == l.id }
            for e in ["lk-\(l.id)-rand", "lk-\(l.id)-ln", "lk-\(l.id)-st", "lk-\(l.id)-stn"] { stil.layer(withIdentifier: e)?.isVisible = sichtbar }
        }
    }

    /// Stationen (Feld m) nur, wenn ihr Verkehrsmittel an ist; Tram-Halte (r = 0) erst ab Zoom 14
    private var stationPraedikat: NSPredicate {
        let artenAus = aus.filter { !$0.contains(":") }.sorted()
        let m: [Any] = ["get", "m"]
        return NSPredicate(mglJSONObject: ["all", ["!", ["in", m, ["literal", artenAus]]],
                                           ["step", ["zoom"], [">", ["coalesce", ["get", "r"], 1], 0], 14, true]])
    }

    private func indexLaden(_ m: MLNMapView, an: Bool, unter: String?) {
        guard !laedt else { return }
        laedt = true
        Task { [weak self, weak m] in
            let liste = await Self.index().map { Land(id: $0.id, bb: $0.bb) }
            guard let self else { return }
            self.laender = liste
            self.laedt = false
            if let m { self.abgleichen(m, an: an, unter: unter, aus: self.aus) }
        }
    }

    // MARK: Offline (Ferdinand 16.12.2026: ÖPNV auch in der Offline-Karte)

    /// Eintrag aus index.json: Land, Rechteck, Größe in Bytes, Stand
    nonisolated struct IndexEintrag: Sendable { let id: String; let name: String; let bb: [Double]; let bytes: Int; let am: String }

    /// Ordner der geladenen Länder-Dateien (bleibt, bis die letzte Offline-Karte, die sie braucht, gelöscht ist)
    nonisolated static var ordner: URL? {
        guard let a = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return nil }
        let u = a.appendingPathComponent("linienkarte", isDirectory: true)
        try? FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        return u
    }

    /// Geladene Länder-Datei, falls vorhanden
    nonisolated static func lokal(_ id: String) -> URL? {
        guard let u = ordner?.appendingPathComponent(id + ".pmtiles"), FileManager.default.fileExists(atPath: u.path) else { return nil }
        return u
    }

    /// index.json aus dem Netz; die letzte gute Antwort liegt im Ordner, damit die Linien auch ohne Netz erscheinen
    nonisolated static func index() async -> [IndexEintrag] {
        let kopie = ordner?.appendingPathComponent("index.json")
        var daten: Data?
        if let url = URL(string: basis + "index.json"), let a = try? await URLSession.shared.data(from: url),
           (a.1 as? HTTPURLResponse)?.statusCode == 200 {
            daten = a.0
            if let kopie { try? a.0.write(to: kopie) }
        } else if let kopie {
            daten = try? Data(contentsOf: kopie)
        }
        guard let d = daten, let j = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any],
              let l = j["l"] as? [[String: Any]] else { return [] }
        return l.compactMap { e in
            guard let id = e["id"] as? String, let bb = e["bb"] as? [Double] else { return nil }
            return IndexEintrag(id: id, name: e["n"] as? String ?? id, bb: bb,
                                bytes: (e["b"] as? NSNumber)?.intValue ?? 0, am: e["at"] as? String ?? "")
        }
    }

    /// Verkehrsmittel erst ab ihrer Zoomstufe, Busse nie (Web lnZ + rail), ohne ausgeschaltete
    private var praedikat: NSPredicate {
        let m: [Any] = ["get", "m"]
        var filter: [Any] = ["step", ["zoom"], false]
        let stufen = Array(Set(Self.abZoom.map(\.1))).sorted()
        for z in stufen {
            filter.append(z)
            filter.append(["in", m, ["literal", Self.abZoom.filter { $0.1 <= z && !aus.contains($0.0) }.map(\.0)]])
        }
        // einzelne Linien aus (Schlüssel „m:k“ wie Web DOFF)
        let linienAus = aus.filter { $0.contains(":") }.sorted()
        if !linienAus.isEmpty {
            filter = ["all", filter, ["!", ["in", ["concat", m, ":", ["coalesce", ["get", "k"], ""]], ["literal", linienAus]]]]
        }
        return NSPredicate(mglJSONObject: filter)
    }

    private static func zoomReihe(_ a: [(Double, Any)]) -> [Any] {
        var e: [Any] = ["interpolate", ["linear"], ["zoom"]]
        for (z, w) in a { e.append(z); e.append(w) }
        return e
    }

    private func anlegen(_ stil: MLNStyle, _ id: String, unter: String?) {
        // geladene Länder-Datei der Offline-Karte zuerst (MapLibre liest „pmtiles://file://…“), sonst aus dem Netz
        let adresse = Self.lokal(id).map { $0.absoluteString } ?? (Self.basis + id + ".pmtiles")
        guard let url = URL(string: "pmtiles://" + adresse) else { return }
        let q: MLNSource
        if let da = stil.source(withIdentifier: "lk-\(id)") {
            q = da
        } else {
            q = MLNVectorTileSource(identifier: "lk-\(id)", configurationURL: url)
            stil.addSource(q)
        }
        let m: [Any] = ["get", "m"]
        let praedikat = self.praedikat
        // Breite je Zoom (OV.w.rail; Fähre OV.w.ferry)
        let breite: [(Double, Any)] = [
            (10, ["match", m, "tram", 0.6, "funi", 0.7, "ferry", 0.5, 0.8]),
            (12, ["match", m, "tram", 0.9, "funi", 1.0, "ferry", 0.7, 1.2]),
            (14, ["match", m, "tram", 1.5, "funi", 1.6, "ferry", 0.9, 2.0]),
            (16, ["match", m, "tram", 2.3, "funi", 2.4, "ferry", 1.2, 3.0]),
            (18, ["match", m, "tram", 3.4, "funi", 3.4, "ferry", 1.7, 4.5])
        ]
        let platz: [Any] = ["coalesce", ["get", "o"], 0]
        let versatz = Self.zoomReihe([(8, ["*", platz, 0.6]), (10, ["*", platz, 1.2]), (12, ["*", platz, 1.9]),
                                      (14, ["*", platz, 3.1]), (16, ["*", platz, 4.5]), (18, ["*", platz, 6.4])])
        var farbe: [Any] = ["match", m]
        for (k, v) in Self.farben { farbe.append(k); farbe.append(v) }
        farbe.append(Self.farben["train"]!)
        let linienfarbe: [Any] = ["case", ["==", m, "ferry"], Self.farben["ferry"]!,
                                  ["==", ["length", ["coalesce", ["get", "c"], ""]], 7], ["get", "c"], farbe]

        let rand = MLNLineStyleLayer(identifier: "lk-\(id)-rand", source: q)
        rand.sourceLayerIdentifier = "lines"
        rand.predicate = praedikat
        rand.lineColor = NSExpression(forConstantValue: UIColor.white)
        rand.lineOpacity = NSExpression(forConstantValue: 0.9)
        rand.lineWidth = NSExpression(mglJSONObject: Self.zoomReihe(breite.map { z, w in
            (z, ["+", w, ["*", 2, z <= 10 ? 0.5 : z <= 12 ? 0.7 : z <= 14 ? 0.9 : z <= 16 ? 1.2 : 1.6]] as Any)
        }))
        rand.lineOffset = NSExpression(mglJSONObject: versatz)
        rand.lineCap = NSExpression(forConstantValue: "round")
        rand.lineJoin = NSExpression(forConstantValue: "round")

        let ln = MLNLineStyleLayer(identifier: "lk-\(id)-ln", source: q)
        ln.sourceLayerIdentifier = "lines"
        ln.predicate = praedikat
        ln.lineColor = NSExpression(mglJSONObject: ["to-color", linienfarbe])
        ln.lineWidth = NSExpression(mglJSONObject: Self.zoomReihe(breite))
        ln.lineOffset = NSExpression(mglJSONObject: versatz)
        ln.lineCap = NSExpression(forConstantValue: "round")
        ln.lineJoin = NSExpression(forConstantValue: "round")

        for l in [rand, ln] where stil.layer(withIdentifier: l.identifier) == nil {
            if let name = unter, let darueber = stil.layer(withIdentifier: name) { stil.insertLayer(l, below: darueber) } else { stil.addLayer(l) }
        }

        // Stationen (Web dst/STPAINT: weißer Punkt mit Rand in der Farbe des Verkehrsmittels, wächst mit dem Zoom; Name ab Zoom 14)
        let st = MLNCircleStyleLayer(identifier: "lk-\(id)-st", source: q)
        st.sourceLayerIdentifier = "st"
        st.minimumZoomLevel = 11
        st.predicate = stationPraedikat
        st.circleColor = NSExpression(forConstantValue: UIColor.white)
        st.circleStrokeColor = NSExpression(mglJSONObject: ["to-color", farbe])
        st.circleStrokeWidth = NSExpression(mglJSONObject: Self.zoomReihe([(11, 1), (14, 1.6), (17, 2.2)]))
        st.circleRadius = NSExpression(mglJSONObject: Self.zoomReihe([(11, 1.8), (13, 3), (15, 4.2), (17, 5.5)]))
        let name = MLNSymbolStyleLayer(identifier: "lk-\(id)-stn", source: q)
        name.sourceLayerIdentifier = "st"
        name.minimumZoomLevel = 14
        name.predicate = stationPraedikat
        name.text = NSExpression(mglJSONObject: ["to-string", ["get", "n"]])
        name.textFontNames = NSExpression(forConstantValue: ["Noto Sans Regular"])
        name.textFontSize = NSExpression(forConstantValue: 11)
        name.textAnchor = NSExpression(forConstantValue: "top")
        name.textOffset = NSExpression(forConstantValue: NSValue(cgVector: CGVector(dx: 0, dy: 0.7)))
        name.maximumTextWidth = NSExpression(forConstantValue: 9)
        name.textOptional = NSExpression(forConstantValue: true)
        name.textColor = NSExpression(forConstantValue: UIColor(red: 23 / 255, green: 33 / 255, blue: 44 / 255, alpha: 1))
        name.textHaloColor = NSExpression(forConstantValue: UIColor.white)
        name.textHaloWidth = NSExpression(forConstantValue: 1.4)
        // über den Linien, aber unter den Punkten der Reise (die liegen über allen Beschriftungen)
        let punkte = stil.layers.first { ["yv-orte", "yv-punkt-kreis", "yv-stopp-kreis"].contains($0.identifier) }?.identifier
        for l in [st, name] as [MLNStyleLayer] where stil.layer(withIdentifier: l.identifier) == nil {
            if let punkte, let darueber = stil.layer(withIdentifier: punkte) { stil.insertLayer(l, below: darueber) } else { stil.addLayer(l) }
        }
    }

    /// Station unter dem Finger (Web dstAt): Name, Art, Lage, Linien, die dort gezeichnet sind
    static func station(_ m: MLNMapView, bei p: CGPoint) -> Haltestelle? {
        guard let stil = m.style else { return nil }
        let ids = Set(stil.layers.map(\.identifier).filter { $0.hasPrefix("lk-") && $0.hasSuffix("-st") })
        guard !ids.isEmpty else { return nil }
        let r = CGRect(x: p.x - 14, y: p.y - 14, width: 28, height: 28)
        let treffer = m.visibleFeatures(in: r, styleLayerIdentifiers: ids).min { a, b in
            let pa = m.convert(a.coordinate, toPointTo: m), pb = m.convert(b.coordinate, toPointTo: m)
            return hypot(pa.x - p.x, pa.y - p.y) < hypot(pb.x - p.x, pb.y - p.y)
        }
        guard let f = treffer else { return nil }
        let k = f.coordinate, z = m.convert(k, toPointTo: m)
        let lnIds = Set(stil.layers.map(\.identifier).filter { $0.hasPrefix("lk-") && $0.hasSuffix("-ln") })
        var linien: [Haltestelle.Linie] = []
        var gesehen = Set<String>()
        for l in m.visibleFeatures(in: CGRect(x: z.x - 8, y: z.y - 8, width: 16, height: 16), styleLayerIdentifiers: lnIds) {
            guard let art = l.attribute(forKey: "m") as? String, let n = l.attribute(forKey: "k") as? String,
                  !n.isEmpty, !n.contains(","), gesehen.insert("\(art):\(n)").inserted else { continue }
            let c = l.attribute(forKey: "c") as? String ?? ""
            linien.append(.init(name: String(n.prefix(24)), farbe: c.count == 7 ? c : farben[art] ?? "#808183"))
        }
        let art = f.attribute(forKey: "m") as? String ?? "train"
        return Haltestelle(name: (f.attribute(forKey: "n") as? String).flatMap { $0.isEmpty ? nil : $0 } ?? "Haltestelle",
                           art: art == "ferry" ? "Anleger" : "Station", breite: k.latitude, laenge: k.longitude,
                           linien: Array(linien.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }.prefix(16)))
    }

    /// Nächste gezeichnete Station zu einem Ort (Web nearStation für die ÖPNV-Zeile der Ortskarte): höchstens `meter` entfernt,
    /// nur was gerade gezeichnet ist (Ebene „st“ der Linienkarte). Ergebnis mit Entfernung in Metern.
    static func naechste(_ m: MLNMapView, bei k: CLLocationCoordinate2D, meter: Double = 800) -> (Haltestelle, Double)? {
        guard let stil = m.style else { return nil }
        let ids = Set(stil.layers.map(\.identifier).filter { $0.hasPrefix("lk-") && $0.hasSuffix("-st") })
        guard !ids.isEmpty else { return nil }
        let mpp = max(m.metersPerPoint(atLatitude: k.latitude), 0.01)
        let r = min(meter / mpp, 900)
        let z = m.convert(k, toPointTo: m)
        let ort = CLLocation(latitude: k.latitude, longitude: k.longitude)
        let beste = m.visibleFeatures(in: CGRect(x: z.x - r, y: z.y - r, width: 2 * r, height: 2 * r), styleLayerIdentifiers: ids)
            .map { f in (f, ort.distance(from: CLLocation(latitude: f.coordinate.latitude, longitude: f.coordinate.longitude))) }
            .filter { $0.1 <= meter }
            .min { $0.1 < $1.1 }
        guard let beste, let h = station(m, bei: m.convert(beste.0.coordinate, toPointTo: m)) else { return nil }
        return (h, beste.1)
    }

    /// Linien, die gerade im Bild gezeichnet sind (Kartenmenü ÖPNV ⌄ › Linien einzeln): Schlüssel „m:k“, Name, Farbe
    static func imBild(_ m: MLNMapView) -> [(schluessel: String, name: String, farbe: String)] {
        guard let stil = m.style else { return [] }
        let ids = Set(stil.layers.map(\.identifier).filter { $0.hasPrefix("lk-") && $0.hasSuffix("-ln") })
        guard !ids.isEmpty else { return [] }
        var gesehen: [String: (String, String)] = [:]
        for f in m.visibleFeatures(in: m.bounds, styleLayerIdentifiers: ids) {
            guard let art = f.attribute(forKey: "m") as? String, let k = f.attribute(forKey: "k") as? String,
                  !k.isEmpty, !k.contains(",") else { continue }
            let c = f.attribute(forKey: "c") as? String ?? ""
            gesehen["\(art):\(k)"] = (k, c.count == 7 ? c : farben[art] ?? "#808183")
        }
        return gesehen.map { (schluessel: $0.key, name: $0.value.0, farbe: $0.value.1) }
            .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}
