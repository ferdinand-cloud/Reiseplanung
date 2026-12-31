import Foundation
import Observation
import UIKit
import SwiftUI
import MapKit
import MapLibre
import YovamoKern

/// Leihräder am Reiseziel (Kartenmenü ÖPNV ⌄ › Leihrad, Web „Bike Share“, standardmäßig aus):
/// System am Ziel einmal je Woche suchen (Kern `Leihrad`), Stationen im Gerät merken, Live-Stand höchstens jede Minute.
@MainActor
@Observable
final class LeihradModell {
    static let shared = LeihradModell()
    private(set) var stand: Leihrad.Stand?
    private(set) var statusZeit: Date?
    private(set) var fehler: String?
    private(set) var sucht = false
    @ObservationIgnored private var fuer: String?
    @ObservationIgnored private var holtStatus = false
    /// Ziel (für frei abgestellte Räder rund ums Ziel)
    @ObservationIgnored private var mitte: (Double, Double)?

    var systemName: String { stand?.systeme.count == 1 ? stand?.systeme.first?.name ?? "Leihrad" : "Leihrad" }

    func laden(schluessel: String, name: String, la: Double, lo: Double) {
        if fuer == schluessel {
            if let s = statusZeit, Date().timeIntervalSince(s) < 60 { return }
            statusLaden()
            return
        }
        fuer = schluessel
        sucht = false   // die Suche des vorigen Orts meldet sich nicht mehr ab
        mitte = (la, lo)
        stand = nil
        statusZeit = nil
        fehler = nil
        if let s = Self.gespeichert(schluessel), Date().timeIntervalSince1970 * 1000 - s.zeit < (s.systeme.isEmpty ? 14 : 7) * 864e5 {
            stand = s
            statusLaden()
            return
        }
        sucht = true
        Task {
            let s = await Self.suchen(name: name, la: la, lo: lo)
            guard fuer == schluessel else { return }
            sucht = false
            guard let s else { fehler = "Leihrad-Daten gerade nicht erreichbar"; fuer = nil; return }
            stand = s
            Self.speichern(s, schluessel)
            statusLaden()
        }
    }

    /// Verfügbarkeit aller Systeme neu holen (Web cbLoad, „Aktualisieren“)
    func statusLaden() {
        guard let s = stand, !s.systeme.isEmpty, !holtStatus else { return }
        holtStatus = true
        let mitte = mitte
        Task {
            var st = s.stationen
            var fehlt = 0, auftraege = 0
            for (i, sy) in s.systeme.enumerated() {
                if !sy.status.isEmpty {
                    auftraege += 1
                    if let u = URL(string: sy.status), let j = await Self.json(u) { Leihrad.statusAnwenden(j, system: i, auf: &st) } else { fehlt += 1 }
                }
                // frei abgestellte Räder (Web cbFree)
                if let ff = sy.frei, !ff.isEmpty, let m = mitte {
                    auftraege += 1
                    if let u = URL(string: ff), let j = await Self.json(u) {
                        Leihrad.freieErsetzen(Leihrad.freieRaeder(j, system: i, sys: sy, la: m.0, lo: m.1, radius: 10_000), system: i, in: &st)
                    } else { fehlt += 1 }
                }
            }
            holtStatus = false
            // inzwischen anderer Ort: dessen Abfrage wurde oben abgewiesen, jetzt nachholen
            guard stand?.zeit == s.zeit else { statusLaden(); return }
            if fehlt == auftraege {
                fehler = "\(systemName)-Daten gerade nicht erreichbar"
                return
            }
            stand = Leihrad.Stand(zeit: s.zeit, systeme: s.systeme, stationen: st)
            statusZeit = Date()
            fehler = nil
        }
    }

    // MARK: Laden

    nonisolated private static func json(_ u: URL) async -> JSONWert? {
        var r = URLRequest(url: u, timeoutInterval: 20)
        r.cachePolicy = .reloadIgnoringLocalCacheData
        guard let antwort = try? await URLSession.shared.data(for: r), (antwort.1 as? HTTPURLResponse)?.statusCode == 200,
              let t = String(data: antwort.0, encoding: .utf8) else { return nil }
        return try? JSONWert(jsonText: t)
    }

