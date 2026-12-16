import Foundation
import UIKit
import MapLibre

/// Länder als Fläche (Web 09j-weltkarte wml/wmlo/wmlp): bereiste Länder grün gefüllt mit feinem Rand,
/// geplante blau gestrichelt umrandet. Quelle: `laender.json` im App-Bündel (wie Reisepass/LaenderDienst), Schlüssel `cc`.
/// Aufruf: `MapLibreKarte(…, laender: .init(besucht: ["PT", "ES"], geplant: ["IT"]))` – nil = keine Länder-Ebene.
nonisolated struct KartenLaender: Equatable, Sendable {
    var besucht: Set<String> = []
    var geplant: Set<String> = []
    init(besucht: Set<String> = [], geplant: Set<String> = []) { self.besucht = besucht; self.geplant = geplant }
}

enum LaenderEbene {
    static let quelle = "yv-laender"
    static let flaeche = "yv-laender-flaeche"
    static let rand = "yv-laender-rand"
    static let geplant = "yv-laender-geplant"

    /// Flächen setzen bzw. ausblenden; `unter` = Name der Ebene, unter der sie liegen (Beschriftungen)
    static func abgleichen(_ stil: MLNStyle, laender: KartenLaender?, unter: String?) {
        if stil.source(withIdentifier: quelle) == nil {
            guard laender != nil, let url = Bundle.main.url(forResource: "laender", withExtension: "json") else { return }
            let q = MLNShapeSource(identifier: quelle, url: url, options: nil)
            stil.addSource(q)
            let dunkel = UITraitCollection.current.userInterfaceStyle == .dark
            let f = MLNFillStyleLayer(identifier: flaeche, source: q)
            f.fillColor = NSExpression(forConstantValue: dunkel ? UIColor(red: 0x6E / 255, green: 0x9C / 255, blue: 0x7C / 255, alpha: 1)
                                                                : UIColor(red: 0x86 / 255, green: 0xB4 / 255, blue: 0x96 / 255, alpha: 1))
            f.fillOpacity = NSExpression(forConstantValue: dunkel ? 0.32 : 0.34)
            let r = MLNLineStyleLayer(identifier: rand, source: q)
            r.lineColor = NSExpression(forConstantValue: dunkel ? UIColor(red: 0x86 / 255, green: 0xB4 / 255, blue: 0x96 / 255, alpha: 1)
                                                               : UIColor(red: 0x6E / 255, green: 0x9C / 255, blue: 0x7C / 255, alpha: 1))
            r.lineWidth = NSExpression(forConstantValue: 0.7)
            r.lineOpacity = NSExpression(forConstantValue: 0.55)
            let p = MLNLineStyleLayer(identifier: geplant, source: q)
            p.lineColor = NSExpression(forConstantValue: dunkel ? UIColor(red: 0x8B / 255, green: 0xA9 / 255, blue: 0xDD / 255, alpha: 1)
                                                               : UIColor(red: 0x4F / 255, green: 0x74 / 255, blue: 0xB3 / 255, alpha: 1))
            p.lineWidth = NSExpression(forConstantValue: 1.3)
            p.lineDashPattern = NSExpression(forConstantValue: [2, 1.6])
            p.lineOpacity = NSExpression(forConstantValue: 0.85)
            for e in [f, r, p] as [MLNStyleLayer] {
                if let u = unter, let n = stil.layer(withIdentifier: u) { stil.insertLayer(e, below: n) } else { stil.addLayer(e) }
            }
        }
        let b = Array(laender?.besucht ?? []), g = Array((laender?.geplant ?? []).subtracting(laender?.besucht ?? []))
        let pb = NSPredicate(format: "cc IN %@", b), pg = NSPredicate(format: "cc IN %@", g)
        (stil.layer(withIdentifier: flaeche) as? MLNFillStyleLayer)?.predicate = pb
        (stil.layer(withIdentifier: rand) as? MLNLineStyleLayer)?.predicate = pb
        (stil.layer(withIdentifier: geplant) as? MLNLineStyleLayer)?.predicate = pg
        for id in [flaeche, rand, geplant] { stil.layer(withIdentifier: id)?.isVisible = laender != nil }
    }
}
