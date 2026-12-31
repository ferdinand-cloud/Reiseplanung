import SwiftUI
import Observation
import YovamoKern

// Zuständig: Thread „Reisepass Pass-Leiste“ (apple/ZUSTAENDIGKEIT.md).
// Reisepass mit Weltkugel (Ferdinand 21.12.2026, Runde 2 Variante 3 „Pass-Leiste mit Vollansicht“; Web: 09q-reisepass-kugel.js, v1258).
// Im Reiter Reisen eine schmale Zeile (kleine Kugel, „n Stempel · m Länder“, drei neueste Siegel). Tipp öffnet den Reisepass
// bildschirmfüllend auf Dunkel: große Kugel (bereiste Länder grün), Zahlen, Raster aller Siegel; Tipp auf ein Siegel dreht die Kugel
// zum Ziel und zeigt die Reise mit „Reise öffnen“. Ersetzt im eigenen Profil die Stempel je Land (fremde Profile behalten sie).

/// Länderumrisse auf der Einheitskugel, einmal geladen (laender.json im Bündel)
@MainActor
@Observable
final class PassKugelDaten {
    static let shared = PassKugelDaten()
    private(set) var laender: [(cc: String, ringe: [[SIMD3<Double>]])] = []
    @ObservationIgnored private var laedt = false
    private init() {}

    func laden() {
        guard laender.isEmpty, !laedt, let url = Bundle.main.url(forResource: "laender", withExtension: "json") else { return }
        laedt = true
        Task {
            laender = await Task.detached(priority: .userInitiated) { () -> [(cc: String, ringe: [[SIMD3<Double>]])] in
                guard let d = try? Data(contentsOf: url), let k = try? LaenderKarte(geojson: d) else { return [] }
                return k.kugelJeLand()
            }.value
            laedt = false
        }
    }
}

/// Gezeichnete Kugel (orthografisch). `laenge`/`breite`: Stelle, die vorn liegt.
struct PassKugel: View {
    let laenge: Double
    let breite: Double
    let bereist: Set<String>
    var punkte: [PassSiegel] = []
    var gewaehlt: String?
    var klein = false
    private var daten: PassKugelDaten { PassKugelDaten.shared }

    var body: some View {
        Canvas { ctx, g in
            Self.zeichnen(&ctx, g, laender: daten.laender, bereist: bereist, punkte: punkte, gewaehlt: gewaehlt, laenge: laenge, breite: breite, klein: klein)
        }
        .onAppear { daten.laden() }
    }

    /// Kugelpunkt drehen: um die Achse (Länge nach vorn), dann um die Breite kippen (Breite nach vorn)
    nonisolated static func drehen(_ p: SIMD3<Double>, _ sl: Double, _ cl: Double, _ sb: Double, _ cb: Double) -> SIMD3<Double> {
        let x = p.x * cl - p.z * sl, z = p.x * sl + p.z * cl
        return SIMD3(x, p.y * cb - z * sb, p.y * sb + z * cb)
    }

