import UIKit
import MapLibre

// Kartenfarben wie die Web-App (10-karte.js `colorStyle`, `darkenStyle`; Rundgang 21.12.2026):
// hell „Papier“ (Land cremefarben, Wasser graublau, Parks blassgrün), im Dunkelmodus warmes Anthrazit wie Apple Karten.
// Vorher blieb die Karte im Dunkelmodus hell, die Glasknöpfe darüber wurden grau auf grau (Rundgang-Bilder dark-karte-*).
// Läuft VOR `ebenenAnlegen`, damit eigene Ebenen (Wege, Punkte) ihre Farben behalten.
enum KartenFarben {
    private static func farbe(_ hex: UInt32) -> NSExpression {
        NSExpression(forConstantValue: UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                                               blue: CGFloat(hex & 0xFF) / 255, alpha: 1))
    }

    static func anwenden(_ stil: MLNStyle, dunkel: Bool) {
        if dunkel { abdunkeln(stil) }
        let c: [String: UInt32] = dunkel
            ? ["bg": 0x2C2B28, "water": 0x1D2426, "park": 0x2F3529, "wood": 0x2C3327, "bld": 0x353430]
            : ["bg": 0xEFEDE6, "water": 0xD5DEDF, "park": 0xDCE3CF, "wood": 0xD3DCC5, "bld": 0xE6E3DA]
        (stil.layer(withIdentifier: "background") as? MLNBackgroundStyleLayer)?.backgroundColor = farbe(c["bg"]!)
        (stil.layer(withIdentifier: "water") as? MLNFillStyleLayer)?.fillColor = farbe(c["water"]!)
        (stil.layer(withIdentifier: "waterway") as? MLNLineStyleLayer)?.lineColor = farbe(c["water"]!)
        if let p = stil.layer(withIdentifier: "park") as? MLNFillStyleLayer {
            p.fillColor = farbe(c["park"]!); p.fillOpacity = NSExpression(forConstantValue: 1)
        }
        if let w = stil.layer(withIdentifier: "landcover_wood") as? MLNFillStyleLayer {
            w.fillColor = farbe(c["wood"]!); w.fillOpacity = NSExpression(forConstantValue: 1)
        }
        (stil.layer(withIdentifier: "building") as? MLNFillStyleLayer)?.fillColor = farbe(c["bld"]!)
        (stil.layer(withIdentifier: "landuse_residential") as? MLNFillStyleLayer)?.fillColor = farbe(c["bg"]!)
    }

    /// Web `darkenStyle`: jede Ebene der Grundkarte nach Art einfärben
    private static func abdunkeln(_ stil: MLNStyle) {
        for l in stil.layers {
            let id = l.identifier
            switch l {
            case let b as MLNBackgroundStyleLayer: b.backgroundColor = farbe(0x2C2B28)
            case let f as MLNFillStyleLayer:
                f.fillColor = farbe(id.contains("water") ? 0x1D2426
                                    : ["park", "wood", "grass", "landcover"].contains(where: id.contains) ? 0x2F3529
                                    : id.contains("building") ? 0x353430 : 0x2C2B28)
                // Hausumrisse bringt der Stil in Hellgrau mit: dunkel lagen sie sonst als weißes Netz über der ganzen Karte (31.12.2026)
                if id.contains("building") { f.fillOutlineColor = farbe(0x45433E) }
            case let s as MLNLineStyleLayer:
                s.lineColor = farbe(id.contains("water") ? 0x1D2426
                                    : (id.contains("boundary") || id.contains("admin")) ? 0x4A4843
                                    : id.contains("casing") ? 0x2C2B28 : 0x3F3E3A)
            case let t as MLNSymbolStyleLayer:
                t.textColor = farbe(0xA6A39A); t.textHaloColor = farbe(0x2C2B28)
            default: break
            }
        }
    }
}
