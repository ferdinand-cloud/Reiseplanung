import SwiftUI
import YovamoKern

/// Gezeichneter Globus mit echten Länderumrissen (`laender.json`), ohne Netz und ohne Karte. Dreht langsam;
/// mit „Bewegung reduzieren“ steht er still.
struct RundgangGlobus: View {
    typealias Lage = (breite: Double, laenge: Double)
    let punkte: [Lage]
    /// Länge, die am Anfang vorn liegt
    var start: Double = 5
    var dreht = true
    @State private var ringe: [[SIMD3<Double>]] = []
    @State private var beginn = Date()
    @Environment(\.accessibilityReduceMotion) private var ruhig

    static let newYork: Lage = (40.71, -74.0)
    static let welt: [Lage] = [(48.86, 2.35), newYork, (38.72, -9.14), (35.68, 139.76), (-33.92, 18.42), (-22.91, -43.17), (13.75, 100.5), (-33.87, 151.2), (30.04, 31.24)]

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: ruhig || !dreht)) { zeit in
            let laenge = start - (ruhig || !dreht ? 0 : zeit.date.timeIntervalSince(beginn) * 6)
            Canvas { ctx, groesse in
                Self.zeichnen(&ctx, groesse, ringe: ringe, punkte: punkte, laenge: laenge)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .task {
            guard ringe.isEmpty, let url = Bundle.main.url(forResource: "laender", withExtension: "json") else { return }
            ringe = await Task.detached(priority: .userInitiated) { () -> [[SIMD3<Double>]] in
                guard let d = try? Data(contentsOf: url), let k = try? LaenderKarte(geojson: d) else { return [] }
                return k.kugel()
            }.value
        }
        .accessibilityHidden(true)
    }

    /// Kugelpunkt drehen: erst um die Achse (Länge nach vorn), dann leicht nach vorn kippen (Norden sichtbar)
    nonisolated private static func drehen(_ p: SIMD3<Double>, _ sl: Double, _ cl: Double) -> SIMD3<Double> {
        let x = p.x * cl - p.z * sl, z = p.x * sl + p.z * cl
        let sk = 0.3420, ck = 0.9397   // 20°
        return SIMD3(x, p.y * ck - z * sk, p.y * sk + z * ck)
    }

    nonisolated private static func zeichnen(_ ctx: inout GraphicsContext, _ groesse: CGSize, ringe: [[SIMD3<Double>]], punkte: [Lage], laenge: Double) {
        let r = min(groesse.width - 44, groesse.height - 24) / 2
        guard r > 20 else { return }
        let m = CGPoint(x: groesse.width / 2, y: groesse.height / 2)
        let kugel = Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r))
        ctx.fill(kugel, with: .radialGradient(Gradient(colors: [Color(hex: 0xBFD8E4), Color(hex: 0x7FA9BE)]),
                                              center: CGPoint(x: m.x - r * 0.35, y: m.y - r * 0.4), startRadius: 0, endRadius: r * 1.6))
        let l = laenge * .pi / 180, sl = sin(l), cl = cos(l)
        var land = Path()
        for ring in ringe {
            var linie: [CGPoint] = []
            linie.reserveCapacity(ring.count)
            var vorn = false
            for p in ring {
                var q = drehen(p, sl, cl)
                if q.z < 0 {   // hinter dem Horizont: auf den Rand legen, so schließt die Fläche sauber
                    let n = max(1e-6, (q.x * q.x + q.y * q.y).squareRoot())
                    q.x /= n; q.y /= n
                } else { vorn = true }
                linie.append(CGPoint(x: m.x + q.x * r, y: m.y - q.y * r))
            }
            if vorn { land.addLines(linie); land.closeSubpath() }
        }
        ctx.fill(land, with: .color(Color(hex: 0xF3F1EA)))
        ctx.stroke(land, with: .color(Color(hex: 0x7FA9BE).opacity(0.55)), lineWidth: 0.6)
        for p in punkte {
            let q = drehen(LaenderKarte.kugelPunkt(breite: p.breite, laenge: p.laenge), sl, cl)
            guard q.z > 0.05 else { continue }
            let o = CGPoint(x: m.x + q.x * r, y: m.y - q.y * r), a = min(1, q.z * 3)
            func kreis(_ d: CGFloat) -> Path { Path(ellipseIn: CGRect(x: o.x - d / 2, y: o.y - d / 2, width: d, height: d)) }
            ctx.fill(kreis(26), with: .color(Color(hex: 0xD8A06C).opacity(0.28 * a)))
            ctx.fill(kreis(11), with: .color(.white.opacity(a)))
            ctx.fill(kreis(7), with: .color(Color(hex: 0xD8A06C).opacity(a)))
        }
        ctx.stroke(kugel, with: .color(.white.opacity(0.7)), lineWidth: 1)
    }
}
