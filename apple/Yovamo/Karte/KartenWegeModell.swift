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

    /// Netzstand beim letzten Laden: Wege, die ohne Netz scheiterten, werden neu versucht, sobald es wieder da ist
    @ObservationIgnored private var warOnline = true
    private func netzPruefen() {
        let an = Netz.shared.online
        if an && !warOnline { fehlgeschlagen = []; beobachterOhne = [] }
        warOnline = an
    }

    func laden(_ wege: [KartenWeg]) {
        laufend?.cancel()
        netzPruefen()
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

    /// Bisheriger Weg für Beobachter (Kern `BeobachterEtappe`, Web obsWayDraw 16.12.2026): je Etappe ein echter Weg,
    /// zu Fuß oder Straße; ohne Ergebnis bleibt die Etappe leer – nie eine Luftlinie (außer unter 40 m).
    private(set) var beobachterLinien: [String: [CLLocationCoordinate2D]] = [:]
    @ObservationIgnored private var beobachterLauf: Task<Void, Never>?
    @ObservationIgnored private var beobachterOhne: Set<String> = []

    func beobachterLaden(_ etappen: [BeobachterEtappe]) {
        beobachterLauf?.cancel()
        netzPruefen()
        let ids = Set(etappen.map(\.id))
        beobachterLinien = beobachterLinien.filter { ids.contains($0.key) }
        for e in etappen where e.direkt {
            beobachterLinien[e.id] = [e.von, e.nach].map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
        }
        let offen = etappen.filter { !$0.direkt && beobachterLinien[$0.id] == nil && !beobachterOhne.contains($0.id) }
        guard !offen.isEmpty else { return }
        beobachterLauf = Task { [weak self] in
            for e in offen {
                guard !Task.isCancelled else { return }
                let g = await NavigationModell.shared.wegHolen(e.zuFuss ? .zuFuss : .auto, punkte: [e.von, e.nach], meiden: "")
                guard let self else { return }
                if let g, g.punkte.count > 2 || !e.zuFuss {
                    self.beobachterLinien[e.id] = g.punkte.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
                } else { self.beobachterOhne.insert(e.id) }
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
