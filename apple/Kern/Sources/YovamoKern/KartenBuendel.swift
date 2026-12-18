import Foundation

/// Punkte der Reise auf der Karte bündeln – 1:1 wie die Web-App (Ferdinand 18.12.2026: „in der gleichen Logik und im gleichen Design“).
/// Web: `src/teile/17c-gruppen.js` (clStage, clItems, clRad, clParts, clPlan, clTap) und `13-kartenpunkte.js` (farOn, farItems, farDraw, farTap).
///
/// Regeln (Ferdinand 08.12.2026, Entwurf B „Sammelkreise wie Apple“):
/// - Was sich berühren würde, wird ein Kreis mit Anzahl – so lange, bis sich nichts mehr berührt.
/// - Ring = Anteile: Stopps in ihrer Tagesfarbe, alles andere grau. Hat ein Ort im Kreis ein eigenes Foto, steht es in der Mitte.
/// - Stufen nach Maßstab: 3 nah (< 3,6 m/px) = alles einzeln · 2 Stadtteile = gewählter Tag, Unterkunft, Alternativen und der gewählte
///   Ort bleiben einzeln (fest), Sammelkreise weichen ihnen aus · 1 Stadt (ab 14,5 m/px) = alles gebündelt.
/// - Weit draußen (Zoom < 9): je Ziel ein runder Fotokreis (gewählte Reise groß, andere klein); Kreise derselben Reise, die sich
///   berühren, verschmelzen (Reisename + Zahl).
///
/// Rechnet nur mit Bildschirmlagen (Punkte), damit es ohne Karte testbar ist; die App projiziert vorher.
public enum KartenBuendel {

    // MARK: Maßstab

    /// Meter je Bildpunkt wie Web `mppAt` (512er-Kacheln, MapLibre GL JS und MapLibre Native gleich)
    public static func meterProPunkt(zoom: Double, breite: Double) -> Double {
        78_271.517 * cos(breite * .pi / 180) / pow(2, zoom)
    }

    /// Zoom, bei dem ein Bildpunkt `meter` Meter zeigt (Web `zoomFor`)
    public static func zoom(meterProPunkt m: Double, breite: Double) -> Double {
        log2(78_271.517 * cos(breite * .pi / 180) / max(0.01, m))
    }

    public enum Stufe: Int, Sendable, Equatable {
        case stadt = 1, stadtteile = 2, nah = 3
    }

    /// Web `CLZ1`
    public static let stadtAb = 14.5
    /// Web `zoomed` (V.m < 3.6): Namen an allen Punkten, nichts gebündelt
    public static let nahBis = 3.6
    /// Web `FARZ`: darunter je Ziel ein Fotokreis statt der einzelnen Punkte
    public static let weitZoom = 9.0

    /// Web `clStage`
    public static func stufe(meterProPunkt m: Double) -> Stufe {
        m < nahBis ? .nah : m < stadtAb ? .stadtteile : .stadt
    }

    /// Web `clRad`: Radius eines Sammelkreises mit `anzahl` Orten (mit Foto mindestens 18)
    public static func radius(anzahl n: Int, foto: Bool) -> Double {
        (min(30, max(foto ? 18 : 0, 13.5 + 2.6 * log2(Double(max(1, n)))))).rounded()
    }

    // MARK: Sammelkreise

    /// Ein Punkt zum Bündeln (Web clItems): Lage auf dem Bildschirm, Ringfarbe, grau = kein Stopp, Radius einzeln gezeichnet
    public struct Eintrag: Sendable, Equatable {
        public let id: String
        public var x: Double
        public var y: Double
        public let r: Double
        public let farbe: UInt32
        public let grau: Bool
        public let foto: Bool
        /// bleibt einzeln (Stufe 2: Stopps des gewählten Tages, Unterkunft, Alternativen; immer: gewählter Ort)
        public let fest: Bool
        /// Platzhalter-Alternative (in der Stadt-Stufe einzeln ausgeblendet)
        public let alternative: Bool
        public init(id: String, x: Double, y: Double, r: Double, farbe: UInt32, grau: Bool, foto: Bool = false, fest: Bool = false, alternative: Bool = false) {
            self.id = id; self.x = x; self.y = y; self.r = r; self.farbe = farbe; self.grau = grau
            self.foto = foto; self.fest = fest; self.alternative = alternative
        }
    }

