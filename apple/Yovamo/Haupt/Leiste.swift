import SwiftUI
import UIKit

/// Leiste unten = Apples TabView (Ferdinand 13.12.2026 16:31: „wir bleiben bei 5 wie von Apple“).
/// Diese Hilfen bleiben, damit die Bereiche nicht von der Umsetzung abhängen:
extension View {
    /// Blendet die Leiste aus, solange diese Ansicht zu sehen ist (z. B. Chat-Gespräch).
    /// In einem Bereich von unten (`.bereich()`) wirkt das nicht: SwiftUI reicht `.toolbar(.hidden, for: .tabBar)` aus dem
    /// Blatt an die Leiste darunter weiter – sie verschwand hinter dem Tagesplan über der Karte und kam nach dem Schließen
    /// erst nach ~0,35 s ruckartig zurück (Ferdinand 19.12.2026, docs/FALLEN.md 2).
    func ohneLeiste() -> some View { modifier(OhneLeiste()) }

    /// Scrollen macht die Leiste etwas kleiner – erledigt `LeisteGroesse` für alle Seiten selbst (kein Aufruf nötig).
    func leisteScrollen() -> some View { self }
}

private struct OhneLeiste: ViewModifier {
    @Environment(\.imBlatt) private var imBlatt
    func body(content: Content) -> some View {
        content.toolbar(imBlatt ? .automatic : .hidden, for: .tabBar)
    }
}

/// Leiste beim Scrollen wie in der Web-App (Ferdinand 14.12.2026, „wie Instagram“, nicht als kleiner Punkt):
/// Scrollen nach unten macht die ganze Leiste etwas kleiner (Web `.tabbar{transform:scale(.8)}`, Unterkante bleibt),
/// alle Symbole bleiben sichtbar und antippbar; nach oben bzw. oben angekommen wieder volle Größe.
/// Apples `tabBarMinimizeBehavior(.onScrollDown)` schrumpft dagegen zu einem Kreis – darum `.never` + eigener Schalter.
/// Erkennung über eine Wisch-Erkennung am Fenster, die nur mitliest (nichts abfängt): zählt nur, wenn der Finger in
/// einer senkrecht scrollbaren Liste liegt und nichts darüber geöffnet ist (Blätter, Bereiche von unten: Web „nicht in Fenstern“).
@MainActor
final class LeisteGroesse: NSObject, UIGestureRecognizerDelegate {
    static let shared = LeisteGroesse()
    static let massstab: CGFloat = 0.8

    private(set) var klein = false
    private weak var fenster: UIWindow?
    private weak var liste: UIScrollView?
    private var bezugY: CGFloat = 0