    nonisolated static func zeichnen(_ ctx: inout GraphicsContext, _ g: CGSize, laender: [(cc: String, ringe: [[SIMD3<Double>]])], bereist: Set<String>,
                                     punkte: [PassSiegel], gewaehlt: String?, laenge: Double, breite: Double, klein: Bool) {
        let r = min(g.width, g.height) / 2 - (klein ? 0.5 : 3)
        guard r > 4 else { return }
        let m = CGPoint(x: g.width / 2, y: g.height / 2)
        let kugel = Path(ellipseIn: CGRect(x: m.x - r, y: m.y - r, width: 2 * r, height: 2 * r))
        ctx.fill(kugel, with: .radialGradient(Gradient(colors: [Color(hex: 0x2E5372), Color(hex: 0x11263A)]),
                                              center: CGPoint(x: m.x - r * 0.35, y: m.y - r * 0.4), startRadius: r * 0.1, endRadius: r))
        let l = laenge * .pi / 180, b = breite * .pi / 180
        let sl = sin(l), cl = cos(l), sb = sin(b), cb = cos(b)
        var an = Path(), aus = Path()
        for land in laender {
            var flaeche = Path()
            for ring in land.ringe {
                var linie: [CGPoint] = []
                linie.reserveCapacity(ring.count)
                var vorn = false
                for p in ring {
                    var q = drehen(p, sl, cl, sb, cb)
                    if q.z < 0 {   // hinter dem Horizont: auf den Rand legen, so schließt die Fläche sauber
                        let n = max(1e-6, (q.x * q.x + q.y * q.y).squareRoot())
                        q.x /= n; q.y /= n
                    } else { vorn = true }
                    linie.append(CGPoint(x: m.x + q.x * r, y: m.y - q.y * r))
                }
                if vorn { flaeche.addLines(linie); flaeche.closeSubpath() }
            }
            if bereist.contains(land.cc) { an.addPath(flaeche) } else { aus.addPath(flaeche) }
        }
        ctx.fill(aus, with: .color(Color(hex: 0xA0BED7).opacity(0.22)))
        ctx.fill(an, with: .color(Color(hex: 0x7ED6A1)))
        if !klein {
            ctx.stroke(aus, with: .color(Color(hex: 0xBED7EB).opacity(0.16)), lineWidth: 0.6)
            ctx.stroke(an, with: .color(Color(hex: 0xD2FFE1).opacity(0.55)), lineWidth: 0.6)
        }
        ctx.fill(kugel, with: .radialGradient(Gradient(stops: [.init(color: .white.opacity(0.16), location: 0), .init(color: .clear, location: 0.55),
                                                               .init(color: .black.opacity(0.28), location: 1)]),
                                              center: CGPoint(x: m.x - r * 0.4, y: m.y - r * 0.5), startRadius: r * 0.05, endRadius: r * 1.02))
        if !klein { ctx.stroke(kugel, with: .color(Color(hex: 0xAACDE6).opacity(0.35)), lineWidth: 1) }
        for p in punkte {
            let q = drehen(LaenderKarte.kugelPunkt(breite: p.breite, laenge: p.laenge), sl, cl, sb, cb)
            guard q.z > 0.02 else { continue }
            let o = CGPoint(x: m.x + q.x * r, y: m.y - q.y * r), s = p.reise == gewaehlt
            func kreis(_ d: CGFloat) -> Path { Path(ellipseIn: CGRect(x: o.x - d / 2, y: o.y - d / 2, width: d, height: d)) }
            ctx.fill(kreis(s ? 11 : 6.5), with: .color(.white))
            if s {
                ctx.stroke(kreis(26), with: .color(.white.opacity(0.75)), lineWidth: 2)
                ctx.stroke(kreis(44), with: .color(.white.opacity(0.3)), lineWidth: 2)
            }
        }
    }
}

/// Siegel: gewellter weißer Rand um das runde Titelbild (`ppSiegel`)
struct PassSiegelBild: View {
    let reise: ReiseKopf?
    let siegel: PassSiegel
    var groesse: CGFloat = 64
    var an = false

    var body: some View {
        ZStack {
            Welle().fill(an ? Color(hex: 0x9CC6DD) : .white).shadow(color: .black.opacity(0.18), radius: 1, y: 1)
            Group {
                if let reise { ReiseBildKreis(reise: reise, groesse: groesse * 0.82) }
                else { Circle().fill(Color(hex: 0x8DA4D0)).frame(width: groesse * 0.82, height: groesse * 0.82) }
            }
        }
        .frame(width: groesse, height: groesse)
        .scaleEffect(an ? 1.06 : 1)
        .accessibilityHidden(true)
    }

    nonisolated struct Welle: Shape {
        func path(in r: CGRect) -> Path {
            var p = Path()
            let n = 22, c = CGPoint(x: r.midX, y: r.midY), aussen = min(r.width, r.height) / 2
            for i in 0...(n * 2) {
                let a = Double.pi * 2 * Double(i) / Double(n * 2) - .pi / 2, rr = i % 2 == 1 ? aussen * 0.92 : aussen
                let q = CGPoint(x: c.x + rr * cos(a), y: c.y + rr * sin(a))
                if i == 0 { p.move(to: q) } else { p.addLine(to: q) }
            }
            p.closeSubpath()
            return p
        }
    }
}

