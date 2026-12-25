import SwiftUI
import UIKit
import YovamoKern

/// Lage des Verlaufs für den Tastatur-Anker: sichtbare Höhe (Fläche minus Ränder oben/unten) und Abstand bis zum Ende
struct VerlaufUnten: Equatable {
    var sichtbar: CGFloat
    var rest: CGFloat
}

/// Tastatur auf im Chat: Verlauf fährt mit, die neueste Nachricht bleibt über der Eingabe (Ferdinand 25.12.2026,
/// Regel in Kern `ChatTastaturAnker`). Wirkt direkt auf die UIScrollView hinter dem Verlauf (wie „Nach unten“,
/// `NachUntenGleiter`) mit Dauer und Kurve der Tastatur, damit Verlauf und Tastatur in EINER Bewegung hochfahren
/// (BEWEGUNG.md Block 5 Nr. 2). Klasse statt Zustandswert: kein Neuzeichnen je Scrollschritt.
///
/// Nachgestellt auf GitHub (iOS-26-Simulator, Lauf 51725287345): langer Verlauf, Tastatur auf → 548/549 hinter Feld und
/// Tastatur, „Nach unten“ erscheint; auf dem Mac (iOS 27) hielt iOS das Ende selbst. Je nach iOS-Version wird die sichtbare
/// Fläche über den unteren Rand ODER über die Größe der Fläche kleiner – darum zählt hier nur die sichtbare Höhe. Zusätzlich
/// prüft der Folger nach dem Ende der Tastaturbewegung noch einmal (`keyboardDidShow`): stand der Verlauf vorher unten und
/// steht jetzt nicht mehr dort (SwiftUI kann eine eigene Stelle nachträglich setzen), einmal kurz ans Ende.
@MainActor
final class TastaturFolger {
    private weak var sv: UIScrollView?
    private var aktiv = true
    /// Abstand zum Ende, zuletzt gemessen, als sich die sichtbare Höhe NICHT geändert hat (also vor der Tastatur)
    private var restRuhig: CGFloat = 0
    /// beim Öffnen der Tastatur unten gewesen → nach der Bewegung sicher ans Ende
    private var unten: Date?

    init() {
        TastaturTakt.shared.beimOeffnen.append { [weak self] in self?.tastaturKommt() }
        TastaturTakt.shared.nachOeffnen.append { [weak self] in self?.tastaturDa() }
    }

    /// Geometrie des Verlaufs hat sich geändert (onScrollGeometryChange)
    func geaendert(_ alt: VerlaufUnten, _ neu: VerlaufUnten, sv: UIScrollView?, aktiv: Bool) {
        self.sv = sv
        self.aktiv = aktiv
        let kleiner = alt.sichtbar - neu.sichtbar
        if abs(kleiner) < 0.5 { restRuhig = neu.rest; return }
        guard aktiv, let sv, !sv.isTracking, kleiner > 0, alt.sichtbar > 0 else { return }
        guard let z = ChatTastaturAnker.ziel(y: sv.contentOffset.y, ende: NachUntenGleiter.ende(sv),
                                             restVorher: alt.rest, zuwachs: kleiner) else { return }
        gleiten(sv, nach: z, dauer: TastaturTakt.shared.dauer)
    }

    private func tastaturKommt() {
        unten = aktiv && restRuhig <= ChatTastaturAnker.nahAmEnde ? Date() : nil
    }

    private func tastaturDa() {
        guard let t = unten, Date().timeIntervalSince(t) < 2, aktiv, let sv, !sv.isTracking else { return }
        unten = nil
        let ende = NachUntenGleiter.ende(sv)
        if ende - sv.contentOffset.y > 2 { gleiten(sv, nach: ende, dauer: 0.2) }
    }

    private func gleiten(_ sv: UIScrollView, nach z: CGFloat, dauer: Double) {
        sv.stopScrollingAndZooming()
        UIView.animate(withDuration: dauer, delay: 0,
                       options: [UIView.AnimationOptions(rawValue: TastaturTakt.shared.kurve << 16), .beginFromCurrentState, .allowUserInteraction]) {
            sv.contentOffset.y = z
        }
    }
}

/// Tastatur-Meldungen von iOS für die ganze App: Dauer/Kurve (meist 0,25 s, Kurve 7 = Tastaturkurve) und Rückrufe
/// beim Öffnen (`keyboardWillShow`) und nach dem Öffnen (`keyboardDidShow`).
@MainActor
final class TastaturTakt {
    static let shared = TastaturTakt()
    private(set) var dauer: Double = 0.25
    private(set) var kurve: UInt = 7
    var beimOeffnen: [() -> Void] = []
    var nachOeffnen: [() -> Void] = []
    private var beobachter: [NSObjectProtocol] = []

    private init() {
        let nc = NotificationCenter.default
        beobachter.append(nc.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { [weak self] n in
            let d = (n.userInfo?[UIResponder.keyboardAnimationDurationUserInfoKey] as? NSNumber)?.doubleValue
            let k = (n.userInfo?[UIResponder.keyboardAnimationCurveUserInfoKey] as? NSNumber)?.uintValue
            MainActor.assumeIsolated {
                if let d, d > 0 { self?.dauer = d }
                if let k { self?.kurve = k }
                self?.beimOeffnen.forEach { $0() }
            }
        })
        beobachter.append(nc.addObserver(forName: UIResponder.keyboardDidShowNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.nachOeffnen.forEach { $0() } }
        })
    }
}
