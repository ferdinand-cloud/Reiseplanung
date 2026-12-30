import SwiftUI
import YovamoKern

// Fotos-Thread: „Dein Reisejahr“ (Web: Knopf wm-yr unter der Profil-Weltkarte, openYearStory/yrSlides/yrHTML).
// Liegt beim Rückblick, nutzt dessen Bausteine (RueckblickFarbe, RueckblickKick, RueckblickZahl).

/// Lädt die Reisen des Jahres und zeigt sie als Story
struct JahresStoryLader: View {
    let jahr: Int
    let koepfe: [ReiseKopf]
    let ich: String
    @State private var j: JahresRueckblick?
    @State private var fehler = false
    @Environment(\.dismiss) private var schliessen

    var body: some View {
        ZStack {
            if let j {
                JahresStory(j: j)
            } else {
                Color.black.ignoresSafeArea()
                VStack(spacing: 14) {
                    if fehler { Text("Reisen konnten nicht geladen werden.").foregroundStyle(.white) } else { ProgressView().tint(.white) }
                    Button { schliessen() } label: { Image(systemName: "xmark") }
                        .buttonStyle(.glass).buttonBorderShape(.circle)
                        .accessibilityLabel("Schließen")
                }
            }
        }
        .task {
            let heute = heuteSchluessel()
            var rbs: [ReiseRueckblick] = []
            for k in JahresRueckblick.reisen(koepfe, jahr: jahr, heute: heute, ich: ich) {
                guard let roh = await HighlightErstellen.reiseLesen(k.id) else { continue }
                rbs.append(ReiseRueckblick(reise: Reise(id: k.id, roh: roh), ich: ich, besitzer: k.besitzer))
            }
            if rbs.isEmpty { fehler = true } else { j = JahresRueckblick(jahr: jahr, reisen: rbs, heute: heute) }
        }
    }
}

/// Story wie die Reise-Story: oben Balken, „Dein Reisejahr“, Zähler, ×; tippen links = zurück, sonst weiter, halten = Pause
struct JahresStory: View {
    let j: JahresRueckblick
    @Environment(\.dismiss) private var schliessen
    @State private var index = 0
    @State private var lauf: Double = 0
    @State private var pause = false
    @State private var bilder: [String: UIImage] = [:]

