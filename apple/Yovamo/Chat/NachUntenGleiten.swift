import QuartzCore
import UIKit
import YovamoKern

/// „Nach unten“ im Chat als EINE weiche Bewegung im Bildtakt (Ferdinand 20.12.2026: „noch nicht flüssig genug, in der
/// Claude-App am iPhone gut gelöst“). Vorher: bei weiter Strecke erst ohne Bewegung 1,5 Bildschirme vor das Ende gesprungen,
/// dann `setContentOffset(animated: true)` (feste Systemdauer), und weil das Ende unterwegs wächst, bis zu dreimal neu
/// angesetzt – jeder Neuansatz startete aus dem Stand (sichtbares Anhalten und Weiterfahren).
///
/// Jetzt: `CADisplayLink` (Apple: „synchronize your drawing to the refresh rate of the display“), bis 120 Bilder/s auf
/// ProMotion-iPhones (dafür `CADisableMinimumFrameDurationOnPhone` in Info.plist, sonst bleibt eine eigene Bewegung bei
/// 60 Bildern/s, während das System-Scrollen 120 läuft). Je Bild wird `contentOffset` der UIScrollView direkt gesetzt –
/// genau wie beim Scrollen mit dem Finger. Lage je Bild aus `ChatNachUntenKurve` (Kern, getestet): Zeit = `targetTimestamp`
/// (wann das Bild erscheint), Ende in jedem Bild neu gelesen. Fasst der Finger an (`isTracking`), hört die Bewegung sofort auf.
@MainActor
final class NachUntenGleiter: NSObject {
    private var takt: CADisplayLink?
    private weak var sv: UIScrollView?
    private var start: CGFloat = 0
    private var uhr: CFTimeInterval = 0
    private var zuletzt: CFTimeInterval = 0
    private var dauer: Double = 0.3
    private var nachlauf = 0
    private var letztesEnde: CGFloat = 0

    var laeuft: Bool { takt != nil }

    /// Stelle, an der der Verlauf ganz unten steht (Inhalt minus sichtbare Höhe plus unterer Rand der Eingabeleiste)
    static func ende(_ sv: UIScrollView) -> CGFloat {
        max(-sv.adjustedContentInset.top, sv.contentSize.height - sv.bounds.height + sv.adjustedContentInset.bottom)
    }

    func los(_ sv: UIScrollView) {
        stopp()
        // laufenden Schwung anhalten: die Bewegung startet an der Stelle, die gerade zu sehen ist
        sv.stopScrollingAndZooming()
        let weg = Self.ende(sv) - sv.contentOffset.y
        guard abs(weg) > 0.5 else { return }
        self.sv = sv
        start = sv.contentOffset.y
        dauer = ChatNachUntenKurve.dauer(strecke: Double(weg), hoehe: Double(sv.bounds.height))
        uhr = 0
        zuletzt = CACurrentMediaTime()
        nachlauf = 0
        let l = CADisplayLink(target: self, selector: #selector(schritt(_:)))
        l.preferredFrameRateRange = CAFrameRateRange(minimum: 60, maximum: 120, preferred: 120)
        l.add(to: .main, forMode: .common)
        takt = l
    }

    func stopp() {
        takt?.invalidate()
        takt = nil
    }

    @objc private func schritt(_ l: CADisplayLink) {
        guard let sv, sv.window != nil, !sv.isTracking else { stopp(); return }
        // Uhr der Bewegung: je Bild höchstens 1/30 s weiter. Bleibt ein Bild hängen (langsames Gerät, viele neue Zeilen),
        // fährt die Bewegung danach dort weiter statt mit einem großen Satz (Klicktests Web 20.12.2026)
        uhr += min(1.0 / 30, max(0, l.targetTimestamp - zuletzt))
        zuletzt = l.targetTimestamp
        let t = uhr / dauer
        let ende = Self.ende(sv)
        if t < 1 { letztesEnde = ende }
        let y = ChatNachUntenKurve.stelle(start: Double(start), ende: Double(ende), hoehe: Double(sv.bounds.height), t: t)
        sv.contentOffset = CGPoint(x: sv.contentOffset.x, y: CGFloat(y))
        guard t >= 1 else { return }
        // Am Ende noch ein paar Bilder am lebendigen Ende halten: LazyVStack misst die letzten Zeilen eben erst aus.
        // Steht das Ende 6 Bilder lang still, fertig (höchstens etwa 0,3 s).
        if abs(letztesEnde - ende) < 0.5 { nachlauf += 1 } else { nachlauf = 0 }
        letztesEnde = ende
        if nachlauf >= 6 || t > 1 + 0.3 / dauer { stopp() }
    }
}