    /// Anteil eines Rings: Farbe, grau, Anzahl (Web clParts)
    public struct Teil: Sendable, Equatable {
        public let farbe: UInt32
        public let grau: Bool
        public var anzahl: Int
    }

    public struct Kreis: Sendable, Equatable {
        public var x: Double
        public var y: Double
        public let r: Double
        public let ids: [String]
        public let teile: [Teil]
        /// erster Ort mit eigenem Foto (Web clThumb), nil = Anzahl in der Mitte
        public let fotoId: String?
        public var anzahl: Int { ids.count }
    }

    public struct Ergebnis: Sendable, Equatable {
        public var kreise: [Kreis] = []
        /// diese Punkte nicht einzeln zeichnen (im Kreis oder in der Stadt-Stufe ausgeblendete Alternativen; Web CLSKIP)
        public var aus: Set<String> = []
    }

    /// Web clParts: Anteile in der Reihenfolge des ersten Auftretens, Tage (nicht grau) zuerst
    public static func teile(_ es: [Eintrag]) -> [Teil] {
        var t: [Teil] = []
        var index: [UInt32: Int] = [:]
        for e in es {
            if let i = index[e.farbe] { t[i].anzahl += 1 } else { index[e.farbe] = t.count; t.append(Teil(farbe: e.farbe, grau: e.grau, anzahl: 1)) }
        }
        // stabil: erst Tage, dann grau
        return t.filter { !$0.grau } + t.filter(\.grau)
    }

    /// Web clPlan: zusammenfassen, bis sich nichts mehr berührt (feste Punkte ausgenommen), dann weichen Sammelkreise den festen Punkten aus.
    /// In der Stufe „nah“ wird nichts gebündelt.
    public static func planen(_ eintraege: [Eintrag], stufe: Stufe) -> Ergebnis {
        guard stufe != .nah else { return Ergebnis() }
        struct Gruppe { var x: Double; var y: Double; var ms: [Eintrag]; let fest: Bool; let r: Double; var foto: Bool }
        var cl: [Gruppe?] = eintraege.map { Gruppe(x: $0.x, y: $0.y, ms: [$0], fest: $0.fest, r: $0.r, foto: $0.foto) }
        func rad(_ g: Gruppe) -> Double { g.ms.count > 1 ? radius(anzahl: g.ms.count, foto: g.foto) : g.r }
        var geaendert = true, durchlauf = 0
        while geaendert && durchlauf < 16 {
            geaendert = false
            durchlauf += 1
            for i in cl.indices {
                guard var a = cl[i], !a.fest else { continue }
                var ra = rad(a)
                for j in cl.indices where j != i {
                    guard let b = cl[j], !b.fest else { continue }
                    let dx = a.x - b.x, dy = a.y - b.y, lim = ra + rad(b) + 4
                    if dx > lim || dx < -lim || dy > lim || dy < -lim || dx * dx + dy * dy >= lim * lim { continue }
                    let na = Double(a.ms.count), nb = Double(b.ms.count)
                    a.x = (a.x * na + b.x * nb) / (na + nb)
                    a.y = (a.y * na + b.y * nb) / (na + nb)
                    a.ms += b.ms
                    a.foto = a.foto || b.foto
                    cl[j] = nil
                    cl[i] = a
                    geaendert = true
                    ra = rad(a)
                }
            }
        }
        var gs = cl.compactMap { $0 }
        // Sammelkreise weichen den festen Punkten aus (gewählter Tag, Unterkunft, gewählter Ort)
        let feste = gs.filter(\.fest)
        for i in gs.indices where !gs[i].fest && gs[i].ms.count > 1 {
            let r = rad(gs[i])
            for p in feste {
                let d = hypot(gs[i].x - p.x, gs[i].y - p.y), noetig = r + p.r + 3
                if d >= noetig { continue }
                let ux = d > 0.5 ? (gs[i].x - p.x) / d : 0, uy = d > 0.5 ? (gs[i].y - p.y) / d : -1
                gs[i].x = p.x + ux * noetig
                gs[i].y = p.y + uy * noetig
            }
        }
        var e = Ergebnis()
        for g in gs {
            if g.ms.count < 2 {
                let m = g.ms[0]
                if m.alternative && stufe == .stadt && !m.fest { e.aus.insert(m.id) }   // Stadt-Stufe: einzelne Alternativen aus
                continue
            }
            for m in g.ms { e.aus.insert(m.id) }
            e.kreise.append(Kreis(x: g.x, y: g.y, r: rad(g), ids: g.ms.map(\.id), teile: teile(g.ms), fotoId: g.ms.first(where: \.foto)?.id))
        }
        return e
    }

