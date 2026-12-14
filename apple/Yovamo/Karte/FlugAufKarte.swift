import SwiftUI
import YovamoKern

/// Flug als Großkreisbogen auf der Karte (Web 13-kartenpunkte.js flArc/flBear)
nonisolated struct FlugBogen: Sendable {
    let flug: Flug
    let bogen: [KartenInhalt.Koord]
    /// Richtung in der Mitte des Bogens, Grad ab Norden im Uhrzeigersinn
    let richtung: Double

    init(flug: Flug, von a: Lage, nach b: Lage, schritte: Int = 64) {
        self.flug = flug
        let p = Self.bogen(a, b, schritte)
        bogen = p
        let m = p.count / 2
        richtung = p.count > 2 ? Self.peilung(p[m - 1], p[m + 1]) : Self.peilung(.init(breite: a.breite, laenge: a.laenge), .init(breite: b.breite, laenge: b.laenge))
    }

    private static func rad(_ g: Double) -> Double { g * .pi / 180 }
    private static func grad(_ r: Double) -> Double { r * 180 / .pi }

    /// Punkte auf dem Großkreis (Slerp); Längen stetig, damit der Bogen über die Datumsgrenze nicht springt
    static func bogen(_ a: Lage, _ b: Lage, _ n: Int) -> [KartenInhalt.Koord] {
        let f1 = rad(a.breite), l1 = rad(a.laenge), f2 = rad(b.breite), l2 = rad(b.laenge)
        let x1 = cos(f1) * cos(l1), y1 = cos(f1) * sin(l1), z1 = sin(f1)
        let x2 = cos(f2) * cos(l2), y2 = cos(f2) * sin(l2), z2 = sin(f2)
        let d = acos(max(-1, min(1, x1 * x2 + y1 * y2 + z1 * z2)))
        guard d > 1e-6 else { return [.init(breite: a.breite, laenge: a.laenge), .init(breite: b.breite, laenge: b.laenge)] }
        var p: [KartenInhalt.Koord] = []
        var vorher: Double?
        for i in 0...n {
            let t = Double(i) / Double(n)
            let A = sin((1 - t) * d) / sin(d), B = sin(t * d) / sin(d)
            let x = A * x1 + B * x2, y = A * y1 + B * y2, z = A * z1 + B * z2
            var lo = grad(atan2(y, x))
            if let v = vorher { while lo - v > 180 { lo -= 360 }; while lo - v < -180 { lo += 360 } }
            vorher = lo
            p.append(.init(breite: grad(atan2(z, sqrt(x * x + y * y))), laenge: lo))
        }
        return p
    }

    static func peilung(_ a: KartenInhalt.Koord, _ b: KartenInhalt.Koord) -> Double {
        let f1 = rad(a.breite), f2 = rad(b.breite), dl = rad(b.laenge - a.laenge)
        let y = sin(dl) * cos(f2), x = cos(f1) * sin(f2) - sin(f1) * cos(f2) * cos(dl)
        return (grad(atan2(y, x)) + 360).truncatingRemainder(dividingBy: 360)
    }
}

/// Flug auf der Karte angetippt (Web flPop): Strecke, Zeiten, Flugnummer, „Im Tagesplan zeigen“
struct FlugKartenBlatt: View {
    let flug: Flug
    let imPlan: Bool
    let zeigen: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            BereichKopf(titel: "\(flug.von?.code ?? "?") → \(flug.nach?.code ?? "?")",
                        untertitel: flug.nummer.isEmpty ? nil : flug.nummer)
            Label {
                Text("\(stadt(flug.von)) → \(stadt(flug.nach))").foregroundStyle(Farbe.text)
            } icon: { Image(systemName: "airplane").foregroundStyle(Farbe.leise) }
            Text(flug.zeiten).font(.subheadline).foregroundStyle(Farbe.leise)
            Spacer(minLength: 0)
            if imPlan {
                HauptAktion(titel: "Im Tagesplan zeigen", symbol: "calendar", aktion: zeigen)
            }
        }
        .padding(20)
        .bereich()
    }

    private func stadt(_ f: Flughafen?) -> String {
        guard let f else { return "?" }
        return f.stadt.isEmpty ? f.name : f.stadt
    }
}
