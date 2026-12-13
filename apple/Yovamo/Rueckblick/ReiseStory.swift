import SwiftUI
import YovamoKern

/// Reise als Story (19-start-rueckblick.js `trsSlides`/`trsHTML`): Folien laufen von selbst weiter, Fotos im Mittelpunkt.
/// Rechts tippen = weiter, links = zurück, halten = Pause, nach unten wischen schließt (BEWEGUNG.md 7.2).
/// Nur die aktuelle Folie wird gezeigt, das nächste Foto vorgeladen (Speicher am iPhone).
struct ReiseStory: View {
    let rb: ReiseRueckblick
    let mitreisende: [String]
    let beobachter: Bool
    /// „Als PDF sichern“ am Ende
    let pdf: () -> Void

    @Environment(\.dismiss) private var schliessen
    @State private var index = 0
    @State private var lauf: Double = 0
    @State private var pause = false
    @State private var zug: CGSize = .zero
    @State private var bilder: [String: UIImage] = [:]

    private var folien: [ReiseRueckblick.Folie] { rb.folien }
    private var reise: Reise { rb.reise }
    private var folie: ReiseRueckblick.Folie? { folien.indices.contains(index) ? folien[index] : nil }

    var body: some View {
        let fs = folien
        GeometryReader { geo in
            let fortschritt = min(1, max(0, zug.height) / 420)
            ZStack {
                Color.black.opacity(1 - fortschritt * 0.9).ignoresSafeArea()
                ZStack {
                    if let f = folie { inhalt(f, groesse: geo.size).id(f.id).transition(.opacity) }
                    tippflaechen
                    kopfleiste(fs.count)
                        .opacity(pause ? 0 : 1)
                        .animation(.easeOut(duration: 0.2), value: pause)
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .clipShape(RoundedRectangle(cornerRadius: zug == .zero ? 0 : 28))
                .scaleEffect(1 - fortschritt * 0.35)
                .offset(zug)
            }
            .simultaneousGesture(
                DragGesture(minimumDistance: 14)
                    .onChanged { g in
                        guard zug != .zero || (g.translation.height > 0 && abs(g.translation.height) > abs(g.translation.width) * 1.3) else { return }
                        zug = g.translation
                        pause = true
                    }
                    .onEnded { g in
                        guard zug != .zero else { return }
                        if g.translation.height > geo.size.height * 0.22 || g.predictedEndTranslation.height > geo.size.height * 0.6 {
                            withAnimation(.easeOut(duration: 0.22)) { zug = CGSize(width: g.translation.width, height: geo.size.height) }
                            schliessen()
                        } else {
                            withAnimation(.spring(response: 0.35, dampingFraction: 0.86)) { zug = .zero }
                            pause = false
                        }
                    }
            )
        }
        .ignoresSafeArea()
        .presentationBackground(.clear)
        .statusBarHidden()
        .task(id: index) { await laufen() }
    }

    // MARK: Ablauf

    private func laufen() async {
        lauf = 0
        guard let f = folie else { return }
        await laden(f)
        if folien.indices.contains(index + 1) { await laden(folien[index + 1]) }
        guard f.dauer > 0 else { return }
        while !Task.isCancelled && lauf < 1 {
            try? await Task.sleep(for: .milliseconds(50))
            if !pause { lauf = min(1, lauf + 0.05 / f.dauer) }
        }
        if !Task.isCancelled && lauf >= 1 { schritt(1) }
    }

    private func schritt(_ d: Int) {
        let n = index + d
        guard n >= 0 else { lauf = 0; return }
        guard n < folien.count else { return }
        withAnimation(.easeOut(duration: 0.25)) { index = n }
    }

    private func fotoId(_ f: ReiseRueckblick.Folie) -> String? {
        switch f {
        case .titel(let p): return p
        case .tag(_, let p): return p
        case .foto(_, _, let p): return p
        default: return nil
        }
    }

    private func laden(_ f: ReiseRueckblick.Folie) async {
        var ids = fotoId(f).map { [$0] } ?? []
        if case .lieblinge = f { ids = rb.lieblinge.prefix(5).compactMap { reise.fotos($0.ort.id).first } }
        for id in ids where bilder[id] == nil {
            if let b = await FotoLader.shared.bild(reise: reise.id, foto: id) { bilder[id] = b }
        }
        // Speicher: nur Bilder um die aktuelle Folie behalten
        let nah = Set(folien.indices.filter { abs($0 - index) <= 1 }.compactMap { fotoId(folien[$0]) })
            .union(rb.lieblinge.prefix(5).compactMap { reise.fotos($0.ort.id).first })
        for k in bilder.keys where !nah.contains(k) { bilder[k] = nil }
    }

    // MARK: Oberfläche

    private var tippflaechen: some View {
        HStack(spacing: 0) {
            Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity).onTapGesture { schritt(-1) }
            Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity).onTapGesture { schritt(1) }
            Color.clear.contentShape(Rectangle()).frame(maxWidth: .infinity).onTapGesture { schritt(1) }
        }
        .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 12, perform: {}, onPressingChanged: { pause = $0 })
        .accessibilityElement()
        .accessibilityLabel("Reise-Story")
        .accessibilityAction(named: "Weiter") { schritt(1) }
        .accessibilityAction(named: "Zurück") { schritt(-1) }
    }

    private func kopfleiste(_ n: Int) -> some View {
        VStack(spacing: 10) {
            HStack(spacing: 4) {
                ForEach(0..<n, id: \.self) { i in
                    GeometryReader { g in
                        Capsule().fill(.white.opacity(0.35))
                            .overlay(alignment: .leading) {
                                Capsule().fill(.white).frame(width: g.size.width * (i < index ? 1 : i == index ? lauf : 0))
                            }
                    }
                    .frame(height: 2.5)
                }
            }
            HStack {
                Spacer()
                Button(role: .close) { schliessen() }.buttonStyle(.glass)
            }
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.top, 56)
        .foregroundStyle(.white)
    }

    private func hintergrund(_ foto: String?, farbe: Color) -> some View {
        ZStack {
            if let foto, let b = bilder[foto] {
                Image(uiImage: b).resizable().scaledToFill()
                LinearGradient(colors: [.black.opacity(0.25), .clear, .black.opacity(0.7)], startPoint: .top, endPoint: .bottom)
            } else {
                LinearGradient(colors: [farbe.opacity(0.9), Color(white: 0.08)], startPoint: .topLeading, endPoint: .bottomTrailing)
            }
        }
        .ignoresSafeArea()
    }

    private func kicker(_ t: String, _ c: Color = .white) -> some View {
        HStack(spacing: 7) {
            Circle().fill(c).frame(width: 7, height: 7).shadow(color: c, radius: 6)
            Text(t).font(.system(size: 13, weight: .semibold)).textCase(.uppercase).opacity(0.9)
        }
    }

    @ViewBuilder
    private func inhalt(_ f: ReiseRueckblick.Folie, groesse: CGSize) -> some View {
        let z = rb.zahlen
        switch f {
        case .titel(let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto, farbe: Farbe.akzent)
                VStack(alignment: .leading, spacing: 8) {
                    kicker(beobachter ? "Die Reise" : "Eure Reise")
                    Text(reise.name.isEmpty ? "Reise" : reise.name).font(.system(size: 52, weight: .heavy)).lineLimit(3).minimumScaleFactor(0.5)
                    Text(rb.zeitraum).font(.system(size: 19, weight: .medium))
                    if !mitreisende.isEmpty { Text("mit " + mitreisende.joined(separator: ", ")).font(.system(size: 16)).opacity(0.85) }
                }
                .padding(24).padding(.bottom, 50)
            }
            .foregroundStyle(.white)
        case .zahlen:
            ZStack(alignment: .topLeading) {
                hintergrund(nil, farbe: Farbe.akzent)
                VStack(alignment: .leading, spacing: 6) {
                    kicker("In Zahlen")
                    Text("\(z.tage)").font(.system(size: 96, weight: .heavy))
                    Text(z.tage == 1 ? "Tag unterwegs" : "Tage unterwegs").font(.system(size: 20, weight: .medium)).opacity(0.8)
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        zahl("\(z.orte)", z.orte == 1 ? "besuchter Ort" : "besuchte Orte")
                        zahl(z.km > 0 ? "≈ \(z.km.formatted()) km" : "–", "unterwegs")
                        zahl("\(z.fotos)", z.fotos == 1 ? "Foto" : "Fotos")
                        if z.fluege > 0 { zahl("\(z.fluege)", (z.fluege == 1 ? "Flug · " : "Flüge · ") + "\(z.flugKm.formatted()) km") }
                        else { zahl("\(z.ziele)", z.ziele == 1 ? "Ziel" : "Ziele") }
                        zahl("\(z.lieblinge)", z.lieblinge == 1 ? "Lieblingsort" : "Lieblingsorte")
                        zahl("\(max(1, reise.planZiele.count))", reise.planZiele.count > 1 ? "Ziele" : "Ziel")
                    }
                    .padding(.top, 18)
                    if z.km > 0 { Text("km geschätzt aus den besuchten Orten").font(.system(size: 13)).opacity(0.7).padding(.top, 12) }
                }
                .padding(24).padding(.top, 110)
            }
            .foregroundStyle(.white)
        case .route(let punkte, let tage):
            ZStack(alignment: .bottomLeading) {
                hintergrund(nil, farbe: Farbe.akzent)
                RouteSkizze(jeTag: rb.routeJeTag)
                    .padding(.horizontal, 30)
                    .padding(.top, 120).padding(.bottom, 200)
                VStack(alignment: .leading, spacing: 8) {
                    kicker(beobachter ? "Die Route" : "Eure Route")
                    Text("\(tage == 1 ? "1 Tag" : "\(tage) Tage"), \(z.orte == 1 ? "1 Ort" : "\(z.orte) Orte")").font(.system(size: 26, weight: .bold))
                    let fl = reise.fluege.filter { $0.von != nil && $0.nach != nil }
                    if !fl.isEmpty {
                        Text(fl.map { "Flug \($0.von?.code ?? "") → \($0.nach?.code ?? "")" }.joined(separator: " · "))
                            .font(.system(size: 14, weight: .medium)).padding(.horizontal, 10).padding(.vertical, 6)
                            .glassEffect(.regular, in: Capsule())
                    }
                    Text("\(punkte.count) Stationen").font(.system(size: 13)).opacity(0.7)
                }
                .padding(24).padding(.bottom, 50)
            }
            .foregroundStyle(.white)
        case .tag(let t, let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto, farbe: Farbe.tag(t.tag.nummer))
                VStack(alignment: .leading, spacing: 10) {
                    kicker("Tag \(t.tag.nummer) · \(ReiseRueckblick.tagTitel(t.tag.schluessel))", Farbe.tag(t.tag.nummer))
                    Text(tagName(t)).font(.system(size: 44, weight: .heavy)).lineLimit(3).minimumScaleFactor(0.5)
                    if let hl = t.highlight {
                        HStack(spacing: 10) {
                            Image(systemName: "star.fill").foregroundStyle(.yellow)
                            VStack(alignment: .leading, spacing: 0) {
                                Text(hl).font(.system(size: 15, weight: .semibold))
                                Text("Highlight des Tages").font(.system(size: 12)).opacity(0.8)
                            }
                        }
                        .padding(.horizontal, 12).padding(.vertical, 8)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
                    }
                }
                .padding(24).padding(.bottom, 50)
            }
            .foregroundStyle(.white)
        case .foto(let t, let ort, let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto, farbe: Farbe.tag(t.tag.nummer))
                VStack(alignment: .leading, spacing: 2) {
                    Text(reise.orte[ort]?.name ?? "").font(.system(size: 20, weight: .bold))
                    Text("Tag \(t.tag.nummer) · \(ReiseRueckblick.tagTitel(t.tag.schluessel))").font(.system(size: 13)).opacity(0.85)
                }
                .shadow(color: .black.opacity(0.5), radius: 6, y: 1)
                .padding(24).padding(.bottom, 40)
            }
            .foregroundStyle(.white)
        case .lieblinge:
            ZStack(alignment: .topLeading) {
                hintergrund(nil, farbe: Color(red: 0.55, green: 0.45, blue: 0.15))
                VStack(alignment: .leading, spacing: 10) {
                    kicker(beobachter ? "Lieblingsorte" : "Eure Lieblingsorte", .yellow)
                    ForEach(Array(rb.lieblinge.prefix(5)), id: \.ort.id) { l in
                        HStack(spacing: 12) {
                            Group {
                                if let f = reise.fotos(l.ort.id).first, let b = bilder[f] { Image(uiImage: b).resizable().scaledToFill() }
                                else { Image(systemName: Kategorie.symbol(l.ort)).frame(maxWidth: .infinity, maxHeight: .infinity).background(.white.opacity(0.15)) }
                            }
                            .frame(width: 48, height: 48).clipShape(RoundedRectangle(cornerRadius: 12))
                            VStack(alignment: .leading, spacing: 1) {
                                Text(l.ort.name).font(.system(size: 16, weight: .semibold))
                                if let k = KategorieName.text(l.ort) { Text(k).font(.system(size: 12.5)).opacity(0.8) }
                            }
                            Spacer()
                            Text(Bewertung.name(l.stufe) ?? "").font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 9).padding(.vertical, 4).background(.white.opacity(0.2), in: Capsule())
                        }
                        .padding(10)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18))
                    }
                    if rb.lieblinge.count > 5 { Text("+ \(rb.lieblinge.count - 5) weitere").font(.system(size: 14)).opacity(0.8) }
                }
                .padding(24).padding(.top, 110)
            }
            .foregroundStyle(.white)
        case .ende:
            ZStack {
                hintergrund(nil, farbe: Color(red: 0.2, green: 0.5, blue: 0.35))
                VStack(spacing: 14) {
                    kicker("Ende der Reise", .green)
                    Text(reise.name.isEmpty ? "Reise" : reise.name).font(.system(size: 30, weight: .heavy)).multilineTextAlignment(.center)
                    VStack(spacing: 10) {
                        if !beobachter {
                            Button { pdf() } label: { Text("Als PDF sichern").frame(maxWidth: .infinity) }
                                .buttonStyle(.glass).controlSize(.large)
                        }
                        Button { withAnimation(.easeOut(duration: 0.25)) { index = 0 } } label: { Text("Nochmal ansehen").frame(maxWidth: .infinity) }
                            .buttonStyle(.glass).controlSize(.large)
                        Button { schliessen() } label: { Text("Zum Rückblick").frame(maxWidth: .infinity) }
                            .buttonStyle(.glassProminent).controlSize(.large)
                    }
                    .padding(.top, 20)
                }
                .padding(28)
            }
            .foregroundStyle(.white)
        }
    }

    private func zahl(_ b: String, _ l: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(b).font(.system(size: 22, weight: .bold)).lineLimit(1).minimumScaleFactor(0.6)
            Text(l).font(.system(size: 12.5)).opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 16))
    }

    /// Ziel des Tages (bei mehreren), sonst Highlight, sonst erste Station (`trsHTML` day)
    private func tagName(_ t: TagesRueckblick) -> String {
        if reise.planZiele.count > 1, let zid = reise.tagZiel[t.tag.schluessel],
           let z = reise.planZiele.first(where: { $0.gespeicherteId == zid }) { return z.name }
        return t.highlight ?? t.stationen.first?.ort.name ?? "Tag \(t.tag.nummer)"
    }
}

