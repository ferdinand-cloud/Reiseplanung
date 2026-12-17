import Foundation
import Observation
import SwiftUI
import UIKit
import MapLibre
import YovamoKern

/// Bezirke je Reiseziel (Kartenmenü „Bezirke“, Web 12-kartenebenen.js destNeed("nb")/nbFetch, Ebene nb-line in 10-karte.js).
/// Lädt einmal je Ziel über Overpass (öffentlicher Dienst, darum Zwischenspeicher im Gerät, 60 Tage wie Web) und zeichnet
/// die Grenzen fein gestrichelt unter den Beschriftungen.
@MainActor
@Observable
final class BezirkeModell {
    /// eine Quelle für Karte und Kartenmenü („Bezirk hervorheben“ braucht die Namen)
    static let shared = BezirkeModell()
    private(set) var stand: Bezirke.Stand?
    private(set) var laedt = false
    @ObservationIgnored private var laedtFuer: String?

    /// Hervorgehobene Bezirke (Web nbHi, im Gerät gemerkt), Zeilen getrennt
    static func menge(_ s: String) -> Set<String> { Set(s.split(separator: "\n").map(String.init)) }
    static func text(_ m: Set<String>) -> String { m.sorted().joined(separator: "\n") }

    /// Text der Auswahl wie Web applyNb
    var hinweis: String {
        if laedt { return "Bezirke werden geladen …" }
        if let s = stand { return s.bezirke.isEmpty ? "Keine Bezirke gefunden" : "Bezirk wählen …" }
        return laedtFuer == nil ? "Bezirk wählen …" : "Keine Bezirke gefunden"
    }

    /// Zielpunkt der Reise (Mitte der Karte entscheidet, welches Ziel), Suchradius in Metern
    func laden(schluessel: String, la: Double, lo: Double, radius: Double = 10_000) {
        guard laedtFuer != schluessel else { return }
        laedtFuer = schluessel
        let alt = Self.gespeichert(schluessel)
        if let s = alt, Date().timeIntervalSince1970 * 1000 - s.zeit < 60 * 864e5 {
            stand = s
            return
        }
        // älterer Stand (z. B. aus der Offline-Karte) gilt, bis ein neuer da ist – ohne Netz bleibt er
        stand = alt
        laedt = alt == nil
        Task {
            let s = await Self.holen(la: la, lo: lo, radius: radius)
            guard laedtFuer == schluessel else { return }
            laedt = false
            guard let s else { if alt == nil { laedtFuer = nil }; return }
            stand = s
            Self.speichern(s, schluessel)
        }
    }

    /// Schlüssel je Ziel (Name + Lage auf 0,01° gerundet), gleich für Karte und Offline-Karte
    static func schluessel(_ name: String, _ la: Double, _ lo: Double) -> String { "\(name)|\(Int(la * 100))|\(Int(lo * 100))" }

    /// Offline-Karte (Ferdinand 16.12.2026): Bezirke eines Ziels neu holen und speichern, damit sie ohne Netz da sind.
    /// true, wenn danach ein gespeicherter Stand vorliegt.
    static func vorladen(schluessel k: String, la: Double, lo: Double) async -> Bool {
        if let s = await holen(la: la, lo: lo, radius: 10_000) { speichern(s, k); return true }
        return gespeichert(k) != nil
    }

    private static func datei(_ k: String) -> URL? {
        let sauber = k.unicodeScalars.map { CharacterSet.alphanumerics.contains($0) ? String($0) : "-" }.joined()
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first?.appendingPathComponent("bezirke-\(sauber).json")
    }

    private static func gespeichert(_ k: String) -> Bezirke.Stand? {
        guard let u = datei(k), let d = try? Data(contentsOf: u) else { return nil }
        return try? JSONDecoder().decode(Bezirke.Stand.self, from: d)
    }

    private static func speichern(_ s: Bezirke.Stand, _ k: String) {
        guard let u = datei(k), let d = try? JSONEncoder().encode(s) else { return }
        try? d.write(to: u)
    }

