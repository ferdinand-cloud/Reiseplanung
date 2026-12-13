import SwiftUI
import MapKit
import YovamoKern

/// Echte Wege zwischen den Stopps eines Tages (Apple MKDirections), keine Luftlinien.
/// Zu Fuß und Rad als Fußweg (Apple hat keine Radrouten in MKDirections), Auto als Autoweg;
/// ÖPNV-Wege zeichnet die gewählte Verbindung (Verbindungen.swift), Fähren bleiben ohne Linie.
@Observable
final class KartenWegeModell {
    private(set) var linien: [String: [CLLocationCoordinate2D]] = [:]
    @ObservationIgnored private var speicher: [String: [CLLocationCoordinate2D]] = [:]
    @ObservationIgnored private var laufend: Task<Void, Never>?

    func laden(_ wege: [KartenWeg]) {
        laufend?.cancel()
        linien = wege.reduce(into: [:]) { r, w in if let l = speicher[w.id] { r[w.id] = l } }
        let offen = wege.filter { speicher[$0.id] == nil && Self.typ($0.art) != nil }
        guard !offen.isEmpty else { return }
        laufend = Task { [weak self] in
            for w in offen {
                guard !Task.isCancelled, let self else { return }
                if let l = await Self.weg(w) {
                    self.speicher[w.id] = l
                    self.linien[w.id] = l
                }
            }
        }
    }

    nonisolated static func typ(_ a: Wegart) -> MKDirectionsTransportType? {
        switch a {
        case .fuss, .rad: return .walking
        case .auto: return .automobile
        case .oepnv, .faehre: return nil
        }
    }

    private static func weg(_ w: KartenWeg) async -> [CLLocationCoordinate2D]? {
        guard let typ = typ(w.art), let la = w.von.breite, let lo = w.von.laenge,
              let lb = w.nach.breite, let lob = w.nach.laenge else { return nil }
        let anfrage = MKDirections.Request()
        anfrage.source = MKMapItem(location: CLLocation(latitude: la, longitude: lo), address: nil)
        anfrage.destination = MKMapItem(location: CLLocation(latitude: lb, longitude: lob), address: nil)
        anfrage.transportType = typ
        guard let route = try? await MKDirections(request: anfrage).calculate().routes.first else { return nil }
        let p = route.polyline
        var punkte = [CLLocationCoordinate2D](repeating: kCLLocationCoordinate2DInvalid, count: p.pointCount)
        p.getCoordinates(&punkte, range: NSRange(location: 0, length: p.pointCount))
        return punkte
    }
}

/// Zeichnet die Wege eines Tages in der Tagesfarbe (zu Fuß gestrichelt).
struct KartenWegeAufKarte: MapContent {
    let wege: [KartenWeg]
    let linien: [String: [CLLocationCoordinate2D]]
    let farbe: Color

    var body: some MapContent {
        ForEach(wege) { w in
            if let l = linien[w.id] {
                if w.art == .auto {
                    MapPolyline(coordinates: l)
                        .stroke(farbe, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                } else {
                    MapPolyline(coordinates: l)
                        .stroke(farbe, style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round, dash: [2, 6]))
                }
            }
        }
    }
}