    /// Web clTap: liegen die Orte eines Kreises weiter als 25 m von ihrer Mitte entfernt → hineinzoomen, sonst Liste „n Orte an dieser Stelle“
    public static func hineinzoomen(_ lagen: [(breite: Double, laenge: Double)]) -> Bool {
        guard !lagen.isEmpty else { return false }
        let la = lagen.map(\.breite).reduce(0, +) / Double(lagen.count), lo = lagen.map(\.laenge).reduce(0, +) / Double(lagen.count)
        return lagen.contains { entfernung(la, lo, $0.breite, $0.laenge) > 25 }
    }

    static func entfernung(_ la1: Double, _ lo1: Double, _ la2: Double, _ lo2: Double) -> Double {
        let r = 6_371_000.0, p1 = la1 * .pi / 180, p2 = la2 * .pi / 180, dp = (la2 - la1) * .pi / 180, dl = (lo2 - lo1) * .pi / 180
        let a = sin(dp / 2) * sin(dp / 2) + cos(p1) * cos(p2) * sin(dl / 2) * sin(dl / 2)
        return 2 * r * atan2(sqrt(a), sqrt(1 - a))
    }

    // MARK: Weit draußen: Fotokreis je Ziel

    /// Ein Ziel einer Reise auf dem Bildschirm (Web farItems)
    public struct Ziel: Sendable, Equatable {
        public let reise: String
        public let name: String
        public let breite: Double
        public let laenge: Double
        public var x: Double
        public var y: Double
        public let gewaehlt: Bool
        /// Anzahl Ziele der Reise (1 → Name der Reise statt des Ziels)
        public let alle: Int
        public init(reise: String, name: String, breite: Double, laenge: Double, x: Double, y: Double, gewaehlt: Bool, alle: Int) {
            self.reise = reise; self.name = name; self.breite = breite; self.laenge = laenge; self.x = x; self.y = y
            self.gewaehlt = gewaehlt; self.alle = alle
        }
    }

    /// Kreis einer Reise (ein oder mehrere verschmolzene Ziele); Lage nach dem Ausweichen
    public struct ReiseKreis: Sendable, Equatable {
        public let reise: String
        public var x: Double
        public var y: Double
        public var breite: Double
        public var laenge: Double
        public let r: Double
        public let gewaehlt: Bool
        public let ziele: [Ziel]
        /// Abzeichen mit Zahl (verschmolzene Ziele), 0 = keins
        public var abzeichen: Int { ziele.count > 1 ? ziele.count : 0 }
        /// Beschriftung: Reisename, wenn verschmolzen oder nur ein Ziel; sonst Name des Ziels
        public func name(reiseName: String) -> String {
            ziele.count > 1 || (ziele.first?.alle ?? 1) < 2 ? (reiseName.isEmpty ? ziele.first?.name ?? "" : reiseName) : ziele.first?.name ?? reiseName
        }
    }