/// Zeile im Reiter Reisen (`ppLeisteHTML`)
struct PassLeiste: View {
    let siegel: [PassSiegel]
    let koepfe: [ReiseKopf]
    let oeffnen: (ReiseKopf) -> Void
    let nachtragen: () -> Void
    let zurKarte: () -> Void
    @State private var offen = false

    var body: some View {
        if !siegel.isEmpty {
            let nl = PassSiegel.laender(siegel), mehr = siegel.count - 3
            Button { offen = true } label: {
                HStack(spacing: 10) {
                    PassKugel(laenge: siegel[0].laenge, breite: PassSiegel.drehung(breite: siegel[0].breite, laenge: 0, kappe: 50).breite,
                              bereist: PassSiegel.bereist(siegel), klein: true)
                        .frame(width: 44, height: 44)
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Reisepass").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                        Text("\(siegel.count) Stempel · \(nl) \(nl == 1 ? "Land" : "Länder")").font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
                    }
                    .fixedSize()
                    Spacer(minLength: 4)
                    HStack(spacing: -9) {
                        ForEach(siegel.prefix(3)) { s in PassSiegelBild(reise: kopf(s), siegel: s, groesse: 32) }
                    }
                    if mehr > 0 { Text("+\(mehr)").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.akzent) }
                    Image(systemName: "chevron.right").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .padding(.vertical, 10).padding(.leading, 10).padding(.trailing, 12)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .shadow(color: .black.opacity(0.05), radius: 7, y: 2)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Reisepass: \(siegel.count) Stempel, \(nl) \(nl == 1 ? "Land" : "Länder")")
            .accessibilityHint("Öffnet den Reisepass mit Weltkugel")
            .accessibilityIdentifier("reisepass-leiste")
            .fullScreenCover(isPresented: $offen) {
                ReisepassVoll(siegel: siegel, koepfe: koepfe,
                              oeffnen: { k in offen = false; Task { try? await Task.sleep(for: .milliseconds(450)); oeffnen(k) } },
                              nachtragen: { offen = false; Task { try? await Task.sleep(for: .milliseconds(450)); nachtragen() } },
                              zurKarte: { offen = false; zurKarte() })
            }
        }
    }

    private func kopf(_ s: PassSiegel) -> ReiseKopf? { koepfe.first { $0.id == s.reise } }
}

/// Vollansicht (`ppOpen`): dunkel, bildschirmfüllend von unten; × oder nach unten wegwischen schließt
struct ReisepassVoll: View {
    let siegel: [PassSiegel]
    let koepfe: [ReiseKopf]
    let oeffnen: (ReiseKopf) -> Void
    let nachtragen: () -> Void
    let zurKarte: () -> Void
    @Environment(\.dismiss) private var schliessen
    @Environment(\.accessibilityReduceMotion) private var ruhig
    @State private var lage: (laenge: Double, breite: Double) = (0, 0)
    @State private var flug: (von: (Double, Double), nach: (Double, Double), beginn: Date)?
    @State private var ziehStart: (Double, Double)?
    @State private var gewaehlt: String?
    @State private var wisch: CGFloat = 0

