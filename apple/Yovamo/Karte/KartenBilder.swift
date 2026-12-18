import UIKit
import YovamoKern

/// Kartenpunkte als Bilder – 1:1 die Zeichnungen der Web-App (`13-kartenpunkte.js` mkiStop/mkiNeedle/mkiPhoto/mkiPin/mkiDot/mkiHotel/mkLbl,
/// `17c-gruppen.js` mkiClu, `13-kartenpunkte.js` mkiTrip). Maße in Punkten wie die CSS-Pixel im Web.
/// Ferdinand 18.12.2026: „wie die Orte und Ziele auf der Karte dargestellt sind … bei der Web-App war es sehr gut“.
enum KartenBilder {
    // Farben wie Web (Pastell-Tage, kein Schwarz; erledigt grau)
    static let erledigt: UInt32 = 0x7D8A96
    static let dunkel: UInt32 = 0x17212C
    static let grauRing: UInt32 = 0xB9BBC2      // Web clItems G (hell)
    static let tinte = UIColor(red: 0x17 / 255, green: 0x21 / 255, blue: 0x2C / 255, alpha: 1)

    private static func farbe(_ hex: UInt32, _ a: CGFloat = 1) -> UIColor { UIColor(hex: hex).withAlphaComponent(a) }

    /// Zeichenfläche `w`×`h` Punkte, (x, y) = Mitte
    private static func bild(_ w: CGFloat, _ h: CGFloat, _ zeichnen: (CGContext, CGFloat, CGFloat) -> Void) -> UIImage {
        let f = UIGraphicsImageRendererFormat.preferred()
        f.opaque = false
        return UIGraphicsImageRenderer(size: CGSize(width: w, height: h), format: f).image { c in
            zeichnen(c.cgContext, w / 2, h / 2)
        }
    }

    /// Web mkC: gefüllter Kreis
    private static func kreis(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ f: UIColor) {
        g.setFillColor(f.cgColor)
        g.fillEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
    }

    /// Web mkS: weicher Schatten als leicht nach unten versetzte Ellipse (22 %)
    private static func schatten(_ g: CGContext, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat) {
        g.saveGState()
        g.setFillColor(UIColor(hex: 0x0B1219).withAlphaComponent(0.22).cgColor)
        g.fillEllipse(in: CGRect(x: x - r * 1.02, y: y + r * 0.28 - r * 0.98, width: 2 * r * 1.02, height: 2 * r * 0.98))
        g.restoreGState()
    }