    /// Web farDraw: gewählte Reise r 22, andere 15; Ziele derselben Reise näher als 2r+8 verschmelzen; andere Reisen unter der gewählten
    /// rücken daneben. Die gewählte Reise steht zuletzt (oben). `zurueck` rechnet eine verschobene Bildschirmlage in Breite/Länge um.
    public static func reiseKreise(_ ziele: [Ziel], zurueck: (Double, Double) -> (Double, Double)?) -> [ReiseKreis] {
        var gs: [ReiseKreis] = []
        for z in ziele {
            let r: Double = z.gewaehlt ? 22 : 15
            if let i = gs.firstIndex(where: { $0.reise == z.reise && hypot($0.x - z.x, $0.y - z.y) < 2 * r + 8 }) {
                gs[i] = ReiseKreis(reise: gs[i].reise, x: gs[i].x, y: gs[i].y, breite: gs[i].breite, laenge: gs[i].laenge, r: gs[i].r,
                                   gewaehlt: gs[i].gewaehlt, ziele: gs[i].ziele + [z])
            } else {
                gs.append(ReiseKreis(reise: z.reise, x: z.x, y: z.y, breite: z.breite, laenge: z.laenge, r: r, gewaehlt: z.gewaehlt, ziele: [z]))
            }
        }
        gs = gs.filter { !$0.gewaehlt } + gs.filter(\.gewaehlt)   // gewählte zuletzt = oben (stabil wie Web)
        for c in gs where c.gewaehlt {
            for i in gs.indices where !gs[i].gewaehlt {
                var dx = gs[i].x - c.x, dy = gs[i].y - c.y
                var d = hypot(dx, dy)
                let noetig = c.r + gs[i].r + 8
                if d >= noetig { continue }
                if d < 1 { dx = 0.7; dy = 0.7; d = hypot(dx, dy) }
                let q = (c.x + dx / d * noetig, c.y + dy / d * noetig)
                if let ll = zurueck(q.0, q.1) { gs[i].x = q.0; gs[i].y = q.1; gs[i].breite = ll.0; gs[i].laenge = ll.1 }
            }
        }
        return gs
    }

    /// Was ein Tipp auf einen Reise-Kreis tut (Web farTap)
    public enum ReiseTipp: Sendable, Equatable {
        /// gewählte Reise mit mehreren Zielen im Kreis: auf diese Ziele zoomen
        case zielePunkte([[Double]])
        /// gewählte Reise mit nur einem Ziel: ganze Reise zeigen (Web fitAll)
        case ganzeReise
        /// gewählte Reise, eines von mehreren Zielen: hinfliegen (Zoom 12)
        case ziel(breite: Double, laenge: Double)
        /// andere Reise: Glas-Karte mit Öffnen (Web wmCard)
        case andereReise(String)
    }

    public static func tipp(_ k: ReiseKreis) -> ReiseTipp {
        guard k.gewaehlt else { return .andereReise(k.reise) }
        if k.ziele.count > 1 { return .zielePunkte(k.ziele.map { [$0.breite, $0.laenge] }) }
        if (k.ziele.first?.alle ?? 1) < 2 { return .ganzeReise }
        return .ziel(breite: k.breite, laenge: k.laenge)
    }

    // MARK: Kartenflug nach Entfernung (BEWEGUNG.md Block 9 Nr. 7, Web fxCam)

    public enum Flug: Sendable, Equatable {
        /// unter 1 km: wie es ist (kurz gleiten)
        case kurz
        /// bis 50 km: gleiten 0,8 s
        case gleiten
        /// bis 2.000 km: Bogen 1,5 s
        case bogen
        /// darüber: über den Globus 2,5 s
        case globus

        public var dauer: Double {
            switch self { case .kurz: 0.5; case .gleiten: 0.8; case .bogen: 1.5; case .globus: 2.5 }
        }
    }

    public static func flug(km: Double) -> Flug {
        km < 1 ? .kurz : km <= 50 ? .gleiten : km <= 2000 ? .bogen : .globus
    }

