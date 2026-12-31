import SwiftUI
import YovamoKern

/// Reise als Story, Aufbau wie die Web-App (19-start-rueckblick.js `trsSlides`/`trsHTML`): oben Fortschrittsbalken,
/// darunter Kreis mit Kürzel, „Reise-Story · Name“, „1 / 8“ und ×; Folien laufen von selbst weiter.
/// Links (30 %) tippen = zurück, sonst weiter, halten = Pause (Pause-Zeichen in der Mitte), nach unten wischen schließt.
/// Nur die aktuelle Folie wird gezeigt, das nächste Foto vorgeladen (Speicher am iPhone).
struct ReiseStory: View {
    let rb: ReiseRueckblick
    let mitreisende: [String]
    let beobachter: Bool
    /// „Als PDF sichern“ am Ende
    let pdf: () -> Void

    /// nur für den Bildvergleich: Startfolie, angehalten
    var start = 0
    var angehalten = false
    /// „Tag ansehen“ (Tagesrückblick darüber)
    var tagOeffnen: ((String) -> Void)? = nil

    @Environment(\.dismiss) private var schliessen
    @State private var index = 0
    @State private var lauf: Double = 0
    @State private var pause = false
    @State private var zug: CGSize = .zero
    @State private var bilder: [String: UIImage] = [:]

    private var folien: [ReiseRueckblick.Folie] { rb.folien }
    private var reise: Reise { rb.reise }
    /// „lenas“ für Beobachter (Web trsWhose, 16.12.2026)
    private var wessen: String? { Mitverfolgen.wessen(ProfilLader.shared.name(rb.besitzer)) }
    private var folie: ReiseRueckblick.Folie? { folien.indices.contains(index) ? folien[index] : nil }

    var body: some View {
        let fs = folien
        // äußerer Leser nur für den Abstand unter Statusleiste/Dynamic Island (Kopfleiste darf nicht darunter liegen)
        GeometryReader { aussen in
        GeometryReader { geo in
            let fortschritt = min(1, max(0, zug.height) / 420)
            ZStack {
                Color.black.opacity(1 - fortschritt * 0.9).ignoresSafeArea()
                ZStack {
                    if let f = folie { inhalt(f, groesse: geo.size).id(f.id).transition(.opacity) }
                    kopfleiste(fs.count, oben: aussen.safeAreaInsets.top)
                    if pause && zug == .zero {
                        Image(systemName: "pause.fill").font(.system(size: 22)).foregroundStyle(.white)
                            .frame(width: 64, height: 64).background(.black.opacity(0.35), in: Circle())
                            .allowsHitTesting(false).transition(.opacity)
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                // Tippen links (30 %) = zurück, sonst weiter; Knöpfe der Folien gehen vor
                .contentShape(Rectangle())
                .onTapGesture { p in schritt(p.x < geo.size.width * 0.3 ? -1 : 1) }
                .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 12, perform: {}, onPressingChanged: { pause = $0 })
                .accessibilityElement(children: .contain)
                .accessibilityAction(named: "Weiter") { schritt(1) }
                .accessibilityAction(named: "Zurück") { schritt(-1) }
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
        }
        .environment(\.colorScheme, .dark)
        .presentationBackground(.clear)
        .statusBarHidden()
        .task(id: index) { await laufen() }
        .onAppear { if start > 0 { index = start }; if angehalten { pause = true } }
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

    /// Kopf (`.trs-bars` + `.trs-top`): Balken, Kreis mit Kürzel in der Reisefarbe, Titel, Zähler, ×
    private func kopfleiste(_ n: Int, oben: CGFloat) -> some View {
        VStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(0..<n, id: \.self) { i in
                    GeometryReader { g in
                        Capsule().fill(.white.opacity(0.3))
                            .overlay(alignment: .leading) {
                                Capsule().fill(.white).frame(width: g.size.width * (i < index ? 1 : i == index ? lauf : 0))
                            }
                    }
                    .frame(height: 2.5)
                }
            }
            .padding(.horizontal, 10)
            HStack(spacing: 9) {
                Text(Self.kuerzel(reise.name))
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 28, height: 28)
                    .background(ZielFarbe.von(reise.id), in: Circle())
                Text("Reise-Story · \(reise.name.isEmpty ? "Reise" : reise.name)")
                    .font(.system(size: 13, weight: .semibold)).lineLimit(1)
                Spacer(minLength: 4)
                Text("\(index + 1) / \(n)").font(.system(size: 11, weight: .semibold)).opacity(0.75)
                Button { schliessen() } label: {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .semibold)).frame(width: 40, height: 40)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Schließen")
            }
            .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
            .padding(.leading, 12).padding(.trailing, 4)
            Spacer()
        }
        .padding(.top, max(8, oben + 2))
        .foregroundStyle(.white)
    }

