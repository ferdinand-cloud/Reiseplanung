import Foundation

/// Tagesrückblick wie die Web-App (src/teile/19-start-rueckblick.js, `rcStops`/`rcKm`/`rcMap`):
/// besuchte Orte des Tages (sonst die geplanten), Route mit Start/Ende in der Unterkunft, Kilometer Luftlinie,
/// Fotos, Highlight und Tagebuch. Rückblick erst ab dem Tag selbst; heute heißt er „Heute bisher“.
public struct TagesRueckblick: Sendable, Equatable {
    public struct Station: Sendable, Equatable, Identifiable {
        public let ort: Ort
        public let nummer: Int
        public let uhrzeit: String?
        public let notiz: String?
        public let fotos: [String]
        public let highlight: Bool
        public var id: String { ort.id }
    }

    public let tag: Tag
    /// Noch nichts abgehakt: die Stationen sind nur geplant
    public let geplant: Bool
    public let stationen: [Station]
    /// Route: Start in der Unterkunft, Stationen mit Lage, Ende in der Unterkunft (nur mit Stationen)
    public let route: [Lage]
    /// Index der ersten Station in `route` (1, wenn der Tag in der Unterkunft beginnt)
    public let ersteStation: Int
    public let meter: Double
    public let highlight: String?
    public let tagebuch: String?
    /// (Ort-ID, Foto-ID) aller Fotos der Stationen
    public let fotos: [(ort: String, foto: String)]
    public let titelFoto: String?

    public static func == (a: TagesRueckblick, b: TagesRueckblick) -> Bool {
        a.tag == b.tag && a.stationen == b.stationen && a.route == b.route && a.tagebuch == b.tagebuch
    }

    /// nurErlebt (Beobachter, Web rcStops 16.12.2026): nie die geplanten Orte zeigen, nur Erledigtes
    public init?(reise: Reise, tag k: String, nurErlebt: Bool = false) {
        guard let t = reise.tage.first(where: { $0.schluessel == k }) else { return nil }
        tag = t
        let alle = reise.stopps(k).filter { !$0.istPlatzhalter }
        let erledigt = alle.filter { reise.erledigt($0.id) }
        geplant = erledigt.isEmpty && !nurErlebt
        let liste = geplant ? alle : erledigt
        let hl = reise.tagesHighlight(k)
        highlight = hl
        tagebuch = reise.tagebuch(k)
        stationen = liste.enumerated().map { i, o in
            Station(ort: o, nummer: i + 1, uhrzeit: reise.uhrzeit(o.id), notiz: reise.notiz(o.id),
                    fotos: reise.fotos(o.id), highlight: hl != nil && hl == o.name)
        }
        let punkte = liste.compactMap { o in o.breite.flatMap { la in o.laenge.map { Lage(breite: la, laenge: $0) } } }
        let start = reise.tagesStart(k)?.lage
        let ende = punkte.isEmpty ? nil : reise.tagesEnde(k)?.lage
        route = (start.map { [$0] } ?? []) + punkte + (ende.map { [$0] } ?? [])
        ersteStation = start == nil ? 0 : 1
        meter = TagesRueckblick.laenge(route)
        fotos = stationen.flatMap { s in s.fotos.map { (s.ort.id, $0) } }
        let hlFoto = stationen.first { $0.highlight }?.fotos.first
        titelFoto = hlFoto ?? fotos.first?.foto
    }

    /// Text über dem Tag: „Heute bisher“ oder „Rückblick“
    public func kicker(heute: String) -> String { tag.schluessel == heute ? "Heute bisher" : "Rückblick" }

    /// Kilometer mit einer Nachkommastelle („3,4“)
    public var kmText: String {
        let km = (meter / 100).rounded() / 10
        return String(format: "%.1f", km).replacingOccurrences(of: ".", with: ",")
    }

    /// Erst ab dem Tag selbst (`rcFut`)
    public static func zukunft(_ k: String, heute: String) -> Bool { !k.isEmpty && k > heute }
    public static let zukunftHinweis = "Verfügbar, sobald der Tag begonnen hat"

    public static func laenge(_ l: [Lage]) -> Double {
        zip(l, l.dropFirst()).reduce(0) { $0 + $1.0.entfernung($1.1) }
    }

    /// Route bis zum Anteil `q` (0…1) gleichmäßig nach Strecke (`partial` in `rcMap`): Punkte und Index des
    /// Abschnitts, in dem die Linie gerade endet (Stationen bis dahin sind erreicht)
    public static func teilRoute(_ l: [Lage], anteil q: Double) -> (punkte: [Lage], abschnitt: Int) {
        guard l.count > 1 else { return (l, 0) }
        let seg = zip(l, l.dropFirst()).map { $0.0.entfernung($0.1) }
        let ziel = seg.reduce(0, +) * min(1, max(0, q))
        var acc = 0.0, out = [l[0]]
        for i in seg.indices {
            if acc + seg[i] >= ziel {
                let f = seg[i] > 0 ? (ziel - acc) / seg[i] : 1
                // am Ende genau den Punkt übernehmen (keine Rundungsreste)
                if f >= 1 { out.append(l[i + 1]); return (out, i) }
                out.append(Lage(breite: l[i].breite + (l[i + 1].breite - l[i].breite) * f,
                                laenge: l[i].laenge + (l[i + 1].laenge - l[i].laenge) * f))
                return (out, i)
            }
            acc += seg[i]
            out.append(l[i + 1])
        }
        return (out, seg.count)
    }

    /// Weiche Kurve wie im Web (easeInOutQuad)
    public static func kurve(_ q: Double) -> Double { q < 0.5 ? 2 * q * q : 1 - pow(-2 * q + 2, 2) / 2 }

    /// Dauer des Zeichnens in Sekunden (`min(4200, 1400 + n*260)` ms)
    public static func dauer(punkte n: Int) -> Double { min(4.2, 1.4 + Double(n) * 0.26) }
}