    public static func flug(von a: (breite: Double, laenge: Double), nach b: (breite: Double, laenge: Double)) -> Flug {
        flug(km: entfernung(a.breite, a.laenge, b.breite, b.laenge) / 1000)
    }

    // MARK: Route zeichnet sich, Punkte ploppen (BEWEGUNG.md Block 9 Nr. 6, Web mfxIntro)

    /// Dauer, bis die Linie ganz gezeichnet ist (Web: 450 ms + 0,9 ms je Bildpunkt Weglänge, 650–1300 ms)
    public static func introDauer(weglaenge px: Double) -> Double {
        max(650, min(1300, 450 + px * 0.9))
    }

    /// Web mfxEase (kubisch ein/aus)
    public static func sanft(_ x: Double) -> Double {
        let x = max(0, min(1, x))
        return x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2
    }

    /// Umkehrung von `sanft`
    public static func sanftUmkehr(_ y: Double) -> Double {
        var a = 0.0, b = 1.0
        for _ in 0..<18 { let m = (a + b) / 2; if sanft(m) < y { a = m } else { b = m } }
        return (a + b) / 2
    }

    /// Web mfxSpring: leichte Feder (~8 % Überschwingen)
    public static func feder(_ x: Double) -> Double {
        if x >= 1 { return 1 }
        if x <= 0 { return 0 }
        return 1 - cos(x * .pi * 1.1) * exp(-4.6 * x) * (1 - x * 0.1)
    }

    /// Wann jeder Punkt ploppt (ms): sobald die Linie ihn erreicht (nächster Wegpunkt ≤ 26 px), sonst kurz nacheinander (60 + i·55);
    /// mindestens 45 ms Abstand in der Reihenfolge. `wege` = Linien als Bildschirmpunkte.
    public static func ploppZeiten(punkte: [(x: Double, y: Double)], wege: [[(x: Double, y: Double)]]) -> (dauer: Double, zeiten: [Double], ende: Double) {
        var start: [Double] = [], laengen: [[Double]] = [], gesamt = 0.0
        for w in wege {
            var l = [0.0]
            for i in w.indices.dropFirst() { l.append(l[i - 1] + hypot(w[i].x - w[i - 1].x, w[i].y - w[i - 1].y)) }
            start.append(gesamt); laengen.append(l); gesamt += l.last ?? 0
        }
        let d = introDauer(weglaenge: gesamt)
        var t: [(i: Int, t: Double)] = punkte.enumerated().map { i, q in
            var best: Double?, bd = 26.0
            for (wi, w) in wege.enumerated() {
                for (j, p) in w.enumerated() {
                    let dd = hypot(p.x - q.x, p.y - q.y)
                    if dd < bd { bd = dd; best = start[wi] + laengen[wi][j] }
                }
            }
            if let best, gesamt > 0 { return (i, d * sanftUmkehr(best / gesamt)) }
            return (i, 60 + Double(i) * 55)
        }
        t.sort { $0.t < $1.t }
        for k in t.indices { t[k].t = max(t[k].t, Double(k) * 45) }
        var zeiten = Array(repeating: 0.0, count: punkte.count)
        for x in t { zeiten[x.i] = x.t }
        let ende = max(d, (t.last?.t ?? -380) + 380) + 30
        return (d, zeiten, ende)
    }

    // MARK: Ruhiges Zoomen (Ferdinand 18.12.: „sehr hektisch“)

    /// Abstand an den Stufengrenzen: erst wechseln, wenn der Maßstab die Grenze um 12 % überschritten hat (kein Hin- und Herspringen)
    public static let stufenAbstand = 0.12
    /// Weit draußen erst unter Zoom 8,85 an und ab 9,15 wieder aus
    public static let weitAbstand = 0.15
    /// Beim Zoomen mit dem Finger erst neu bündeln, wenn sich der Maßstab seit dem letzten Mal um diesen Faktor geändert hat; in Ruhe immer
    public static let neuBuendelnAb = 1.35
    /// Dauer des Zusammen- und Auseinanderfahrens (s)
    public static let uebergangDauer = 0.32