    /// Katalog (14 Tage im Gerät), Ort des Ziels (Apple-Geocoder, englisch + örtlich), Systeme prüfen
    nonisolated private static func suchen(name: String, la: Double, lo: Double) async -> Leihrad.Stand? {
        guard let katalog = await katalogHolen() else { return nil }
        let ort = CLLocation(latitude: la, longitude: lo)
        var namen = [name], land = "", landNamen: [String] = []
        for sprache in ["en_US", "de_DE"] {
            if let p = try? await CLGeocoder().reverseGeocodeLocation(ort, preferredLocale: Locale(identifier: sprache)).first {
                namen += [p.locality, p.subAdministrativeArea].compactMap { $0 }
                if land.isEmpty { land = p.isoCountryCode ?? "" }
                if let c = p.country { landNamen.append(c) }
            }
        }
        let kand = Leihrad.kandidaten(katalog, platz: .init(namen: namen, land: land, landNamen: landNamen))
        var treffer: [(Leihrad.System, [Leihrad.Station])] = []
        for (i, e) in kand.enumerated() {
            if let t = await pruefen(e, i, la: la, lo: lo) { treffer.append(t) }
        }
        let (sys, st) = Leihrad.zusammen(treffer)
        return Leihrad.Stand(zeit: Date().timeIntervalSince1970 * 1000, systeme: sys, stationen: st)
    }

    nonisolated private static func pruefen(_ e: Leihrad.Eintrag, _ i: Int, la: Double, lo: Double) async -> (Leihrad.System, [Leihrad.Station])? {
        guard let u = URL(string: e.adresse), let g = await json(u) else { return nil }
        let f = Leihrad.feeds(g)
        // Web gbfsProbe: Stationen (Information + Status) und/oder frei abgestellte Räder (nur mit Fahrzeugtypen, sonst wären es auch Roller)
        let si = f["station_information"].flatMap(URL.init), ss = f["station_status"]
        let ff = f["free_bike_status"] ?? f["vehicle_status"]
        var typen: JSONWert?
        if let vt = f["vehicle_types"].flatMap(URL.init) { typen = await json(vt) }
        guard (si != nil && ss != nil) || (ff != nil && typen != nil) else { return nil }
        if typen != nil, !Leihrad.hatRaeder(typen) { return nil }
        var st: [Leihrad.Station] = []
        if let si, let info = await json(si) { st = Leihrad.stationen(info, system: i, la: la, lo: lo, radius: 10_000) }
        let rt = Leihrad.radTypen(typen)
        var sys = Leihrad.System(name: Leihrad.kurzname(e.name), anbieter: e.name, web: e.web, status: st.count >= 3 ? ss ?? "" : "",
                                 frei: ff != nil && !(rt?.alle.isEmpty ?? true) ? ff : nil, radTypen: rt?.alle, eTypen: rt?.e)
        // frei abgestellte Räder: gibt es rund ums Ziel mindestens drei?
        if let a = sys.frei {
            var n = 0
            if let u = URL(string: a), let j = await json(u) {
                n = Leihrad.freieRaeder(j, system: i, sys: sys, la: la, lo: lo, radius: 10_000).count
            }
            if n < 3 { sys.frei = nil }
        }
        guard sys.frei != nil || st.count >= 3 else { return nil }
        return (sys, st.count >= 3 ? st : [])
    }