/// Route als Skizze ohne Kartenkacheln (`pdfRoute`/Story-Route): je Tag eine Linie in der Tagesfarbe, Punkte mit weißem Rand.
/// Zeichnet nur aus Werten (Canvas läuft im Hintergrund-Zeichner, README Swift-6-Falle).
struct RouteSkizze: View {
    let jeTag: [(tag: Tag, punkte: [Lage])]

    var body: some View {
        let linien = jeTag.map { (punkte: $0.punkte, farbe: Farbe.tag($0.tag.nummer)) }
        Canvas { ctx, groesse in
            RouteSkizze.zeichnen(ctx, groesse, linien)
        }
    }

    nonisolated static func zeichnen(_ ctx: GraphicsContext, _ g: CGSize, _ linien: [(punkte: [Lage], farbe: Color)]) {
        let alle = linien.flatMap(\.punkte)
        guard alle.count > 1, let la0 = alle.map(\.breite).min(), let la1 = alle.map(\.breite).max(),
              let lo0 = alle.map(\.laenge).min(), let lo1 = alle.map(\.laenge).max() else { return }
        let kx = cos((la0 + la1) / 2 * .pi / 180)
        let w = max(1e-4, (lo1 - lo0) * kx), h = max(1e-4, la1 - la0)
        let sc = min((g.width - 24) / w, (g.height - 24) / h)
        func p(_ l: Lage) -> CGPoint {
            CGPoint(x: g.width / 2 + (l.laenge - (lo0 + lo1) / 2) * kx * sc, y: g.height / 2 - (l.breite - (la0 + la1) / 2) * sc)
        }
        for l in linien where l.punkte.count > 1 {
            var weg = Path()
            weg.move(to: p(l.punkte[0]))
            for x in l.punkte.dropFirst() { weg.addLine(to: p(x)) }
            ctx.stroke(weg, with: .color(l.farbe), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
        }
        for l in linien {
            for x in l.punkte {
                let q = p(x)
                let r = CGRect(x: q.x - 4.5, y: q.y - 4.5, width: 9, height: 9)
                ctx.fill(Path(ellipseIn: r), with: .color(l.farbe))
                ctx.stroke(Path(ellipseIn: r), with: .color(.white), lineWidth: 1.4)
            }
        }
    }
}