    /// einmal nach dem Start (Fenster muss da sein)
    func einrichten() {
        guard fenster == nil, let w = Self.hauptfenster() else { return }
        let g = UIPanGestureRecognizer(target: self, action: #selector(gezogen(_:)))
        g.cancelsTouchesInView = false
        g.delaysTouchesBegan = false
        g.delaysTouchesEnded = false
        g.delegate = self
        w.addGestureRecognizer(g)
        fenster = w
    }

    /// volle Größe, z. B. beim Reiterwechsel
    func gross() { setzen(false) }

    nonisolated func gestureRecognizer(_ g: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith o: UIGestureRecognizer) -> Bool { true }

    @objc private func gezogen(_ g: UIPanGestureRecognizer) {
        switch g.state {
        case .began:
            liste = nil
            bezugY = 0
            guard let w = fenster, w.rootViewController?.presentedViewController == nil, !Self.versteckt(in: w),
                  let v = w.hitTest(g.location(in: w), with: nil) else { return }
            var s: UIView? = v
            while let x = s {
                // nur ganze Seiten (Listen fast so breit wie das Fenster), keine Fenster in der Seite: Tagesleiste (40 pt) und
                // kompakter Plan (300 pt) auf der Karte ließen die Leiste beim Rollen klein werden (Ferdinand 20.12.2026,
                // Web BEWEGUNG 6 Nr. 7). Ein schmales Fenster bricht die Suche ab, statt die Seite dahinter zu nehmen.
                if let sv = x as? UIScrollView, sv.contentSize.height > sv.bounds.height + 1 {
                    if Self.ganzeSeite(sv, in: w) { liste = sv }
                    break
                }
                s = x.superview
            }
        case .changed:
            // Leiste ausgeblendet (Chat-Gespräch, Planer …): Scrollen dort darf sie nicht verkleinern – sonst kam sie nach dem
            // Zurück klein wieder (Ferdinand 20.12.2026, FALLEN 3)
            guard let sv = liste, let w = fenster, !Self.versteckt(in: w) else { return }
            let y = g.translation(in: fenster).y
            let d = y - bezugY
            // Finger nach oben = Inhalt nach unten → klein; Finger nach unten → groß (je 12 pt, Richtungswechsel setzt neu an)
            if d < -12 { if !klein { setzen(true) }; bezugY = y }
            else if d > 12 { if klein { setzen(false) }; bezugY = y }
            if sv.contentOffset.y <= -sv.adjustedContentInset.top + 1, klein { setzen(false) }
        default:
            if let sv = liste, sv.contentOffset.y <= -sv.adjustedContentInset.top + 1, klein { setzen(false) }
        }
    }

    private func setzen(_ k: Bool) {
        klein = k
        guard let bar = Self.leiste(in: fenster?.rootViewController) else { return }
        bar.accessibilityValue = k ? "klein" : "gross"   // für Oberflächentests (ChatAblaufTests.testChatScrollenLaesstLeisteGross)
        // NIE `bar.transform`: UIKit setzt den Rahmen der Leiste selbst (Drehen, Abzeichen, Reiterwechsel); mit
        // Transform ist `frame` undefiniert → Leiste blieb schmaler und nach links verschoben (Ferdinand 16.12.2026,
        // docs/FALLEN.md). Darum nur die Darstellung der Inhalte skalieren (`sublayerTransform`), Rahmen bleibt unberührt.
        if !CGAffineTransformIsIdentity(bar.transform) { bar.transform = .identity }
        let s = Self.massstab, h = bar.bounds.height
        // um die Unterkante schrumpfen (Web transform-origin unten)
        let ziel = k ? CATransform3DScale(CATransform3DMakeTranslation(0, h * (1 - s) / 2, 0), s, s, 1) : CATransform3DIdentity
        let schicht = bar.layer
        let a = CASpringAnimation(keyPath: "sublayerTransform")
        a.fromValue = NSValue(caTransform3D: schicht.presentation()?.sublayerTransform ?? schicht.sublayerTransform)
        a.toValue = NSValue(caTransform3D: ziel)
        a.damping = 24
        a.stiffness = 320
        a.duration = a.settlingDuration
        schicht.sublayerTransform = ziel
        schicht.add(a, forKey: "yv-klein")
    }

    /// Scrollbereich so breit wie die Seite (mindestens 85 % des Fensters), nicht ein Fenster in der Seite
    static func ganzeSeite(_ sv: UIScrollView, in w: UIWindow) -> Bool {
        sv.convert(sv.bounds, to: w).width >= w.bounds.width * 0.85
    }

    private static func hauptfenster() -> UIWindow? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .flatMap(\.windows).first { $0.isKeyWindow } ??
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows).first
    }

    /// Leiste gerade ausgeblendet (`ohneLeiste()`/`setTabBarHidden`)
    private static func versteckt(in w: UIWindow) -> Bool {
        guard let t = tabController(in: w.rootViewController) else { return true }
        return t.isTabBarHidden || t.tabBar.isHidden || t.tabBar.alpha < 0.01
    }

    private static func tabController(in vc: UIViewController?) -> UITabBarController? {
        guard let vc else { return nil }
        if let t = vc as? UITabBarController { return t }
        for c in vc.children { if let t = tabController(in: c) { return t } }
        return nil
    }

    private static func leiste(in vc: UIViewController?) -> UITabBar? {
        guard let vc else { return nil }
        if let t = vc as? UITabBarController { return t.tabBar }
        for c in vc.children { if let b = leiste(in: c) { return b } }
        return nil
    }
}