    /// Kürzel der Reise (`tripInitials`): Anfangsbuchstaben der ersten zwei Wörter
    static func kuerzel(_ name: String) -> String {
        let w = name.split(separator: " ").prefix(2).compactMap(\.first).map(String.init)
        return w.isEmpty ? "R" : w.joined().uppercased()
    }

    /// Hintergrund einer Folie (`.trs-bg`): Foto mit Verlauf oben/unten, sonst Lichter (gl blau/lila, gd gold, gg grün)
    private enum Licht { case blau, gold, gruen }

    private func hintergrund(_ foto: String?, licht: Licht = .blau) -> some View {
        ZStack {
            Color(hex: 0x0B0E14)
            if let foto, let b = bilder[foto] {
                Image(uiImage: b).resizable().scaledToFill()
                    .scaleEffect(1 + lauf * 0.08)   // langsames Heranfahren (`trsKen`)
                LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .clear, location: 0.22),
                                       .init(color: .clear, location: 0.55), .init(color: .black.opacity(0.78), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            } else {
                RueckblickFarbe.grund
                switch licht {
                case .blau:
                    RadialGradient(colors: [RueckblickFarbe.blau.opacity(0.55), .clear], center: UnitPoint(x: 0.2, y: 0.2), startRadius: 0, endRadius: 300)
                    RadialGradient(colors: [RueckblickFarbe.lila.opacity(0.42), .clear], center: UnitPoint(x: 0.9, y: 0.62), startRadius: 0, endRadius: 260)
                case .gold:
                    RadialGradient(colors: [Color(hex: 0xFFD60A).opacity(0.32), .clear], center: UnitPoint(x: 0.8, y: 0.14), startRadius: 0, endRadius: 300)
                case .gruen:
                    RadialGradient(colors: [RueckblickFarbe.blau.opacity(0.5), .clear], center: UnitPoint(x: 0.3, y: 0.25), startRadius: 0, endRadius: 320)
                    RadialGradient(colors: [Color(hex: 0x30D158).opacity(0.28), .clear], center: UnitPoint(x: 0.85, y: 0.7), startRadius: 0, endRadius: 260)
                }
            }
        }
        .clipped()
        .ignoresSafeArea()
    }

    private func kicker(_ t: String, _ c: Color = RueckblickFarbe.blau) -> some View { RueckblickKick(text: t, farbe: c) }

    private func gross(_ t: String, _ g: CGFloat) -> some View {
        Text(t).font(.system(size: g, weight: .semibold)).tracking(-g * 0.04).lineLimit(3).minimumScaleFactor(0.5)
            .padding(.top, 12).padding(.bottom, 6)
    }

