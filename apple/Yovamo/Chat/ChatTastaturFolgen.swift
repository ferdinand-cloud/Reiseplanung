import SwiftUI
import UIKit
import YovamoKern

/// Lage des Verlaufs für den Tastatur-Anker: unterer Rand (Eingabeleiste + Tastatur) und Abstand bis zum Ende
struct VerlaufUnten: Equatable {
    var rand: CGFloat
    var rest: CGFloat
}

/// Tastatur auf im Chat: Verlauf fährt mit, die neueste Nachricht bleibt über der Eingabe (Ferdinand 25.12.2026,
/// Regel und Ursache in Kern `ChatTastaturAnker`). Wirkt direkt auf die UIScrollView hinter dem Verlauf (wie „Nach unten“,
/// `NachUntenGleiter`) und mit Dauer und Kurve der Tastatur selbst (aus der iOS-Meldung), damit Verlauf und Tastatur in
/// EINER Bewegung hochfahren (BEWEGUNG.md Block 5 Nr. 2). Klasse statt Zustandswert: kein Neuzeichnen je Scrollschritt.
@MainActor
final class TastaturFolger {
    /// Tastatur-Meldungen schon ab dem Öffnen des Chats mitlesen
    init() { _ = TastaturTakt.shared }

    /// Unterer Rand hat sich geändert (onScrollGeometryChange): ist er um eine Tastatur gewachsen, Verlauf mitnehmen
    func geaendert(_ alt: VerlaufUnten, _ neu: VerlaufUnten, sv: UIScrollView?, aktiv: Bool) {
        guard aktiv, let sv, !sv.isTracking else { return }
        let zuwachs = neu.rand - alt.rand
        guard zuwachs > 0, alt.rand > 0 else { return }   // erstes Anlegen der Leiste ist keine Tastatur
        let ende = NachUntenGleiter.ende(sv)
        guard let z = ChatTastaturAnker.ziel(y: sv.contentOffset.y, ende: ende, restVorher: alt.rest, zuwachs: zuwachs) else { return }
        sv.stopScrollingAndZooming()
        let takt = TastaturTakt.shared
        UIView.animate(withDuration: takt.dauer, delay: 0,
                       options: [UIView.AnimationOptions(rawValue: takt.kurve << 16), .beginFromCurrentState, .allowUserInteraction]) {
            sv.contentOffset.y = z
        }
    }
}

/// Dauer und Kurve der letzten Tastatur-Meldung von iOS (meist 0,25 s, Kurve 7 = Tastaturkurve). Einmal für die ganze App,
/// beobachtet ab dem ersten Chat (die Meldung kommt vor dem Zuwachs des Rands).
@MainActor
final class TastaturTakt {
    static let shared = TastaturTakt()
    private(set) var dauer: Double = 0.25
    private(set) var kurve: UInt = 7
    private var beobachter: NSObjectProtocol?

    private init() {
        beobachter = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillChangeFrameNotification,
                                                            object: nil, queue: .main) { [weak self] n in
            let d = (n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue
            let k = (n.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.uintValue
            MainActor.assumeIsolated {
                if let d, d > 0 { self?.dauer = d }
                if let k { self?.kurve = k }
            }
        }
    }
}