    /// Abfrage mit Ersatzserver (Web ovq); abgebrochene Antworten gelten als Fehler
    nonisolated private static func abfrage(_ q: String) async -> JSONWert? {
        for s in Bezirke.server {
            guard let u = URL(string: s) else { continue }
            var r = URLRequest(url: u, timeoutInterval: 45)
            r.httpMethod = "POST"
            r.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
            var erlaubt = CharacterSet.alphanumerics
            erlaubt.insert(charactersIn: "-._~")
            r.httpBody = ("data=" + (q.addingPercentEncoding(withAllowedCharacters: erlaubt) ?? "")).data(using: .utf8)
            guard let antwort = try? await URLSession.shared.data(for: r), (antwort.1 as? HTTPURLResponse)?.statusCode == 200,
                  let d = Optional(antwort.0),
                  let t = String(data: d, encoding: .utf8), let j = try? JSONWert(jsonText: t) else { continue }
            if let rem = j["remark"]?.text, rem.range(of: "error|timed out|out of memory", options: [.regularExpression, .caseInsensitive]) != nil { continue }
            return j
        }
        return nil
    }

    nonisolated private static func holen(la: Double, lo: Double, radius: Double) async -> Bezirke.Stand? {
        guard let a = await abfrage(Bezirke.abfrageUmgebung(la, lo)) else { return nil }
        for c in Bezirke.kandidaten(a, la: la, lo: lo).prefix(3) {
            guard let q = Bezirke.abfrageUnter(c, la: la, lo: lo, radius: radius) else { continue }
            guard let b = await abfrage(q) else { return nil }
            guard let ids = Bezirke.unterStufe(b, in: c) else { continue }
            guard let g = await abfrage(Bezirke.abfrageGeometrie(ids)) else { return nil }
            return Bezirke.Stand(zeit: Date().timeIntervalSince1970 * 1000, stadt: String(c.name.prefix(60)), bezirke: Bezirke.auswerten(g))
        }
        return Bezirke.Stand(zeit: Date().timeIntervalSince1970 * 1000, stadt: "", bezirke: [])
    }
}

/// Ebene auf der MapLibre-Karte
enum BezirkeEbene {
    static let quelle = "yv-bezirke"
    static let linie = "yv-bezirke-linie"
    static let fuellung = "yv-bezirke-fuellung"
    static let hervor = "yv-bezirke-hervor"
    /// fast unsichtbare Fläche nur zum Antippen eines Bezirks
    static let treffer = "yv-bezirke-treffer"

    /// Grenzen setzen bzw. aus-/einblenden; `unter` = Name der Ebene, unter der sie liegen (Beschriftungen)
    /// `hervor`: gewählte Bezirke (Web nb-fill/nb-hi, Violett) – auch bei ausgeschalteten Grenzen sichtbar
    static func abgleichen(_ stil: MLNStyle, stand: Bezirke.Stand?, an: Bool, hervor gewaehlt: Set<String>, unter: String?) {
        if stil.source(withIdentifier: quelle) == nil {
            let q = MLNShapeSource(identifier: quelle, shape: nil, options: nil)
            stil.addSource(q)
            let l = MLNLineStyleLayer(identifier: linie, source: q)
            l.lineColor = NSExpression(forConstantValue: UIColor(red: 23 / 255, green: 33 / 255, blue: 44 / 255, alpha: 0.28))
            l.lineWidth = NSExpression(forConstantValue: 1.2)
            l.lineDashPattern = NSExpression(forConstantValue: [4, 3])
            let f = MLNFillStyleLayer(identifier: fuellung, source: q)
            f.fillColor = NSExpression(forConstantValue: UIColor(red: 109 / 255, green: 40 / 255, blue: 217 / 255, alpha: 0.13))
            let h = MLNLineStyleLayer(identifier: hervor, source: q)
            h.lineColor = NSExpression(forConstantValue: UIColor(red: 109 / 255, green: 40 / 255, blue: 217 / 255, alpha: 1))
            h.lineWidth = NSExpression(forConstantValue: 2.4)
            let t = MLNFillStyleLayer(identifier: treffer, source: q)
            t.fillColor = NSExpression(forConstantValue: UIColor.black)
            t.fillOpacity = NSExpression(forConstantValue: 0.01)
            for e in [t, f, l, h] as [MLNStyleLayer] {
                if let u = unter, let n = stil.layer(withIdentifier: u) { stil.insertLayer(e, below: n) } else { stil.addLayer(e) }
            }
        }
        let wahl = NSPredicate(format: "n IN %@", Array(gewaehlt))
        (stil.layer(withIdentifier: fuellung) as? MLNFillStyleLayer)?.predicate = wahl
        (stil.layer(withIdentifier: hervor) as? MLNLineStyleLayer)?.predicate = wahl
        guard let q = stil.source(withIdentifier: quelle) as? MLNShapeSource else { return }
        let fs: [[String: Any]] = (stand?.bezirke ?? []).map { b in
            ["type": "Feature", "properties": ["n": b.name],
             "geometry": ["type": "MultiPolygon", "coordinates": b.ringe.map { r in [r + (r.first.map { [$0] } ?? [])] }]]
        }
        let geo: [String: Any] = ["type": "FeatureCollection", "features": fs]
        if let d = try? JSONSerialization.data(withJSONObject: geo), let s = try? MLNShape(data: d, encoding: String.Encoding.utf8.rawValue) {
            q.shape = s
        }
        stil.layer(withIdentifier: linie)?.isVisible = an
        stil.layer(withIdentifier: treffer)?.isVisible = an
    }

