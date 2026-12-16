import SwiftUI
import MapKit
import YovamoKern

/// Echte Wege zwischen den Stopps eines Tages, keine Luftlinien. Quelle wie die Navigation und die Web-App (legRoute):
/// Valhalla (FOSSGIS), sonst OSRM, nacheinander über `NavigationModell.wegHolen` – KEINE Apple-Wege (MKDirections),
/// weil Apples Lizenz deren Daten nur auf einer Apple-Karte erlaubt (DPLA Anhang 6; Karte ist MapLibre).
/// Liefert Linie und echte Dauer (Fehlerprotokoll 14.12.2026: Kompakter Plan zeigte „1.161 min“ Auto aus Luftlinie ÷ 25 km/h).
/// ÖPNV-Wege zeichnet die gewählte Verbindung (Verbindungen.swift), Fähren bleiben ohne Linie.
@Observable
final class KartenWegeModell {
    private(set) var linien: [String: [CLLocationCoordinate2D]] = [:]
    /// echte Fahrzeit je Weg-ID in Sekunden
    private(set) var sekunden: [String: Double] = [:]
    /// kein Weg gefunden → Schätzung zeigen
    private(set) var fehlgeschlagen: Set<String> = []
    @ObservationIgnored private var speicher: [String: Navigation.Weg] = [:]
    @ObservationIgnored private var laufend: Task<Void, Never>?

    func laden(_ wege: [KartenWeg]) {
        laufend?.cancel()
        linien = [:]
        for w in wege { if let g = speicher[w.id] { uebernehmen(w.id, g) } }
        let offen = wege.filter { speicher[$0.id] == nil && !fehlgeschlagen.contains($0.id) && Self.art($0.art) != nil }
        guard !offen.isEmpty else { return }
        laufend = Task { [weak self] in
            for w in offen {
                guard !Task.isCancelled, let a = Self.art(w.art), let la = w.von.breite, let lo = w.von.laenge,
                      let lb = w.nach.breite, let lob = w.nach.laenge else { continue }
                let g = await NavigationModell.shared.wegHolen(a, punkte: [Lage(breite: la, laenge: lo)] + w.wegpunkte + [Lage(breite: lb, laenge: lob)], meiden: w.meiden)
                guard let self else { return }
                if let g { self.speicher[w.id] = g; self.uebernehmen(w.id, g) } else { self.fehlgeschlagen.insert(w.id) }
            }
        }
    }

    private func uebernehmen(_ id: String, _ g: Navigation.Weg) {
        linien[id] = g.punkte.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
        sekunden[id] = g.sekunden
    }

    nonisolated static func art(_ a: Wegart) -> Navigation.Art? {
        switch a {
        case .fuss: return .zuFuss
        case .rad: return .rad
        case .auto: return .auto
        case .oepnv, .faehre: return nil
        }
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