    /// Web mkT: Text mittig, Grundlinie bei y
    private static func text(_ t: String, _ x: CGFloat, _ y: CGFloat, _ px: CGFloat, _ f: UIColor, _ gewicht: UIFont.Weight = .bold) {
        let font = UIFont.systemFont(ofSize: px, weight: gewicht)
        let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: f]
        let s = (t as NSString).size(withAttributes: a)
        (t as NSString).draw(at: CGPoint(x: x - s.width / 2, y: y - font.ascender), withAttributes: a)
    }

    private static func foto(_ g: CGContext, _ b: UIImage?, _ x: CGFloat, _ y: CGFloat, _ r: CGFloat, leer: UIColor) {
        g.saveGState()
        g.addEllipse(in: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        g.clip()
        if let b, b.size.width > 0, b.size.height > 0 {
            let s = max(2 * r / b.size.width, 2 * r / b.size.height), w = b.size.width * s, h = b.size.height * s
            b.draw(in: CGRect(x: x - w / 2, y: y - h / 2, width: w, height: h))
        } else {
            g.setFillColor(leer.cgColor)
            g.fill(CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r))
        }
        g.restoreGState()
    }

    // MARK: Stopp

    /// Web mkiStop: nummerierter Kreis in der Tagesfarbe mit weißem Rand (erledigt: ✓ auf Grau); Fotospot: blauer Punkt unten rechts
    static func stopp(_ t: String, farbe f: UInt32, r: CGFloat, deckkraft: CGFloat, spot: Bool) -> UIImage {
        let h = r * 1.4 + 9
        return bild(2 * h, 2 * h) { g, x, y in
            g.setAlpha(deckkraft)
            schatten(g, x, y, r + 1.5)
            kreis(g, x, y, r + 2.6, .white)
            kreis(g, x, y, r, farbe(f))
            text(t, x, y + r * 0.36, r * 1.12, .white)
            g.setAlpha(1)
            if spot { kreis(g, x + r * 0.72, y + r * 0.72, 5.2, .white); kreis(g, x + r * 0.72, y + r * 0.72, 3.3, UIColor(hex: 0x007AFF)) }
        }
    }

    /// Web NDL.L: Stiellänge der Nadel; der Ballon steht NDL.L + R über dem Ort
    static let stiel: CGFloat = 14

    /// Web mkiNeedle: gewählter Stopp ohne Foto als Ballon auf feinem Stiel (wie Apple Karten); Bildmitte = Ort
    static func nadel(_ t: String, farbe f: UInt32, r: CGFloat, spot: Bool) -> UIImage {
        let l = stiel, h = l + 2 * r + 10, w = r + 10
        return bild(2 * w, 2 * h) { g, x, y in
            let cy = y - l - r
            g.saveGState()
            g.setFillColor(UIColor(hex: 0x0B1219).withAlphaComponent(0.28).cgColor)
            g.fillEllipse(in: CGRect(x: x - 5, y: y - 1.8, width: 10, height: 3.6))
            g.restoreGState()
            g.setLineCap(.round)
            g.setStrokeColor(UIColor.white.cgColor); g.setLineWidth(3.4)
            g.move(to: CGPoint(x: x, y: cy + r)); g.addLine(to: CGPoint(x: x, y: y)); g.strokePath()
            g.setStrokeColor(farbe(f).cgColor); g.setLineWidth(1.6)
            g.move(to: CGPoint(x: x, y: cy + r)); g.addLine(to: CGPoint(x: x, y: y - 0.6)); g.strokePath()
            schatten(g, x, cy, r + 1.5)
            kreis(g, x, cy, r + 2.6, .white)
            kreis(g, x, cy, r, farbe(f))
            text(t, x, cy + r * 0.36, r * 1.12, .white)
            if spot { kreis(g, x + r * 0.72, cy + r * 0.72, 5.2, .white); kreis(g, x + r * 0.72, cy + r * 0.72, 3.3, UIColor(hex: 0x007AFF)) }
        }
    }

    // MARK: Foto

    /// Web mkiPhoto: Ring in Tages-/Kategoriefarbe, weißer Rand, Foto rund; optional Nummer-Plakette oben rechts
    static func fotoPunkt(_ b: UIImage?, r: CGFloat, ring: UInt32, deckkraft: CGFloat, nummer: String?) -> UIImage {
        let h = r + 13
        return bild(2 * h, 2 * h) { g, x, y in
            g.setAlpha(deckkraft)
            schatten(g, x, y, r + 2.5)
            kreis(g, x, y, r + 2.5, farbe(ring))
            kreis(g, x, y, r + 0.6, .white)
            foto(g, b, x, y, r - 0.6, leer: UIColor(hex: 0xD9DEE3))
            if let n = nummer, !n.isEmpty {
                let bx = x + r * 0.78, by = y - r * 0.78
                kreis(g, bx, by, 9.5, .white); kreis(g, bx, by, 7.8, farbe(ring))
                text(n, bx, by + 3.8, 11.5, .white)
            }
        }
    }

    // MARK: Gemerkt

    /// Web mkiDot: kleiner Punkt (rausgezoomt) mit weißem Rand
    static func punkt(farbe f: UInt32, deckkraft: CGFloat) -> UIImage {
        bild(16, 18) { g, x, y in
            g.setAlpha(0.18); kreis(g, x, y + 1, 6, UIColor(hex: 0x0B1219))
            g.setAlpha(deckkraft); kreis(g, x, y, 5.9, .white); kreis(g, x, y, 4.1, farbe(f))
        }
    }

    /// Web mkiPin: weißer Kreis mit Ring und Kategorie-Symbol (nah herangezoomt)
    static func nadelKategorie(_ kategorie: String, ring: UInt32, r: CGFloat, strich: CGFloat, deckkraft: CGFloat = 1) -> UIImage {
        bild(2 * r + 10, 2 * r + 14) { g, x, y in
            g.setAlpha(deckkraft)
            schatten(g, x, y, r)
            kreis(g, x, y, r + strich / 2, farbe(ring))
            kreis(g, x, y, r - strich / 2, .white)
            let cfg = UIImage.SymbolConfiguration(pointSize: r * 0.82, weight: .regular)
            if let s = UIImage(systemName: Kategorie.symbol(kategorie), withConfiguration: cfg)?.withTintColor(farbe(ring), renderingMode: .alwaysOriginal) {
                s.draw(at: CGPoint(x: x - s.size.width / 2, y: y - s.size.height / 2))
            }
        }
    }

    // MARK: Unterkunft

    /// Web mkiHotel: dunkles, abgerundetes Quadrat mit weißem Rand und Bett; nicht am Tag blasser (0,6)
    static func unterkunft(an: Bool) -> UIImage {
        bild(34, 38) { g, x, y in
            g.setAlpha(an ? 1 : 0.6)
            schatten(g, x, y, 12)
            g.setFillColor(UIColor.white.cgColor)
            g.addPath(UIBezierPath(roundedRect: CGRect(x: x - 13, y: y - 13, width: 26, height: 26), cornerRadius: 8).cgPath); g.fillPath()
            g.setFillColor(UIColor(hex: dunkel).cgColor)
            g.addPath(UIBezierPath(roundedRect: CGRect(x: x - 10.5, y: y - 10.5, width: 21, height: 21), cornerRadius: 6).cgPath); g.fillPath()
            g.setStrokeColor(UIColor.white.cgColor); g.setLineWidth(1.7); g.setLineCap(.round); g.setLineJoin(.round)
            let p = UIBezierPath()
            p.move(to: CGPoint(x: x - 6, y: y + 5)); p.addLine(to: CGPoint(x: x - 6, y: y - 4.5))
            p.move(to: CGPoint(x: x - 6, y: y + 1.5)); p.addLine(to: CGPoint(x: x + 6, y: y + 1.5)); p.addLine(to: CGPoint(x: x + 6, y: y + 5))
            p.move(to: CGPoint(x: x - 6, y: y + 1.5)); p.addLine(to: CGPoint(x: x - 6, y: y - 1.7)); p.addLine(to: CGPoint(x: x - 1.8, y: y - 1.7))
            p.addArc(withCenter: CGPoint(x: x - 1.8, y: y + 0.9), radius: 2.6, startAngle: -.pi / 2, endAngle: 0, clockwise: true)
            g.addPath(p.cgPath); g.strokePath()
            kreis(g, x + 3.4, y - 2.2, 1.9, .white)
        }
    }

    // MARK: Sammelkreis

    /// Web mkiClu: weißer Kreis, Ring in Anteilen (Tagesfarben, sonst grau), Anzahl in der Mitte – mit Foto: Foto mittig und
    /// graues Zahl-Abzeichen oben rechts. Kein Schwarz, nie leer.
    static func sammelkreis(_ teile: [KartenBuendel.Teil], anzahl n: Int, r: CGFloat, foto b: UIImage?, mitFoto: Bool) -> UIImage {
        let sz = 2 * (r + 12)
        return bild(sz, sz) { g, x, y in
            schatten(g, x, y, r + 1.5)
            kreis(g, x, y, r + 1.5, .white)
            let rr = r - 2.4
            var a0 = -CGFloat.pi / 2
            g.setLineWidth(3.6); g.setLineCap(.round)
            for t in teile {
                let a1 = a0 + 2 * .pi * CGFloat(t.anzahl) / CGFloat(max(1, n))
                let gp = teile.count > 1 ? min(0.09, (a1 - a0) / 4) : 0
                g.setStrokeColor(farbe(t.farbe).cgColor)
                g.addArc(center: CGPoint(x: x, y: y), radius: rr, startAngle: a0 + gp, endAngle: a1 - gp, clockwise: false)
                g.strokePath()
                a0 = a1
            }
            guard mitFoto else {
                text(String(n), x, y + r * 0.26, max(11.5, r * 0.72), UIColor(hex: 0x1C1C1E), .semibold)
                return
            }
            foto(g, b, x, y, r - 5.6, leer: UIColor(hex: 0xD9DEE3))
            let t = String(n), bw = max(19, 9 + CGFloat(t.count) * 7), bx = x + r * 0.74, by = y - r * 0.74
            let kapsel = UIBezierPath(roundedRect: CGRect(x: bx - bw / 2, y: by - 9.5, width: bw, height: 19), cornerRadius: 9.5)
            g.setFillColor(UIColor.white.cgColor); g.addPath(kapsel.cgPath); g.fillPath()
            g.setStrokeColor(UIColor(red: 60 / 255, green: 60 / 255, blue: 67 / 255, alpha: 0.2).cgColor); g.setLineWidth(0.8)
            g.addPath(kapsel.cgPath); g.strokePath()
            text(t, bx, by + 4, 11, UIColor(hex: 0x5C5E66), .semibold)
        }
    }

    // MARK: Reise weit draußen

    /// Web mkiTrip: runder Fotokreis je Ziel (Titelbild), ohne Foto Kürzel auf der Reisefarbe; Ziel ohne Reise: weißer Kreis mit
    /// Lesezeichen; mehrere Ziele verschmolzen: blaues Abzeichen mit Zahl
    static func reise(foto b: UIImage?, r: CGFloat, farbe f: UInt32, kuerzel: String, ziel: Bool, abzeichen: Int) -> UIImage {
        let h = r + 14
        return bild(2 * h, 2 * h) { g, x, y in
            schatten(g, x, y, r + 3)
            kreis(g, x, y, r + 3, .white)
            if let b {
                foto(g, b, x, y, r, leer: .white)
            } else if ziel {
                kreis(g, x, y, r, .white)
                let sc = r / 11
                g.saveGState()
                g.translateBy(x: x - 10 * sc, y: y - 10 * sc); g.scaleBy(x: sc, y: sc)
                let p = UIBezierPath()
                p.move(to: CGPoint(x: 6.8, y: 3)); p.addLine(to: CGPoint(x: 13.2, y: 3))
                p.addQuadCurve(to: CGPoint(x: 15, y: 4.8), controlPoint: CGPoint(x: 15, y: 3))
                p.addLine(to: CGPoint(x: 15, y: 15.9)); p.addLine(to: CGPoint(x: 10, y: 13.4)); p.addLine(to: CGPoint(x: 5, y: 15.9))
                p.addLine(to: CGPoint(x: 5, y: 4.8)); p.addQuadCurve(to: CGPoint(x: 6.8, y: 3), controlPoint: CGPoint(x: 5, y: 3))
                g.setStrokeColor(farbe(f).cgColor); g.setLineWidth(1.9); g.setLineJoin(.round)
                g.addPath(p.cgPath); g.strokePath()
                g.restoreGState()
            } else {
                kreis(g, x, y, r, farbe(f))
                text(kuerzel, x, y + r * 0.36, r * 0.95, .white)
            }
            if abzeichen > 0 {
                let bx = x + r * 0.74, by = y - r * 0.74
                kreis(g, bx, by, 10, .white); kreis(g, bx, by, 8.3, UIColor(hex: 0x007AFF))
                text(String(abzeichen), bx, by + 4, 11.5, .white)
            }
        }
    }

    // MARK: Beschriftung

    /// Web mkLbl: Glas-Pille mit Namen (höchstens 26 Zeichen), links am Bild verankert
    static func beschriftung(_ name: String, kraeftig: Bool) -> UIImage {
        let t = name.count > 26 ? String(name.prefix(25)) + "…" : name
        let font = UIFont.systemFont(ofSize: kraeftig ? 11.5 : 11, weight: .semibold)
        let a: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: tinte.withAlphaComponent(kraeftig ? 1 : 0.82)]
        let w = ceil((t as NSString).size(withAttributes: a).width) + 16
        return bild(w + 2, 22) { g, _, _ in
            let p = UIBezierPath(roundedRect: CGRect(x: 1, y: 1, width: w, height: 20), cornerRadius: 10)
            g.setFillColor(UIColor.white.withAlphaComponent(0.86).cgColor); g.addPath(p.cgPath); g.fillPath()
            g.setStrokeColor(UIColor.black.withAlphaComponent(0.09).cgColor); g.setLineWidth(0.5); g.addPath(p.cgPath); g.strokePath()
            let s = (t as NSString).size(withAttributes: a)
            (t as NSString).draw(at: CGPoint(x: 9, y: 11.5 - s.height / 2), withAttributes: a)
        }
    }
}