    nonisolated private static func katalogHolen() async -> [Leihrad.Eintrag]? {
        let datei = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("leihrad-katalog.json")
        let alt = datei.flatMap { try? Data(contentsOf: $0) }.flatMap { try? JSONDecoder().decode(Katalog.self, from: $0) }
        if let alt, Date().timeIntervalSince1970 - alt.zeit < 14 * 86400 { return alt.eintraege }
        guard let u = URL(string: Leihrad.katalog), let antwort = try? await URLSession.shared.data(from: u),
              (antwort.1 as? HTTPURLResponse)?.statusCode == 200, let t = String(data: antwort.0, encoding: .utf8) else { return alt?.eintraege }
        let k = Leihrad.katalogLesen(t)
        guard !k.isEmpty else { return alt?.eintraege }
        if let datei, let d = try? JSONEncoder().encode(Katalog(zeit: Date().timeIntervalSince1970, eintraege: k)) { try? d.write(to: datei) }
        return k
    }

    nonisolated private struct Katalog: Codable {
        let zeit: Double
        let eintraege: [Leihrad.Eintrag]
    }

    private static func datei(_ k: String) -> URL? {
        let sauber = k.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "-" }.joined()
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("leihrad-\(sauber).json")
    }

    private static func gespeichert(_ k: String) -> Leihrad.Stand? {
        guard let u = datei(k), let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(Leihrad.Stand.self, from: d)
    }

    private static func speichern(_ s: Leihrad.Stand, _ k: String) {
        guard let u = datei(k), let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: u)
    }
}

/// Ebene auf der MapLibre-Karte: blaue Punkte (grau ohne Räder/außer Betrieb), Zahl der Räder ab Zoom 15
enum LeihradEbene {
    static let quelle = "yv-leihrad"
    static let punkt = "yv-leihrad-punkt"
    static let zahl = "yv-leihrad-zahl"

    static func abgleichen(_ stil: MLNStyle, stand: Leihrad.Stand?, an: Bool) {
        if stil.source(withIdentifier: quelle) == nil {
            let q = MLNShapeSource(identifier: quelle, shape: nil, options: nil)
            stil.addSource(q)
            let p = MLNCircleStyleLayer(identifier: punkt, source: q)
            p.minimumZoomLevel = 12
            p.circleColor = NSExpression(mglJSONObject: ["case", ["==", ["get", "b"], 0], "#9AA3AD", "#0A6CDB"])
            // frei abgestellte Räder kleiner, ohne Zahl (Web circle-radius je f)
            p.circleRadius = NSExpression(mglJSONObject: ["interpolate", ["linear"], ["zoom"],
                                                          12, ["case", ["==", ["get", "f"], 1], 2, 3],
                                                          15, ["case", ["==", ["get", "f"], 1], 4, 6],
                                                          17, ["case", ["==", ["get", "f"], 1], 5.5, 9]])
            p.circleStrokeColor = NSExpression(forConstantValue: UIColor.white)
            p.circleStrokeWidth = NSExpression(forConstantValue: 1.5)
            let z = MLNSymbolStyleLayer(identifier: zahl, source: q)
            z.minimumZoomLevel = 15
            z.predicate = NSPredicate(format: "b >= 0 AND f == 0")
            z.text = NSExpression(mglJSONObject: ["to-string", ["get", "b"]])
            z.textFontNames = NSExpression(forConstantValue: ["Noto Sans Regular"])
            z.textFontSize = NSExpression(forConstantValue: 10)
            z.textColor = NSExpression(forConstantValue: UIColor.white)
            z.textAllowsOverlap = NSExpression(forConstantValue: true)
            let oben = stil.layers.first { ["yv-orte", "yv-mk-lbl", "yv-mk"].contains($0.identifier) }?.identifier
            for l in [p, z] as [MLNStyleLayer] {
                if let oben, let o = stil.layer(withIdentifier: oben) { stil.insertLayer(l, below: o) } else { stil.addLayer(l) }
            }
        }
        guard let q = stil.source(withIdentifier: quelle) as? MLNShapeSource else { return }
        let fs: [[String: Any]] = (an ? stand?.stationen ?? [] : []).map { s in
            ["type": "Feature", "properties": ["id": s.id, "b": s.bekannt && s.inBetrieb ? s.raeder + s.ebikes : (s.bekannt ? 0 : -1), "f": s.istFrei ? 1 : 0],
             "geometry": ["type": "Point", "coordinates": [s.laenge, s.breite]]]
        }
        if let d = try? JSONSerialization.data(withJSONObject: ["type": "FeatureCollection", "features": fs]),
           let s = try? MLNShape(data: d, encoding: String.Encoding.utf8.rawValue) {
            q.shape = s
        }
    }

