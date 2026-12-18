import UIKit
import MapLibre

// Orte der Grundkarte wie die Web-App (14-wege-orte.js POIGROUPS/addPoiLayers, „wie Apple Karten“):
// gedämpfter Kreis in Gruppenfarbe mit Symbol, Kollisionsprüfung statt Überdecken, weit draußen (ab Zoom 13) nur
// Sehenswertes/Museen/Parks ohne Kirchen, ab Zoom 14 alle; Name in Gruppenfarbe erst ab Zoom 16.
// Speicher: nur ein Bild je Gruppe (nie eines je Ort), Namen als Kartentext (Glyphen der Grundkarte).
enum OrteEbene {
    /// Web POIGROUPS: Gruppe, Farbe, Kartenklassen
    static let gruppen: [(String, UInt32, [String])] = [
        ("essen", 0xD08A45, ["restaurant", "fast_food", "food_court"]),
        ("cafe", 0xA07D5E, ["cafe", "bakery", "ice_cream", "confectionery", "pastry"]),
        ("bar", 0xB66C86, ["bar", "beer", "pub", "biergarten", "nightclub"]),
        ("kultur", 0x8C78AE, ["museum", "art_gallery", "gallery", "theatre", "cinema", "music", "arts_centre", "library"]),
        ("sight", 0x6F74A8, ["attraction", "monument", "memorial", "castle", "viewpoint", "place_of_worship", "landmark"]),
        ("park", 0x5E9970, ["park", "garden", "zoo", "playground"]),
        ("food", 0x4F948A, ["grocery", "supermarket", "marketplace", "convenience", "greengrocer", "deli", "delicatessen", "butcher",
                            "cheese", "seafood", "health_food", "organic", "farm", "bakery_shop"]),
        ("shop", 0x5B8DB8, ["shop", "clothing_store", "books", "jewelry", "gift", "shoes", "department_store", "mall", "art", "music_shop",
                            "fashion", "boutique", "chocolate", "alcohol_shop", "bag", "toys", "perfumery", "cosmetics"])
    ]
    static let weitDraussen: Set<String> = ["sight", "kultur", "park"]

    static func symbol(_ g: String) -> String {
        switch g {
        case "essen": "fork.knife"
        case "cafe": "cup.and.saucer.fill"
        case "bar": "wineglass.fill"
        case "kultur": "building.columns.fill"
        case "park": "leaf.fill"
        case "food": "basket.fill"
        case "shop": "bag.fill"
        default: "star.fill"
        }
    }

    /// Gruppe zu Klasse/Unterklasse (Web poiGrp)
    static func gruppe(klasse: String?, unter: String?) -> String {
        if let u = unter, gruppen.first(where: { $0.0 == "food" })!.2.contains(u) { return "food" }
        if let k = klasse, let g = gruppen.first(where: { $0.0 != "food" && $0.2.contains(k) }) { return g.0 }
        return "sight"
    }

    /// Ausdruck Kartenklasse → Gruppe (Web poiGrp)
    static var gruppenAusdruck: [Any] {
        var m: [Any] = ["match", ["get", "class"]]
        for g in gruppen where g.0 != "food" { m.append(g.2); m.append(g.0) }
        m.append("sight")
        return ["case", ["in", ["coalesce", ["get", "subclass"], ""], ["literal", gruppen.first { $0.0 == "food" }!.2]], "food", m]
    }

