import SwiftUI
import UIKit

/// Leiste unten schon beim Zurück einblenden, nicht erst danach (Ferdinand 19.12.2026: „Wenn man aus einem Chat rausgeht
/// erscheint die Navigationsbar zu spät“).
/// Ursache: `.toolbar(.hidden, for: .tabBar)` (`ohneLeiste`) gibt die Leiste erst frei, wenn der Zurück-Übergang ganz
/// fertig ist – die Übersicht steht dann kurz ohne Leiste da, dann springt sie herein. UIKit macht es mit
/// `hidesBottomBarWhenPushed` richtig (Leiste fährt mit dem Übergang). Hier dasselbe von Hand: Beginnt der Weg zurück zur
/// ersten Seite des Stapels (Übersicht mit Leiste), blendet `setTabBarHidden(false, animated:)` die Leiste sofort mit ein;
/// bricht ein Zurückwischen ab, wird sie wieder versteckt.
struct LeisteBeimZurueck: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Halter { Halter() }
    func updateUIViewController(_ vc: Halter, context: Context) {}

    final class Halter: UIViewController {
        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let nav = navigationController, let tab = tabBarController,
                  let k = nav.transitionCoordinator else { return }
            // nur zurück zur ersten Seite (dort gehört die Leiste hin), nicht beim Öffnen von Chat-Info, Profil, Vollbild
            guard let ziel = k.viewController(forKey: .to), ziel === nav.viewControllers.first else { return }
            tab.setTabBarHidden(false, animated: true)
            k.animate(alongsideTransition: nil) { c in
                if c.isCancelled { tab.setTabBarHidden(true, animated: false) }
            }
        }
    }
}

extension View {
    /// Für Seiten mit `ohneLeiste()`, von denen es direkt zur Übersicht mit Leiste zurückgeht
    func leisteBeimZurueck() -> some View {
        background(LeisteBeimZurueck().frame(width: 0, height: 0).accessibilityHidden(true))
    }
}
