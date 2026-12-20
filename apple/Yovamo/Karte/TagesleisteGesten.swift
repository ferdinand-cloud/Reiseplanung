import SwiftUI
import UIKit

// Gesten der offenen Tagesleiste auf der Karte (KompakterPlan), wie Web 24-karte-v1.js (KVLP/KVRD, swMove/swEnd).
// Bewusst UIKit-Erkenner statt SwiftUI-Gesten: Seit iOS 18 blockiert ein DragGesture (auch als simultaneousGesture)
// an einer Zeile in einer ScrollView das Scrollen, und ein abgebrochenes LongPress→Drag ruft onEnded nie auf
// (Zeile blieb blau angehoben). Fehler 19.12.2026, IMG_3520/3521; docs/FALLEN.md.

/// 0,3 s halten hebt die Zeile an, danach folgt sie dem Finger (Web KVLP 300 ms, 8 px Spielraum).
/// Bewegt sich der Finger vorher um mehr als 8 px, scheitert der Erkenner und die Liste scrollt ganz normal.
struct ZeileHaltenZiehen: UIGestureRecognizerRepresentable {
    var aktiv: Bool
    /// Finger im Inhalt der Liste (scrollt mit) und in der Insel (steht)
    let beginn: (_ inhalt: CGPoint, _ insel: CGPoint) -> Void
    let bewegt: (_ inhalt: CGPoint, _ insel: CGPoint) -> Void
    /// abgebrochen = true: System hat die Berührung genommen (nichts speichern)
    let ende: (_ abgebrochen: Bool) -> Void

    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let g = UILongPressGestureRecognizer()
        g.minimumPressDuration = 0.3
        g.allowableMovement = 8
        g.isEnabled = aktiv
        return g
    }

    func updateUIGestureRecognizer(_ g: UILongPressGestureRecognizer, context: Context) {
        if g.isEnabled != aktiv { g.isEnabled = aktiv }
    }

    func handleUIGestureRecognizerAction(_ g: UILongPressGestureRecognizer, context: Context) {
        let a = context.converter.location(in: .named(KompakterPlan.inhaltRaum))
        let b = context.converter.location(in: .named(KompakterPlan.inselRaum))
        switch g.state {
        case .began: beginn(a, b)
        case .changed: bewegt(a, b)
        case .ended: ende(false)
        case .cancelled, .failed: ende(true)
        default: break
        }
    }
}

/// Seitliches Wischen auf einer Zeile (Web swMove): beginnt nur bei klar seitlicher Bewegung – nach links immer,
/// nach rechts nur mit `rechts` (zurück in Gemerkt, Ferdinand 20.12.2026); senkrecht bleibt es beim Scrollen der Liste.
struct ZeileLinksWischen: UIGestureRecognizerRepresentable {
    var aktiv: Bool
    var rechts = false
    let aenderung: (CGFloat) -> Void
    /// Weg und Tempo (pt/s, negativ = nach links)
    let ende: (_ weg: CGFloat, _ tempo: CGFloat) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Koordinator { Koordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let g = UIPanGestureRecognizer()
        g.delegate = context.coordinator
        g.isEnabled = aktiv
        context.coordinator.rechts = rechts
        return g
    }

    func updateUIGestureRecognizer(_ g: UIPanGestureRecognizer, context: Context) {
        if g.isEnabled != aktiv { g.isEnabled = aktiv }
        context.coordinator.rechts = rechts
    }

    func handleUIGestureRecognizerAction(_ g: UIPanGestureRecognizer, context: Context) {
        let x = g.translation(in: g.view).x
        switch g.state {
        case .changed: aenderung(x)
        case .ended: ende(x, g.velocity(in: g.view).x)
        case .cancelled, .failed: ende(0, 0)
        default: break
        }
    }

    final class Koordinator: NSObject, UIGestureRecognizerDelegate {
        var rechts = false
        func gestureRecognizerShouldBegin(_ g: UIGestureRecognizer) -> Bool {
            guard let p = g as? UIPanGestureRecognizer, let v = p.view else { return false }
            let t = p.velocity(in: v)
            return (t.x < 0 || (rechts && t.x > 0)) && abs(t.x) > abs(t.y) * 1.3
        }
    }
}