    /// Bild je Gruppe: Kreis in Gruppenfarbe mit weißem Rand, weißes Symbol, leichter Schatten (Web poiImg, R 9,5)
    static func bild(_ g: String, farbe: UInt32) -> UIImage {
        let r: CGFloat = 9.5, groesse = CGSize(width: 2 * r + 5, height: 2 * r + 6)
        return UIGraphicsImageRenderer(size: groesse).image { k in
            let c = k.cgContext, m = CGPoint(x: groesse.width / 2, y: groesse.height / 2 - 0.5)
            c.setShadow(offset: CGSize(width: 0, height: 0.9), blur: 1.5, color: UIColor.black.withAlphaComponent(0.28).cgColor)
            c.setFillColor(UIColor.white.cgColor)
            c.fillEllipse(in: CGRect(x: m.x - r - 0.9, y: m.y - r - 0.9, width: 2 * (r + 0.9), height: 2 * (r + 0.9)))
            c.setShadow(offset: .zero, blur: 0)
            c.setFillColor(UIColor(hex: farbe).cgColor)
            c.fillEllipse(in: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r))
            let konf = UIImage.SymbolConfiguration(pointSize: r * 0.95, weight: .semibold)
            if let s = UIImage(systemName: symbol(g), withConfiguration: konf)?.withTintColor(.white, renderingMode: .alwaysOriginal) {
                s.draw(at: CGPoint(x: m.x - s.size.width / 2, y: m.y - s.size.height / 2))
            }
        }
    }

    /// Namen für das Kategorien-Menü (Web poiCats)
    static let namen: [String: String] = ["essen": "Restaurants", "cafe": "Cafés & Süßes", "bar": "Bars", "kultur": "Museen & Kunst",
                                          "sight": "Sehenswertes", "park": "Parks", "food": "Lebensmittel", "shop": "Läden"]

    /// Filter: weit draußen nur Sehenswertes/Museen/Parks (ohne Kirchen), ab Zoom 14 alle (Web poiZoomF), ohne ausgeschaltete Gruppen.
    /// Zoom nur als oberstes step (wie Web zStep), sonst lehnt die Filter-Prüfung den Ausdruck ab
    static func filter(aus: Set<String>) -> NSPredicate {
        let grp = gruppenAusdruck
        let an: [Any] = ["!", ["in", grp, ["literal", Array(aus)]]]
        return NSPredicate(mglJSONObject: ["step", ["zoom"],
            ["all", ["in", grp, ["literal", Array(weitDraussen)]], ["!=", ["coalesce", ["get", "subclass"], ""], "place_of_worship"], an],
            14, an])
    }

    // Vorrang bei Überdeckung (Web symbol-sort-key: OMT-rank + Gruppe), aber nur in WENIGEN Stufen.
    // MapLibre Native zeichnet jede Symbolebene mit datengetriebenem sort-key in einem eigenen Zeichenaufruf je
    // Sortwert und Kachel (Symbol und Text getrennt) – auch ohne Überlappen; gl-js (Web) nur bei allow-overlap.
    // Mit dem rohen rank (1…100+) wurden das tausende Zeichenaufrufe je Bild → Karte hakte (18.12.2026, FALLEN 9).
    /// Rang-Stufen: ab diesem OMT-rank eine Stufe mehr (Rang fehlt = 99)
    static let rangStufen: [(ab: Int, wert: Int)] = [(10, 1), (20, 2), (40, 4)]
    /// Aufschlag je Gruppe: Sehenswertes/Museen/Parks zuerst, übrige Orte danach, Kirchen zuletzt (Web 0/20/300)
    static let aufschlagSonst = 2, aufschlagKirche = 30

    /// Sortwert eines Orts wie der Kartenausdruck `sortAusdruck` (für Tests)
    static func sortWert(rang: Int?, gruppe g: String, unter: String?) -> Int {
        let r = rang ?? 99
        let stufe = rangStufen.last { r >= $0.ab }?.wert ?? 0
        let auf = unter == "place_of_worship" ? aufschlagKirche : weitDraussen.contains(g) ? 0 : aufschlagSonst
        return stufe + auf
    }

    static var sortAusdruck: [Any] {
        var stufe: [Any] = ["step", ["coalesce", ["to-number", ["get", "rank"]], 99], 0]
        for s in rangStufen { stufe.append(s.ab); stufe.append(s.wert) }
        return ["+", stufe, ["case", ["==", ["get", "subclass"], "place_of_worship"], aufschlagKirche,
                             ["in", gruppenAusdruck, ["literal", Array(weitDraussen)]], 0, aufschlagSonst]]
    }

    static func filtern(_ stil: MLNStyle, aus: Set<String>) {
        (stil.layer(withIdentifier: "yv-orte") as? MLNSymbolStyleLayer)?.predicate = filter(aus: aus)
    }

    static func anlegen(_ stil: MLNStyle, sichtbar: Bool, aus: Set<String> = []) {
        guard let quelle = stil.sources.first(where: { $0 is MLNVectorTileSource }) as? MLNVectorTileSource else { return }
        for g in gruppen { stil.setImage(bild(g.0, farbe: g.1), forName: "pi|\(g.0)") }
        let l = MLNSymbolStyleLayer(identifier: "yv-orte", source: quelle)
        l.sourceLayerIdentifier = "poi"
        l.minimumZoomLevel = 13
        let grp = gruppenAusdruck
        l.predicate = filter(aus: aus)
        l.iconImageName = NSExpression(mglJSONObject: ["concat", "pi|", grp])
        l.iconScale = NSExpression(mglJSONObject: ["interpolate", ["linear"], ["zoom"], 13, 0.82, 15, 0.92, 16, 1])
        l.iconAllowsOverlap = NSExpression(forConstantValue: false)
        l.iconPadding = NSExpression(mglJSONObject: ["step", ["zoom"], 26, 14, 20, 15, 12, 16, 4])
        l.symbolSortKey = NSExpression(mglJSONObject: sortAusdruck)
        l.text = NSExpression(mglJSONObject: ["step", ["zoom"], "", 16, ["coalesce", ["get", "name:latin"], ["get", "name"], ""]])
        l.textFontNames = NSExpression(forConstantValue: ["Noto Sans Bold"])
        l.textFontSize = NSExpression(forConstantValue: 11)
        l.textAnchor = NSExpression(forConstantValue: "left")
        l.textOffset = NSExpression(forConstantValue: NSValue(cgVector: CGVector(dx: 1.05, dy: 0)))
        l.textJustification = NSExpression(forConstantValue: "left")
        l.maximumTextWidth = NSExpression(forConstantValue: 9)
        l.textOptional = NSExpression(forConstantValue: true)
        var farbe: [Any] = ["match", grp]
        for g in gruppen { farbe.append(g.0); farbe.append(String(format: "#%06X", g.1)) }
        farbe.append("#8a949e")
        l.textColor = NSExpression(mglJSONObject: ["to-color", farbe])
        l.textHaloColor = NSExpression(forConstantValue: UIColor.white.withAlphaComponent(0.95))
        l.textHaloWidth = NSExpression(forConstantValue: 1.4)
        l.isVisible = sichtbar
        // unter die Beschriftungen der Grundkarte, über die Flächen; Stopps und Wege liegen darüber
        if let namen = stil.layers.first(where: { ($0 as? MLNSymbolStyleLayer) != nil && $0.identifier != "yv-orte" }) {
            stil.insertLayer(l, above: namen)
        } else {
            stil.addLayer(l)
        }
    }
}