    var body: some View {
        let bereist = PassSiegel.bereist(siegel)
        VStack(spacing: 0) {
            kopfzeile
            ScrollView {
                VStack(spacing: 0) {
                    kugel(bereist)
                    if let g = gewaehlt, let s = siegel.first(where: { $0.reise == g }) { info(s).transition(.opacity.combined(with: .offset(y: 6))) }
                    zahlen.padding(.top, 14).padding(.bottom, 18)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 70), spacing: 8)], spacing: 14) {
                        ForEach(siegel) { s in siegelKnopf(s) }
                        Button(action: nachtragen) {
                            VStack(spacing: 3) {
                                Circle().strokeBorder(.white.opacity(0.45), style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                                    .overlay { Image(systemName: "plus").font(.system(size: 20, weight: .regular)).foregroundStyle(.white) }
                                    .frame(width: 60, height: 60).padding(2)
                                Text("Nachtragen").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                                Text(" ").font(.system(size: 11))
                            }
                            .frame(maxWidth: .infinity)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Button(action: zurKarte) {
                        Label("Weltkarte mit allen Orten", systemImage: "globe")
                            .font(.system(size: 15, weight: .semibold)).foregroundStyle(.white)
                            .frame(maxWidth: .infinity).padding(.vertical, 13)
                            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).strokeBorder(.white.opacity(0.16)))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 22)
                }
                .padding(.horizontal, 18).padding(.bottom, 24)
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
        }
        .foregroundStyle(Color(hex: 0xF2F6FA))
        .background(LinearGradient(colors: [Color(hex: 0x14283B), Color(hex: 0x0C1A28)], startPoint: .top, endPoint: .bottom).ignoresSafeArea())
        .offset(y: wisch)
        .preferredColorScheme(.dark)
        .onAppear {
            PassKugelDaten.shared.laden()
            if let s = siegel.first { lage = PassSiegel.drehung(breite: s.breite, laenge: s.laenge, kappe: 50) }
        }
        .accessibilityAction(.escape) { schliessen() }
    }

    /// Kopf: × links, Titel mittig; hier angesetzt lässt sich die Ansicht nach unten wegwischen (BEWEGUNG 7 Nr. 19)
    private var kopfzeile: some View {
        ZStack {
            Text("Reisepass").font(.system(size: 17, weight: .semibold))
            HStack {
                Button { schliessen() } label: {
                    Image(systemName: "xmark").font(.system(size: 14, weight: .semibold))
                        .frame(width: 40, height: 40).background(.white.opacity(0.12), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Schließen")
                .accessibilityIdentifier("reisepass-zu")
                Spacer()
            }
        }
        .padding(.horizontal, 12).padding(.top, 8).padding(.bottom, 6)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 8)
            .onChanged { w in wisch = max(0, w.translation.height) }
            .onEnded { w in
                if w.translation.height > 110 || w.predictedEndTranslation.height > 260 { schliessen() }
                else { withAnimation(.spring(duration: 0.35, bounce: 0)) { wisch = 0 } }
            })
    }

    private func kugel(_ bereist: Set<String>) -> some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: flug == nil)) { zeit in
            let p = aktuell(zeit.date)
            PassKugel(laenge: p.0, breite: p.1, bereist: bereist, punkte: siegel, gewaehlt: gewaehlt)
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 360)
        .padding(.top, 6)
        .contentShape(Circle())
        .gesture(DragGesture(minimumDistance: 2)
            .onChanged { w in
                if ziehStart == nil { ziehStart = (lage.laenge, lage.breite); flug = nil }
                let k = 180 / 320.0, s = ziehStart ?? (0, 0)
                lage = (s.0 - w.translation.width * k, max(-70, min(70, s.1 + w.translation.height * k)))
            }
            .onEnded { _ in ziehStart = nil })
        .accessibilityElement()
        .accessibilityLabel("Weltkugel mit deinen bereisten Ländern")
        .accessibilityIdentifier("reisepass-kugel")
    }

    /// Lage der Kugel zu einem Zeitpunkt: während des Flugs 0,9 s ease-out kubisch, kürzester Weg
    private func aktuell(_ jetzt: Date) -> (Double, Double) {
        guard let f = flug else { return (lage.laenge, lage.breite) }
        let k = min(1, jetzt.timeIntervalSince(f.beginn) / 0.9), e = 1 - pow(1 - k, 3)
        let d = PassSiegel.kuerzester(von: f.von.0, nach: f.nach.0)
        let p = (f.von.0 + d * e, f.von.1 + (f.nach.1 - f.von.1) * e)
        if k >= 1 { Task { @MainActor in if flug?.beginn == f.beginn { lage = (f.nach.0, f.nach.1); flug = nil } } }
        return p
    }

    private func waehlen(_ s: PassSiegel) {
        withAnimation(.easeOut(duration: 0.3)) { gewaehlt = s.reise }
        let z = PassSiegel.drehung(breite: s.breite, laenge: s.laenge)
        let von = aktuell(.now)
        if ruhig { flug = nil; lage = z } else { lage = (von.0, von.1); flug = (von: von, nach: (z.laenge, z.breite), beginn: .now) }
    }

    private func siegelKnopf(_ s: PassSiegel) -> some View {
        Button { waehlen(s) } label: {
            VStack(spacing: 3) {
                PassSiegelBild(reise: koepfe.first { $0.id == s.reise }, siegel: s, an: gewaehlt == s.reise)
                Text(s.ort).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(s.monatJahr).font(.system(size: 11)).foregroundStyle(.white.opacity(0.6))
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(s.ort), \(s.monatJahr)")
        .accessibilityAddTraits(gewaehlt == s.reise ? .isSelected : [])
        .accessibilityIdentifier("siegel-\(s.reise)")
    }

    private func info(_ s: PassSiegel) -> some View {
        let k = koepfe.first { $0.id == s.reise }, t = k.map(Self.tage) ?? 0
        let zr = k.map(reiseZeitKurz).flatMap { $0.isEmpty ? nil : $0 } ?? s.monatJahr
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(s.ort + (s.cc.isEmpty ? "" : " · " + LaenderDienst.name(s.cc) + " " + EigeneWeltkarte.flagge(s.cc)))
                    .font(.system(size: 16, weight: .semibold)).lineLimit(1)
                Text([zr, t > 0 ? "\(t) \(t == 1 ? "Tag" : "Tage")" : ""].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(.system(size: 13)).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength: 0)
            if let k {
                Button("Reise öffnen") { oeffnen(k) }
                    .font(.system(size: 15, weight: .semibold)).foregroundStyle(Color(hex: 0x0C1A28))
                    .padding(.horizontal, 16).padding(.vertical, 9)
                    .background(Color(hex: 0x9CC6DD), in: Capsule())
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("reisepass-oeffnen")
            }
        }
        .padding(.vertical, 12).padding(.leading, 16).padding(.trailing, 12)
        .background(.white.opacity(0.1), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.top, 10)
        .accessibilityElement(children: .contain)
    }

    private var zahlen: some View {
        let nl = PassSiegel.laender(siegel), tage = siegel.compactMap { s in koepfe.first { $0.id == s.reise } }.map(Self.tage).reduce(0, +)
        return HStack(spacing: 0) {
            zahl("\(nl)", nl == 1 ? "Land" : "Länder")
            Divider().overlay(.white.opacity(0.12))
            zahl("\(siegel.count)", siegel.count == 1 ? "Reise" : "Reisen")
            Divider().overlay(.white.opacity(0.12))
            zahl(EigeneWeltkarte.zahl(Double(tage)), tage == 1 ? "Tag" : "Tage")
        }
        .fixedSize()
        .background(.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .accessibilityElement(children: .combine)
    }

    private func zahl(_ w: String, _ n: String) -> some View {
        VStack(spacing: 1) {
            Text(w).font(.system(size: 19, weight: .bold)).monospacedDigit()
            Text(n).font(.system(size: 12)).foregroundStyle(.white.opacity(0.65))
        }
        .padding(.vertical, 8).padding(.horizontal, 18)
    }

    /// Tage einer Reise bis heute (laufende Reise: nur bisherige Tage), wie `ppTrips`
    static func tage(_ k: ReiseKopf) -> Int {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        guard let a = f.date(from: k.start), let b = f.date(from: k.ende) else { return 0 }
        let h = f.date(from: heuteSchluessel()) ?? b
        let bis = min(b, h)
        guard bis >= a else { return 0 }
        return (Calendar(identifier: .gregorian).dateComponents([.day], from: a, to: bis).day ?? 0) + 1
    }
}