    /// Bezirk unter dem Finger (nur bei eingeschalteten Grenzen)
    static func bezirk(_ m: MLNMapView, bei p: CGPoint) -> String? {
        guard let l = m.style?.layer(withIdentifier: treffer), l.isVisible else { return nil }
        return m.visibleFeatures(at: p, styleLayerIdentifiers: [treffer]).first?.attribute(forKey: "n") as? String
    }
}

/// Bezirk antippen (Web Karte „nb:“): Name, Stadt, gemerkte Orte darin (davon offen) je Kategorie,
/// **Gemerkte hier zeigen** (Ausschnitt auf den Bezirk, Gemerkt an) und **Hervorheben** / **Hervorhebung aufheben**.
struct BezirkBlatt: View {
    let name: String
    let reise: Reise?
    let beobachter: Bool
    let zeigen: ([Bezirke.Bezirk]) -> Void
    @AppStorage("karte.bezirkHervor") private var bezirkHervor = ""
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        let b = BezirkeModell.shared.stand?.bezirke.first { $0.name == name }
        let alle = reise.map { Array($0.orte.values) } ?? []
        let orte = b.map { b in
            alle.filter { o in
                o.unterortVon == nil && !o.istPlatzhalter && Lage.aus(o.roh).map { Bezirke.enthaelt(b, la: $0.breite, lo: $0.laenge) } == true
            }
        } ?? []
        let offen = orte.filter { reise?.tag(von: $0.id) == nil }.count
        let gewaehlt = BezirkeModell.menge(bezirkHervor)
        let kat = Dictionary(grouping: orte, by: { $0.kategorie.isEmpty ? "sight" : $0.kategorie }).mapValues(\.count).sorted { $0.value > $1.value }
        VStack(alignment: .leading, spacing: 12) {
            BereichKopf(titel: name, untertitel: [BezirkeModell.shared.stand?.stadt ?? "",
                                                  beobachter ? "" : "\(orte.count) \(orte.count == 1 ? "Ort" : "Orte") gemerkt, davon \(offen) offen"]
                .filter { !$0.isEmpty }.joined(separator: " · "))
            if !beobachter && !kat.isEmpty {
                HStack(spacing: 12) {
                    ForEach(kat.prefix(6), id: \.key) { k in
                        Label("\(k.value)", systemImage: Kategorie.symbol(k.key)).font(.subheadline).foregroundStyle(Farbe.leise)
                    }
                }
            }
            Spacer(minLength: 0)
            HStack(spacing: 10) {
                if !orte.isEmpty && !beobachter, let b {
                    Button("Gemerkte hier zeigen") { zeigen([b]); schliessen() }
                        .buttonStyle(.borderedProminent)
                }
                Button(gewaehlt.contains(name) ? "Hervorhebung aufheben" : "Hervorheben") {
                    bezirkHervor = BezirkeModell.text(gewaehlt.contains(name) ? gewaehlt.subtracting([name]) : gewaehlt.union([name]))
                }
                .buttonStyle(.bordered)
            }
        }
        .padding(20)
        .bereich(karteFrei: true)
        .sensoryFeedback(.selection, trigger: bezirkHervor)
    }
}