    private var folie: JahresRueckblick.Folie? { j.folien.indices.contains(index) ? j.folien[index] : nil }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black.ignoresSafeArea()
                if let f = folie { inhalt(f).id(f.id).transition(.opacity) }
                kopf
            }
            .contentShape(Rectangle())
            .onTapGesture { p in schritt(p.x < geo.size.width * 0.3 ? -1 : 1) }
            .onLongPressGesture(minimumDuration: 0.2, maximumDistance: 12, perform: {}, onPressingChanged: { pause = $0 })
            .accessibilityAction(named: "Weiter") { schritt(1) }
            .accessibilityAction(named: "Zurück") { schritt(-1) }
        }
        .statusBarHidden()
        .task(id: index) { await laufen() }
    }

    private func laufen() async {
        lauf = 0
        guard let f = folie else { return }
        await laden(index)
        await laden(index + 1)
        guard f.dauer > 0 else { return }
        while !Task.isCancelled && lauf < 1 {
            try? await Task.sleep(for: .milliseconds(50))
            if !pause { lauf = min(1, lauf + 0.05 / f.dauer) }
        }
        if !Task.isCancelled && lauf >= 1 { schritt(1) }
    }

    private func schritt(_ d: Int) {
        let n = index + d
        guard n >= 0, n < j.folien.count else { lauf = 0; return }
        withAnimation(.easeOut(duration: 0.25)) { index = n }
    }

    private func fotos(_ i: Int) -> [(String, String)] {
        guard j.folien.indices.contains(i) else { return [] }
        switch j.folien[i] {
        case .titel(let r, let f): if let r, let f { return [(r, f)] }
        case .reise(let k, let f): if let f { return [(j.reisen[k].reise.id, f)] }
        case .foto(let k, _, let f): return [(j.reisen[k].reise.id, f)]
        case .lieblinge: return j.lieblinge.prefix(6).compactMap { l in l.foto.map { (j.reisen[l.reise].reise.id, $0) } }
        default: break
        }
        return []
    }

    private func laden(_ i: Int) async {
        for (r, f) in fotos(i) where bilder[f] == nil {
            if let b = await FotoLader.shared.bild(reise: r, foto: f) { bilder[f] = b }
        }
        let nah = Set(((index - 1)...(index + 1)).flatMap { fotos($0).map(\.1) })
        for k in bilder.keys where !nah.contains(k) { bilder[k] = nil }
    }

    private var kopf: some View {
        VStack(spacing: 8) {
            HStack(spacing: 3) {
                ForEach(0..<j.folien.count, id: \.self) { i in
                    GeometryReader { g in
                        Capsule().fill(.white.opacity(0.3)).overlay(alignment: .leading) {
                            Capsule().fill(.white).frame(width: g.size.width * (i < index ? 1 : i == index ? lauf : 0))
                        }
                    }
                    .frame(height: 2.5)
                }
            }
            .padding(.horizontal, 10)
            HStack(spacing: 9) {
                Text("Dein Reisejahr \(String(j.jahr))").font(.system(size: 13, weight: .semibold))
                Spacer(minLength: 4)
                Text("\(index + 1) / \(j.folien.count)").font(.system(size: 11, weight: .semibold)).opacity(0.75)
                Button { schliessen() } label: {
                    Image(systemName: "xmark").font(.system(size: 18, weight: .semibold)).frame(width: 40, height: 40)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Schließen")
            }
            .shadow(color: .black.opacity(0.5), radius: 3, y: 1)
            .padding(.leading, 14).padding(.trailing, 4)
            Spacer()
        }
        .padding(.top, 8)
        .foregroundStyle(.white)
    }

    private func hintergrund(_ foto: String?, licht: Color = RueckblickFarbe.lila) -> some View {
        ZStack {
            RueckblickFarbe.grund
            if let foto, let b = bilder[foto] {
                Image(uiImage: b).resizable().scaledToFill().scaleEffect(1 + lauf * 0.08)
                LinearGradient(stops: [.init(color: .black.opacity(0.45), location: 0), .init(color: .clear, location: 0.22),
                                       .init(color: .clear, location: 0.55), .init(color: .black.opacity(0.78), location: 1)],
                               startPoint: .top, endPoint: .bottom)
            } else {
                RadialGradient(colors: [RueckblickFarbe.blau.opacity(0.55), .clear], center: UnitPoint(x: 0.2, y: 0.2), startRadius: 0, endRadius: 300)
                RadialGradient(colors: [licht.opacity(0.42), .clear], center: UnitPoint(x: 0.9, y: 0.62), startRadius: 0, endRadius: 260)
            }
        }
        .clipped()
        .ignoresSafeArea()
    }

    private func gross(_ t: String, _ g: CGFloat) -> some View {
        Text(t).font(.system(size: g, weight: .semibold)).tracking(-g * 0.04).lineLimit(3).minimumScaleFactor(0.5)
            .padding(.top, 12).padding(.bottom, 6)
    }

    @ViewBuilder
    private func inhalt(_ f: JahresRueckblick.Folie) -> some View {
        let s = j.summe
        switch f {
        case .titel(_, let foto):
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto)
                VStack(alignment: .leading, spacing: 0) {
                    RueckblickKick(text: "Dein Reisejahr", farbe: RueckblickFarbe.blau)
                    gross(String(j.jahr), 96)
                    Text(j.reisen.count == 1 ? "1 Reise" : "\(j.reisen.count) Reisen").font(.system(size: 22, weight: .semibold))
                }
                .padding(.horizontal, 22).padding(.bottom, 54)
            }
            .foregroundStyle(.white)
        case .zahlen:
            ZStack(alignment: .topLeading) {
                hintergrund(nil)
                VStack(alignment: .leading, spacing: 0) {
                    RueckblickKick(text: "Dein Jahr in Zahlen", farbe: RueckblickFarbe.blau)
                    Text("\(s.tage)").font(.system(size: 96, weight: .semibold)).tracking(-4.8).padding(.top, 16)
                    Text(s.tage == 1 ? "Tag unterwegs" : "Tage unterwegs").font(.system(size: 20, weight: .semibold)).opacity(0.8)
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
                        RueckblickZahl(wert: "\(j.reisen.count)", text: j.reisen.count == 1 ? "Reise" : "Reisen")
                        RueckblickZahl(wert: s.ziele > 0 ? "\(s.ziele)" : "–", text: s.ziele == 1 ? "Ziel" : "Ziele")
                        RueckblickZahl(wert: "\(s.orte)", text: "besuchte Orte")
                        RueckblickZahl(wert: s.km > 0 ? "≈ \(s.km.formatted()) km" : "–", text: "unterwegs")
                        RueckblickZahl(wert: "\(s.fluege)", text: s.fluege == 1 ? "Flug" : "Flüge")
                        RueckblickZahl(wert: "\(s.fotos)", text: "Fotos")
                    }
                    .padding(.top, 26)
                }
                .padding(.horizontal, 22).padding(.top, 110)
            }
            .foregroundStyle(.white)
        case .reise(let i, let foto):
            let rb = j.reisen[i]
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto)
                VStack(alignment: .leading, spacing: 0) {
                    RueckblickKick(text: rb.zeitraum, farbe: Farbe.tag(i + 1))
                    gross(rb.reise.name.isEmpty ? "Reise" : rb.reise.name, 56)
                    Text("\(rb.zahlen.tage) \(rb.zahlen.tage == 1 ? "Tag" : "Tage") · \(rb.zahlen.orte) \(rb.zahlen.orte == 1 ? "Ort" : "Orte") · \(rb.zahlen.fotos) \(rb.zahlen.fotos == 1 ? "Foto" : "Fotos")")
                        .font(.system(size: 16)).opacity(0.8)
                }
                .padding(.horizontal, 22).padding(.bottom, 54)
            }
            .foregroundStyle(.white)
        case .foto(let i, let ort, let foto):
            let rb = j.reisen[i]
            ZStack(alignment: .bottomLeading) {
                hintergrund(foto)
                VStack(alignment: .leading, spacing: 2) {
                    Text(ort.isEmpty ? rb.reise.name : ort).font(.system(size: 22, weight: .semibold))
                    Text(rb.reise.name).font(.system(size: 14)).opacity(0.75)
                }
                .padding(.horizontal, 22).padding(.bottom, 54)
            }
            .foregroundStyle(.white)
        case .lieblinge:
            ZStack(alignment: .topLeading) {
                hintergrund(nil, licht: Color(hex: 0xFFD60A))
                VStack(alignment: .leading, spacing: 10) {
                    RueckblickKick(text: "Deine Outstanding-Orte", farbe: Color(hex: 0xFFD60A))
                    ForEach(Array(j.lieblinge.prefix(6).enumerated()), id: \.offset) { _, l in
                        HStack(spacing: 12) {
                            ZStack {
                                Color.white.opacity(0.1)
                                if let f = l.foto, let b = bilder[f] { Image(uiImage: b).resizable().scaledToFill() }
                            }
                            .frame(width: 46, height: 46).clipShape(RoundedRectangle(cornerRadius: 10))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(l.ort.name).font(.system(size: 16, weight: .semibold)).lineLimit(1)
                                Text(j.reisen[l.reise].reise.name).font(.system(size: 13)).opacity(0.7).lineLimit(1)
                            }
                            Spacer(minLength: 0)
                        }
                        .padding(10)
                        .glassEffect(.regular, in: .rect(cornerRadius: 16))
                    }
                    if j.lieblinge.count > 6 {
                        Text("+ \(j.lieblinge.count - 6) weitere").font(.system(size: 13)).opacity(0.6)
                    }
                }
                .padding(.horizontal, 22).padding(.top, 100)
            }
            .foregroundStyle(.white)
        case .ende:
            ZStack {
                hintergrund(nil, licht: Color(hex: 0x30D158))
                VStack(spacing: 10) {
                    RueckblickKick(text: "Das war \(String(j.jahr))", farbe: Color(hex: 0x30D158))
                    Text("Wohin geht es als Nächstes?").font(.system(size: 30, weight: .bold)).multilineTextAlignment(.center)
                        .padding(.top, 8)
                    Button("Nochmal ansehen") { withAnimation { index = 0 } }
                        .font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 14)
                        .glassEffect(.regular.interactive(), in: Capsule()).padding(.top, 20)
                    Button("Schließen") { schliessen() }
                        .font(.system(size: 15, weight: .semibold)).frame(maxWidth: .infinity).padding(.vertical, 14)
                        .glassEffect(.regular.interactive(), in: Capsule())
                }
                .padding(.horizontal, 28)
            }
            .foregroundStyle(.white)
        }
    }
}