    /// Station unter dem Finger
    static func station(_ m: MLNMapView, bei p: CGPoint) -> String? {
        guard m.style?.layer(withIdentifier: punkt) != nil else { return nil }
        let r = CGRect(x: p.x - 14, y: p.y - 14, width: 28, height: 28)
        return m.visibleFeatures(in: r, styleLayerIdentifiers: [punkt]).first?.attribute(forKey: "id") as? String
    }
}

/// Station antippen (Web cbCard): Räder (davon E-Bikes), freie Plätze, Stand, Hinlaufen · So geht’s · Aktualisieren
struct LeihradBlatt: View {
    let id: String
    @State private var modell = LeihradModell.shared

    var body: some View {
        let s = modell.stand?.stationen.first { $0.id == id }
        let sy = s.flatMap { st in modell.stand?.systeme.indices.contains(st.system) == true ? modell.stand?.systeme[st.system] : nil }
        VStack(alignment: .leading, spacing: 14) {
            BereichKopf(titel: s?.name ?? modell.systemName,
                        untertitel: s.map { $0.istFrei ? "\(sy?.name ?? "Leihrad") · frei abgestellt"
                                                     : "\(sy?.name ?? "Leihrad") Station" + ($0.plaetzeGesamt > 0 ? " · \($0.plaetzeGesamt) Plätze" : "") })
            if let s {
                HStack(spacing: 12) {
                    feld(s.bekannt ? "\(s.raeder + s.ebikes)" : "–", "Räder", s.ebikes > 0 ? "davon \(s.ebikes) E-Bike\(s.ebikes == 1 ? "" : "s")" : nil,
                         leer: s.bekannt && s.raeder + s.ebikes == 0)
                    if s.plaetze >= 0 { feld("\(s.plaetze)", "freie Plätze", nil, leer: s.bekannt && s.plaetze == 0) }
                }
                if !s.inBetrieb { Text("Diese Station ist gerade außer Betrieb.").font(.footnote).foregroundStyle(Farbe.loeschen) }
                TimelineView(.periodic(from: .now, by: 30)) { _ in
                    Text(standText + " · Daten: \(sy?.anbieter ?? sy?.name ?? "Leihrad")").font(.footnote).foregroundStyle(Farbe.leise)
                }
                Spacer(minLength: 0)
                HStack(spacing: 10) {
                    if let u = sy.flatMap({ URL(string: $0.web) }), !(sy?.web.isEmpty ?? true) {
                        Link(destination: u) { Label("So geht’s", systemImage: "bicycle") }
                            .buttonStyle(.bordered)
                    }
                    Button { modell.statusLaden() } label: { Label("Aktualisieren", systemImage: "arrow.clockwise") }
                        .buttonStyle(.bordered)
                }
                .font(.subheadline)
                HauptAktion(titel: "Hinlaufen", symbol: "location", aktion: {
                    NavigationModell.shared.vorschau(.init(id: "lr|\(s.id)", name: s.name, lage: Lage(breite: s.breite, laenge: s.laenge)), art: .zuFuss)
                })
            } else {
                Text("Station nicht gefunden.").foregroundStyle(Farbe.leise)
                Spacer(minLength: 0)
            }
        }
        .padding(20)
        .bereich()
    }

    private var standText: String {
        if let f = modell.fehler { return f }
        guard let z = modell.statusZeit else { return "Wird geladen …" }
        let m = Int(Date().timeIntervalSince(z) / 60)
        return "Stand: " + (m < 1 ? "gerade eben" : "vor \(m) Min.")
    }

