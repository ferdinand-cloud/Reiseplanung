import Foundation
import CoreLocation

/// Eigener Standort nur bei offener App („Beim Verwenden der App“, kein Hintergrund-Standort).
/// Apple 5.1.5: erst fragen, wenn die Person „Standort teilen“ einschaltet – nie beim Start.
/// Genauigkeit 100 m reicht (gesendet wird bei > 300 m Bewegung) und schont den Akku.
/// Swift 6: Der Manager liefert seine Meldungen auf dem Haupt-Thread, weil er dort erzeugt wird → `nonisolated` + `assumeIsolated`.
@MainActor
final class StandortQuelle: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private(set) var letzter: CLLocation?
    var neu: ((CLLocation) -> Void)?
    var erlaubnisGeaendert: (() -> Void)?
    private var laeuft = false

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 100
        manager.pausesLocationUpdatesAutomatically = true
        manager.activityType = .other
    }

    var erlaubnis: CLAuthorizationStatus { manager.authorizationStatus }
    var erlaubt: Bool { erlaubnis == .authorizedWhenInUse || erlaubnis == .authorizedAlways }
    var abgelehnt: Bool { erlaubnis == .denied || erlaubnis == .restricted }
    /// Person hat nur den ungefähren Standort erlaubt → höchstens „Stadt“ senden
    var nurUngefaehr: Bool { manager.accuracyAuthorization == .reducedAccuracy }

    /// Erlaubnis erfragen (zeigt den Systemdialog nur, solange noch nicht entschieden)
    func fragen() {
        if erlaubnis == .notDetermined { manager.requestWhenInUseAuthorization() }
    }

    /// Navigation: genaue Ortung mit kleinem Abstandsfilter (sonst 100 m, akkuschonend)
    func genau(_ an: Bool) {
        manager.desiredAccuracy = an ? kCLLocationAccuracyBestForNavigation : kCLLocationAccuracyHundredMeters
        manager.distanceFilter = an ? 4 : 100
        manager.activityType = an ? .otherNavigation : .other
        manager.pausesLocationUpdatesAutomatically = !an
    }

    func starten() {
        guard erlaubt, !laeuft else { return }
        laeuft = true
        manager.startUpdatingLocation()
    }

    func stoppen() {
        guard laeuft else { return }
        laeuft = false
        manager.stopUpdatingLocation()
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        MainActor.assumeIsolated {
            // ungenaue Werte (> 3 km) und alte Zwischenstände (> 2 Min.) überspringen
            guard l.horizontalAccuracy >= 0, l.horizontalAccuracy < 3000 || nurUngefaehr,
                  abs(l.timestamp.timeIntervalSinceNow) < 120 else { return }
            letzter = l
            neu?(l)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        MainActor.assumeIsolated {
            if !erlaubt { stoppen() }
            erlaubnisGeaendert?()
        }
    }
}
