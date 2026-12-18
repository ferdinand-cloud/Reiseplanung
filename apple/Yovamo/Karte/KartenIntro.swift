import UIKit
import MapLibre
import YovamoKern

/// „Karte lebendig nur beim Wechsel“ (docs/BEWEGUNG.md Block 9 Nr. 6, Web `mfxIntro` in 26-effekte.js): bei Reise-/Tageswechsel zeichnet
/// sich die Route entlang, die Punkte ploppen nacheinander auf, sobald die Linie sie erreicht. Gezeichnet auf einer Fläche über der Karte,
/// jedes Bild neu projiziert (die Karte darf sich dabei bewegen, z. B. während des Kartenflugs); die echten Ebenen sind so lange
/// unsichtbar. Beim Schieben und Zoomen bleibt alles ruhig.
@MainActor
final class KartenIntro: UIView {
    struct Linie {
        let punkte: [CLLocationCoordinate2D]
        let farbe: UIColor
        let breite: CGFloat
        let strich: [CGFloat]?
    }
    struct Pin {
        let lage: CLLocationCoordinate2D
        let bild: UIImage
        var t: Double = 0
    }

    private weak var karte: MLNMapView?
    private var linien: [Linie] = []
    private var pins: [Pin] = []
    private var dauer = 0.0, ende = 0.0
    private var start: CFTimeInterval = 0
    private var takt: CADisplayLink?
    private var fertig: () -> Void = {}

    /// Startet das Intro; `fertig` blendet die echten Ebenen wieder ein
    static func starten(auf m: MLNMapView, linien: [Linie], pins: [Pin], fertig: @escaping () -> Void) -> KartenIntro? {
        guard !linien.isEmpty || !pins.isEmpty else { return nil }
        let v = KartenIntro(frame: m.bounds)
        v.karte = m
        v.isUserInteractionEnabled = false
        v.backgroundColor = .clear
        v.isOpaque = false
        v.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        v.linien = linien
        v.fertig = fertig
        // Zeiten aus den Bildschirmlagen jetzt (Web: Stand beim Start)
        let wege = linien.map { l in l.punkte.map { k -> (x: Double, y: Double) in let p = m.convert(k, toPointTo: m); return (Double(p.x), Double(p.y)) } }
        let pp = pins.map { p -> (x: Double, y: Double) in let q = m.convert(p.lage, toPointTo: m); return (Double(q.x), Double(q.y)) }
        let z = KartenBuendel.ploppZeiten(punkte: pp, wege: wege)
        v.pins = pins.enumerated().map { i, p in var p = p; p.t = z.zeiten[i]; return p }
        v.dauer = z.dauer
        v.ende = z.ende
        m.addSubview(v)
        v.start = CACurrentMediaTime()
        let t = CADisplayLink(target: v, selector: #selector(bildAus))
        t.add(to: .main, forMode: .common)
        v.takt = t
        return v
    }

    /// Abbrechen (neuer Wechsel, Ansicht weg): sofort echte Ebenen
    func abbrechen() {
        takt?.invalidate(); takt = nil
        removeFromSuperview()
        fertig()
    }

    @objc private func bildAus() {
        let k = (CACurrentMediaTime() - start) * 1000
        if k >= ende {
            takt?.invalidate(); takt = nil
            fertig()
            UIView.animate(withDuration: 0.18, animations: { self.alpha = 0 }) { _ in self.removeFromSuperview() }
            return
        }
        setNeedsDisplay()
    }

    override func draw(_ rect: CGRect) {
        guard let m = karte, let g = UIGraphicsGetCurrentContext() else { return }
        let k = (CACurrentMediaTime() - start) * 1000
        // Linie gleichmäßig über alle Stücke (Anteil nach Bildschirmlänge jetzt)
        let wege = linien.map { l in l.punkte.map { m.convert($0, toPointTo: self) } }
        var laengen: [[CGFloat]] = [], gesamt: CGFloat = 0
        for w in wege {
            var l: [CGFloat] = [0]
            for i in w.indices.dropFirst() { l.append(l[i - 1] + hypot(w[i].x - w[i - 1].x, w[i].y - w[i - 1].y)) }
            laengen.append(l); gesamt += l.last ?? 0
        }
        var weit = CGFloat(KartenBuendel.sanft(k / dauer)) * gesamt
        g.setLineCap(.round); g.setLineJoin(.round)
        for (n, w) in wege.enumerated() where w.count > 1 && weit > 0 {
            let l = linien[n], ls = laengen[n]
            let bis = min(weit, ls.last ?? 0)
            weit -= ls.last ?? 0
            g.setStrokeColor(l.farbe.cgColor)
            g.setLineWidth(l.breite)
            if let s = l.strich { g.setLineDash(phase: 0, lengths: s.map { $0 * l.breite }) } else { g.setLineDash(phase: 0, lengths: []) }
            g.beginPath()
            g.move(to: w[0])
            for j in w.indices.dropFirst() {
                if ls[j] <= bis { g.addLine(to: w[j]); continue }
                let t = (bis - ls[j - 1]) / max(0.001, ls[j] - ls[j - 1])
                g.addLine(to: CGPoint(x: w[j - 1].x + (w[j].x - w[j - 1].x) * t, y: w[j - 1].y + (w[j].y - w[j - 1].y) * t))
                break
            }
            g.strokePath()
        }
        g.setLineDash(phase: 0, lengths: [])
        // Punkte ploppen federnd (Web: 0,25 → 1 mit Feder, Deckkraft in 120 ms)
        for p in pins {
            let x = (k - p.t) / 360
            guard x > 0 else { continue }
            let s = CGFloat(0.25 + 0.75 * KartenBuendel.feder(x))
            let q = m.convert(p.lage, toPointTo: self)
            let w = p.bild.size.width * s, h = p.bild.size.height * s
            p.bild.draw(in: CGRect(x: q.x - w / 2, y: q.y - h / 2, width: w, height: h), blendMode: .normal, alpha: CGFloat(min(1, x * 3)))
        }
    }
}