    private func feld(_ zahl: String, _ text: String, _ klein: String?, leer: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(zahl).font(.system(size: 28, weight: .semibold)).foregroundStyle(leer ? Farbe.loeschen : Farbe.text)
            Text(text).font(.footnote).foregroundStyle(Farbe.leise)
            if let klein { Text(klein).font(.caption).foregroundStyle(Farbe.leise) }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14))
    }
}

/// Rad-Etappe (Web Tagesplan `lbk`/`cb-leg`): Leihrad holen an der nächsten Station mit Rad, abgeben an der nächsten mit Platz,
/// je mit Weg zu Fuß und Live-Stand; dazu die Gesamtdauer inkl. Wege zur Station. Lädt das Leihrad-System des nächsten Ziels.
struct LeihradEtappe: View {
    let reise: Reise
    let von: Ort
    let nach: Ort
    @State private var modell = LeihradModell.shared

    var body: some View {
        Group {
            if let a = lage(von), let b = lage(nach) {
                if let s = modell.stand {
                    if s.systeme.isEmpty {
                        zeile("Kein Leihrad mit Live-Daten in der Nähe", nil)
                    } else if let p = Leihrad.paar(s.stationen, von: a, nach: b) {
                        let fahrt = StandortLogik.entfernung(p.holen.breite, p.holen.laenge, p.abgeben.breite, p.abgeben.laenge) * 1.3
                        VStack(alignment: .leading, spacing: 5) {
                            Text("\(modell.systemName) · ca. \(max(1, Int((Leihrad.dauer(p, fahrt: fahrt) / 60).rounded()))) min inkl. Wege zur Station")
                                .font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.text)
                            zeile("Rad holen: \(p.holen.name) · \(Self.meter(p.hin)) zu Fuß", Leihrad.verfuegbar(p.holen))
                            zeile("Rad abgeben: \(p.abgeben.name) · dann \(Self.meter(p.weg)) zu Fuß", Leihrad.verfuegbar(p.abgeben))
                        }
                    } else {
                        zeile("Kein \(modell.systemName) in der Nähe", "keine Station mit freien Rädern bzw. Plätzen bis 900 m")
                    }
                } else if modell.sucht {
                    zeile("Leihrad-Stationen werden geladen …", nil)
                } else if let f = modell.fehler {
                    zeile(f, nil)
                }
            }
        }
        .task(id: "\(von.id)>\(nach.id)") { laden() }
    }

    private func lage(_ o: Ort) -> (Double, Double)? {
        guard let la = o.breite, let lo = o.laenge else { return nil }
        return (la, lo)
    }

    /// Leihrad-System des Reiseziels, das dem Start am nächsten liegt (wie die Karte: Schlüssel Name|la|lo)
    private func laden() {
        guard let a = lage(von) else { return }
        let ziele = reise.ziele.compactMap { z -> (String, Double, Double)? in
            guard let la = z.breite, let lo = z.laenge else { return nil }
            return (z.name, la, lo)
        }
        let z = ziele.min { StandortLogik.entfernung(a.0, a.1, $0.1, $0.2) < StandortLogik.entfernung(a.0, a.1, $1.1, $1.2) }
            ?? (von.name, a.0, a.1)
        modell.laden(schluessel: "\(z.0)|\(Int(z.1 * 100))|\(Int(z.2 * 100))", name: z.0, la: z.1, lo: z.2)
    }

    private func zeile(_ t: String, _ klein: String?) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Circle().fill(Color(hex: 0x0A6CDB))   // wie die Leihrad-Punkte der Karte.frame(width: 6, height: 6)
            VStack(alignment: .leading, spacing: 1) {
                Text(t).font(.system(size: 12.5)).foregroundStyle(Farbe.text)
                if let klein { Text(klein).font(.system(size: 11.5)).foregroundStyle(Farbe.leise) }
            }
        }
    }

    static func meter(_ m: Double) -> String {
        Einheiten.meilen ? Einheiten.meilenText(m) : m < 1000 ? "\(max(10, Int((m / 10).rounded()) * 10)) m" : String(format: "%.1f km", m / 1000).replacingOccurrences(of: ".", with: ",")
    }
}
