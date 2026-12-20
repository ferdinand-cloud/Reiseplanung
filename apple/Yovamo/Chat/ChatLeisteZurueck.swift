import SwiftUI
import UIKit

/// Leiste unten schon beim Zurück einblenden, nicht erst danach (Ferdinand 19.12.2026: „Wenn man aus einem Chat rausgeht
/// erscheint die Navigationsbar zu spät“).
/// Ursache: `.toolbar(.hidden, for: .tabBar)` (`ohneLeiste`) gibt die Leiste erst frei, wenn der Zurück-Übergang ganz
/// fertig ist – die Übersicht steht dann kurz ohne Leiste da, dann springt sie herein. UIKit macht es mit
/// `hidesBottomBarWhenPushed` richtig (Leiste fährt mit dem Übergang). Hier dasselbe von Hand: Beginnt der Weg zurück zur
/// ersten Seite des Stapels (Übersicht mit Leiste), blendet `setTabBarHidden(false, animated:)` die Leiste sofort mit ein;
/// bricht ein Zurückwischen ab, wird sie wieder versteckt.
///
/// Beim ÖFFNEN dasselbe umgekehrt (Ferdinand 19.12.2026, iPhone Pro Max mit neuester Version: „die Navigationsbar unten
/// ist am Anfang noch da, das Chatfenster zu weit oben, dann verschwindet sie ruckartig und der Chat rutscht nach unten“):
/// `.toolbar(.hidden, for: .tabBar)` greift dort erst nach dem Übergang – der Chat wird mit der Leiste darunter ausgelegt
/// (sicherer Bereich unten zu groß, Eingabe zu hoch) und springt danach. Apple empfiehlt für das Ausblenden
/// `UITabBarController.setTabBarHidden(_:animated:)` statt `hidesBottomBarWhenPushed`/`tabBar.isHidden` (Apple-Forum 789148,
/// Antwort Apple-Ingenieur). Darum blendet die Seite die Leiste selbst aus, sobald sie auf den Stapel kommt – mit dem
/// Übergang zusammen; bricht er ab (Zurückwischen während des Öffnens), kommt sie wieder.
struct LeisteBeimZurueck: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> Halter { Halter() }
    func updateUIViewController(_ vc: Halter, context: Context) {}

    final class Halter: UIViewController {
        override func didMove(toParent parent: UIViewController?) {
            super.didMove(toParent: parent)
            if parent != nil { leisteBeimOeffnen() }
        }

        override func viewWillAppear(_ animated: Bool) {
            super.viewWillAppear(animated)
            leisteBeimOeffnen()
        }

        /// Leiste weg, sobald diese Seite oben auf dem Stapel liegt (nicht die erste Seite) – schon zu Beginn des Übergangs
        private func leisteBeimOeffnen() {
            guard let nav = navigationController, let tab = tabBarController, !tab.isTabBarHidden,
                  let seite = nav.topViewController, seite !== nav.viewControllers.first, istTeil(von: seite) else { return }
            guard let k = nav.transitionCoordinator else {
                tab.setTabBarHidden(true, animated: false)   // ohne Bewegung (z. B. letzter Chat beim Start wiederhergestellt)
                return
            }
            // nur beim Hereinschieben DIESER Seite – nicht beim abgebrochenen Zurückwischen (dort ruft UIKit viewWillAppear
            // erneut auf, Ziel ist dann die Übersicht; das Verstecken erledigt viewWillDisappear-Abbruch ohne Bewegung)
            guard k.viewController(forKey: .to) === seite, !k.isCancelled else { return }
            // IM Übergang ausblenden (alongside), nicht davor: ein eigener animierter setTabBarHidden vor dem Übergang legte
            // das Zurückwischen lahm (viewWillDisappear kam beim Wischen nicht mehr, Mac-Prüfer 19.12.2026, FALLEN 3)
            k.animate(alongsideTransition: { _ in tab.setTabBarHidden(true, animated: false) }) { c in
                if c.isCancelled { tab.setTabBarHidden(false, animated: false) }
            }
        }

        private func istTeil(von vc: UIViewController) -> Bool {
            var p: UIViewController? = self
            while let x = p { if x === vc { return true }; p = x.parent }
            return false
        }

        override func viewWillDisappear(_ animated: Bool) {
            super.viewWillDisappear(animated)
            guard let nav = navigationController, let tab = tabBarController,
                  let k = nav.transitionCoordinator else { return }
            // nur zurück zur ersten Seite (dort gehört die Leiste hin), nicht beim Öffnen von Chat-Info, Profil, Vollbild
            guard let ziel = k.viewController(forKey: .to), ziel === nav.viewControllers.first else { return }
            LeisteGroesse.shared.gross()   // Leiste kommt immer in voller Größe zurück (Ferdinand 20.12.2026)
            tab.setTabBarHidden(false, animated: true)
            k.animate(alongsideTransition: nil) { c in
                if c.isCancelled { tab.setTabBarHidden(true, animated: false) }
            }
        }
    }
}

extension View {
    /// Für Seiten mit `ohneLeiste()`, von denen es direkt zur Übersicht mit Leiste zurückgeht: Leiste fährt beim Öffnen
    /// gleich mit weg und beim Zurück gleich mit herein
    func leisteBeimZurueck() -> some View {
        background(LeisteBeimZurueck().frame(width: 0, height: 0).accessibilityHidden(true))
    }
}