    /// Stufe mit Abstand zur Grenze (`vorher` = bisherige Stufe)
    public static func stufe(meterProPunkt m: Double, vorher: Stufe?) -> Stufe {
        let neu = stufe(meterProPunkt: m)
        guard let v = vorher, v != neu else { return neu }
        let a = 1 + stufenAbstand
        return stufe(meterProPunkt: m * a) == v || stufe(meterProPunkt: m / a) == v ? v : neu
    }

    /// Weit draußen (Fotokreis je Ziel) mit Abstand zur Grenze
    public static func weit(zoom z: Double, vorher: Bool) -> Bool {
        vorher ? z < weitZoom + weitAbstand : z < weitZoom - weitAbstand
    }

    /// Ein gezeichnetes Kartenbild für den Übergang: `schluessel` bleibt gleich, solange es dasselbe zeigt; `ids` = enthaltene Orte
    public struct Merkmal: Sendable, Equatable {
        public let schluessel: String
        public let ids: [String]
        public let breite: Double
        public let laenge: Double
        public init(schluessel: String, ids: [String], breite: Double, laenge: Double) {
            self.schluessel = schluessel; self.ids = ids; self.breite = breite; self.laenge = laenge
        }
    }

    /// Bewegung eines Kartenbilds im Übergang: von → nach, Deckkraft von → nach
    public struct Bewegung: Sendable, Equatable {
        public let schluessel: String
        public let neu: Bool
        public let von: (breite: Double, laenge: Double)
        public let nach: (breite: Double, laenge: Double)
        public let deckVon: Double
        public let deckNach: Double
        public static func == (a: Bewegung, b: Bewegung) -> Bool {
            a.schluessel == b.schluessel && a.neu == b.neu && a.von == b.von && a.nach == b.nach && a.deckVon == b.deckVon && a.deckNach == b.deckNach
        }
    }

    /// Übergang zwischen zwei Bündelungen (wie Apple Karten): Orte, die in einen Sammelkreis gehen, fahren in ihn hinein und blenden aus,
    /// der Kreis blendet ein; beim Aufteilen fahren die Teile aus dem alten Kreis heraus. Unverändertes bleibt stehen.
    public static func uebergang(alt: [Merkmal], neu: [Merkmal]) -> [Bewegung] {
        var altVon: [String: Merkmal] = [:], neuVon: [String: Merkmal] = [:]
        for a in alt { for id in a.ids { altVon[id] = a } }
        for n in neu { for id in n.ids { neuVon[id] = n } }
        let altS = Set(alt.map(\.schluessel)), neuS = Set(neu.map(\.schluessel))
        /// Das eine Kartenbild, in dem alle `ids` liegen (sonst nil)
        func gemeinsam(_ ids: [String], _ von: [String: Merkmal]) -> Merkmal? {
            guard let f = ids.first, let m = von[f] else { return nil }
            return ids.allSatisfy { von[$0]?.schluessel == m.schluessel } ? m : nil
        }
        var out: [Bewegung] = []
        for n in neu {
            let ziel = (n.breite, n.laenge)
            if altS.contains(n.schluessel) {
                let a = alt.first { $0.schluessel == n.schluessel }!
                out.append(.init(schluessel: n.schluessel, neu: true, von: (a.breite, a.laenge), nach: ziel, deckVon: 1, deckNach: 1))
            } else {
                let s = gemeinsam(n.ids, altVon)
                out.append(.init(schluessel: n.schluessel, neu: true, von: s.map { ($0.breite, $0.laenge) } ?? ziel, nach: ziel, deckVon: 0, deckNach: 1))
            }
        }
        for a in alt where !neuS.contains(a.schluessel) {
            let z = gemeinsam(a.ids, neuVon)
            out.append(.init(schluessel: a.schluessel, neu: false, von: (a.breite, a.laenge), nach: z.map { ($0.breite, $0.laenge) } ?? (a.breite, a.laenge), deckVon: 1, deckNach: 0))
        }
        return out
    }
}