    /// Glasknopf (`.trs-btn`): pri = blau, sonst Glas
    private func knopf(_ t: String, haupt: Bool = false, _ a: @escaping () -> Void) -> some View {
        Button(action: a) {
            Text(t).font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 14)
        }
        .buttonStyle(FlaechenStil())
        .foregroundStyle(.white)
        .background { if haupt { Capsule().fill(RueckblickFarbe.blau).shadow(color: RueckblickFarbe.blau.opacity(0.45), radius: 12, y: 8) } }
        .glassEffect(haupt ? .identity : .regular.interactive(), in: Capsule())
        .padding(.top, 10)
    }

    @ViewBuilder
    private func inhalt(_ f: ReiseRueckblick.Folie, groesse: CGSize) -> some View {
        let z = rb.zahlen
        let unten: CGFloat = 54
        switch f {
        case .titel(let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto)
                VStack(alignment: .leading, spacing: 0) {
                    kicker(beobachter ? (wessen.map { $0 + " Reise" } ?? "Die Reise") : "Eure Reise")
                    gross(reise.name.isEmpty ? "Reise" : reise.name, 60)
                    Text(rb.zeitraum).font(.system(size: 20, weight: .semibold))
                    if !mitreisende.isEmpty { Text("mit " + mitreisende.joined(separator: ", ")).font(.system(size: 15)).foregroundStyle(.white.opacity(0.72)).padding(.top, 6) }
                }
                .padding(.horizontal, 22).padding(.bottom, unten)
            }
            .foregroundStyle(.white)
        case .zahlen:
            ZStack(alignment: .topLeading) {
                hintergrund(nil)
                VStack(alignment: .leading, spacing: 0) {
                    kicker("In Zahlen")
                    Text("\(z.tage)").font(.system(size: 96, weight: .semibold)).tracking(-4.8).padding(.top, 16)
                    Text(z.tage == 1 ? "Tag unterwegs" : "Tage unterwegs").font(.system(size: 20, weight: .semibold)).opacity(0.8)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        RueckblickZahl(wert: "\(z.orte)", text: z.orte == 1 ? "besuchter Ort" : "besuchte Orte")
                        RueckblickZahl(wert: z.km > 0 ? "≈ \(z.km.formatted()) km" : "–", text: "unterwegs")
                        RueckblickZahl(wert: "\(z.fotos)", text: z.fotos == 1 ? "Foto" : "Fotos")
                        if z.fluege > 0 { RueckblickZahl(wert: "\(z.fluege)", text: (z.fluege == 1 ? "Flug · " : "Flüge · ") + "\(z.flugKm.formatted()) km") }
                        else { RueckblickZahl(wert: "\(z.ziele)", text: z.ziele == 1 ? "Ziel" : "Ziele") }
                        // ohne Flug steht „Ziele“ schon im 4. Feld: Lieblingsorte über die ganze Breite statt „Ziel“ doppelt
                        // (Rundgang 21.12.2026, Web gleich)
                        if z.fluege > 0 {
                            RueckblickZahl(wert: "\(z.lieblinge)", text: z.lieblinge == 1 ? "Lieblingsort" : "Lieblingsorte")
                            RueckblickZahl(wert: "\(max(1, reise.ziele.count))", text: reise.ziele.count > 1 ? "Ziele" : "Ziel")
                        }
                    }
                    .padding(.top, 26)
                    if z.fluege == 0 {
                        RueckblickZahl(wert: "\(z.lieblinge)", text: z.lieblinge == 1 ? "Lieblingsort" : "Lieblingsorte").padding(.top, 10)
                    }
                    if z.km > 0 {
                        Text("km geschätzt aus den besuchten Orten").font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity).padding(.top, 16)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 110)
            }
            .foregroundStyle(.white)
        case .route(_, let tage):
            ZStack(alignment: .bottomLeading) {
                hintergrund(nil)
                RouteSkizze(jeTag: rb.routeJeTag)
                    .padding(.horizontal, 18).padding(.top, 90).padding(.bottom, 170)
                VStack(alignment: .leading, spacing: 0) {
                    kicker(beobachter ? (wessen.map { $0 + " Route" } ?? "Die Route") : "Eure Route")
                    Text("\(tage == 1 ? "1 Tag" : "\(tage) Tage"), \(z.orte == 1 ? "1 Ort" : "\(z.orte) Orte")")
                        .font(.system(size: 24, weight: .semibold)).padding(.top, 10)
                    let fl = reise.fluege.filter { $0.von != nil && $0.nach != nil }
                    if !fl.isEmpty {
                        HStack(spacing: 6) {
                            ForEach(fl.indices, id: \.self) { i in
                                Text("Flug \(fl[i].von?.code ?? "") → \(fl[i].nach?.code ?? "")")
                                    .font(.system(size: 12, weight: .semibold)).padding(.horizontal, 10).padding(.vertical, 7)
                                    .glassEffect(.regular, in: Capsule())
                            }
                        }
                        .padding(.top, 10)
                    }
                }
                .padding(.horizontal, 22).padding(.bottom, unten)
            }
            .foregroundStyle(.white)
        case .tag(let t, let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto)
                VStack(alignment: .leading, spacing: 0) {
                    kicker("Tag \(t.tag.nummer) · \(ReiseRueckblick.tagTitel(t.tag.schluessel))", Farbe.tag(t.tag.nummer))
                    gross(tagName(t), 44)
                    if let hl = t.highlight {
                        HStack(spacing: 12) {
                            Image(systemName: "star.fill").font(.system(size: 18)).foregroundStyle(Color(hex: 0xFFD60A))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(hl).font(.system(size: 15, weight: .semibold))
                                Text("Highlight des Tages").font(.system(size: 12)).opacity(0.6)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 12).padding(.vertical, 10)
                        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                        .padding(.top, 8)
                    }
                    // Ohne Ziel (Story auf der Beobachter-Karte) kein Knopf: er hielt sonst nur die Story an
                    if let tagOeffnen { knopf("Tag ansehen") { pause = true; tagOeffnen(t.tag.schluessel) } }
                }
                .padding(.horizontal, 22).padding(.bottom, unten)
            }
            .foregroundStyle(.white)
        case .foto(let t, let ort, let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto)
                VStack(alignment: .leading, spacing: 3) {
                    Text(reise.orte[ort]?.name ?? "").font(.system(size: 17, weight: .semibold))
                    Text("Tag \(t.tag.nummer) · \(ReiseRueckblick.tagTitel(t.tag.schluessel))").font(.system(size: 13, weight: .medium)).opacity(0.75)
                }
                .shadow(color: .black.opacity(0.6), radius: 5, y: 1)
                .padding(.horizontal, 22).padding(.bottom, unten)
            }
            .foregroundStyle(.white)
        case .lieblinge:
            ZStack(alignment: .topLeading) {
                hintergrund(nil, licht: .gold)
                VStack(alignment: .leading, spacing: 8) {
                    kicker(beobachter ? (wessen.map { $0 + " Lieblingsorte" } ?? "Lieblingsorte") : "Eure Lieblingsorte", Color(hex: 0xFFD60A)).padding(.bottom, 12)
                    ForEach(Array(rb.lieblinge.prefix(5)), id: \.ort.id) { l in
                        RueckblickLieblingZeile(reiseId: reise.id, ort: l.ort, stufe: l.stufe, foto: reise.fotos(l.ort.id).first)
                    }
                    if rb.lieblinge.count > 5 {
                        Text("+ \(rb.lieblinge.count - 5) weitere").font(.system(size: 12.5)).foregroundStyle(.white.opacity(0.55)).frame(maxWidth: .infinity).padding(.top, 4)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 100)
            }
            .foregroundStyle(.white)
        case .ende:
            ZStack {
                hintergrund(nil, licht: .gruen)
                VStack(alignment: .leading, spacing: 0) {
                    kicker("Ende der Reise", Color(hex: 0x30D158))
                    Text(reise.name.isEmpty ? "Reise" : reise.name).font(.system(size: 30, weight: .heavy)).tracking(-0.6).padding(.top, 14)
                    VStack(spacing: 0) {
                        if !beobachter { knopf("Als PDF sichern") { pdf() } }
                        knopf("Nochmal ansehen") { withAnimation(Bewegung.ruhig) { index = 0 } }
                        knopf("Zum Rückblick") { schliessen() }
                    }
                    .padding(.top, 14)
                }
                .padding(.horizontal, 22).padding(.top, 90)
            }
            .foregroundStyle(.white)
        }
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
