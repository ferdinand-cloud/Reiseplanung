import SwiftUI
import MapKit
import YovamoKern

/// Tagesrückblick (Vorbild Web-App `openRecap`/`rcHTML`, 19-start-rueckblick.js): dunkle Seite wie der Reise-Rückblick.
/// Oben Tage als Kapseln („3 Mi“, gewählter in Tagesfarbe), × rechts (iPhone-Regel). Kopf über fast den ganzen Bildschirm
/// mit Foto oder Lichtern in Tagesfarbe, Überzeile, großem „Tag n“ mit Glanz, Datum, Ziel · Unterkunft, drei Zahlen
/// (sofort, nichts zählt hoch), Highlight. Darunter Route (Karte zeichnet sich), Stationen als Zeitleiste mit Bewertung,
/// „Momente“, Tagebuch als Zitat, „Nächster Tag“ bzw. am letzten Tag „Rückblick auf die ganze Reise“.
struct TagesRueckblickSeite: View {
    let reise: Reise
    @State private var tag: String
    @State private var galerie: GalerieAuswahl?
    @State private var ort: Ort?
    @State private var hinweis = false
    @State private var ganzeReise = false
    /// seitlich wischen wie Web (`dsw`): Inhalt folgt dem Finger, rechts = Vortag, links = nächster Tag
    @State private var zug: CGFloat = 0
    @State private var waagrecht: Bool?
    @State private var richtung: Edge = .trailing
    @Environment(\.dismiss) private var schliessen
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    /// aus dem Reise-Rückblick geöffnet: „Rückblick auf die ganze Reise“ schließt nur (kein zweiter Reise-Rückblick)
    var ausReiseRueckblick = false

    init(reise: Reise, tag: String, ausReiseRueckblick: Bool = false) {
        self.reise = reise
        self.ausReiseRueckblick = ausReiseRueckblick
        _tag = State(initialValue: tag)
    }

    private var heute: String { heuteSchluessel() }
    private var aktuelleReise: Reise { modell?.reise ?? reise }
    var body: some View {
        ScrollViewReader { oben in
            ScrollView {
                Color.clear.frame(height: 0).id("oben")
                if let rb = TagesRueckblick(reise: aktuelleReise, tag: tag, nurErlebt: modell?.darfSchreiben == false) {
                    RueckblickInhalt(reise: aktuelleReise, rb: rb, heute: heute,
                                     ich: eigeneUid(), besitzer: modell?.personen.besitzer ?? "",
                                     foto: { fotos, start in galerie = GalerieAuswahl(fotos: fotos, start: start) },
                                     ortOeffnen: { ort = $0 },
                                     weiter: { k in
                                         if TagesRueckblick.zukunft(k, heute: heute) { hinweis = true }
                                         else { wechseln(k); oben.scrollTo("oben", anchor: .top) }
                                     },
                                     ganzeReise: { if ausReiseRueckblick { schliessen() } else { ganzeReise = true } })
                    .id(tag)
                    .offset(x: zug)
                    .transition(.asymmetric(insertion: .move(edge: richtung),
                                            removal: .move(edge: richtung == .trailing ? .leading : .trailing)))
                }
            }
            .scrollGrundAus()
            .simultaneousGesture(wischen)
            .scrollIndicators(.hidden)
            .ignoresSafeArea(edges: .top)
            .background(RueckblickFarbe.grund.ignoresSafeArea())
            .overlay(alignment: .top) { leiste }
            .environment(\.colorScheme, .dark)
        }
        .fullScreenCover(item: $galerie) { g in
            FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: aktuelleReise.fotoTexte)
        }
        .fullScreenCover(isPresented: $ganzeReise) {
            ReiseRueckblickSeite(reise: aktuelleReise, beobachter: modell?.darfSchreiben == false).environment(modell)
        }
        .sheet(item: $ort) { o in OrtBlatt(reise: aktuelleReise, ort: o, tag: tag).environment(modell) }
        .alert(TagesRueckblick.zukunftHinweis, isPresented: $hinweis) { Button("OK", role: .cancel) {} }
        .sensoryFeedback(.selection, trigger: tag)
    }

    /// Obere Leiste (`.rc-bar`): Tage als Kapseln in einer Glaskapsel, × rechts
    private var leiste: some View {
        HStack(spacing: 8) {
            if aktuelleReise.tage.count > 1 { tage } else { Spacer() }
            Button { schliessen() } label: {
                Image(systemName: "xmark").font(.system(size: 16, weight: .medium)).frame(width: 40, height: 40)
            }
            .buttonStyle(FlaechenStil())
            .glassEffect(.regular.interactive(), in: Circle())
            .accessibilityLabel("Schließen")
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 14)
        .padding(.top, 4)
        .padding(.bottom, 10)
        .background(alignment: .top) {
            LinearGradient(colors: [RueckblickFarbe.grund.opacity(0.75), RueckblickFarbe.grund.opacity(0)], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }

    /// Tage wie `.rc-days`: „1 Mo“; gewählter in Tagesfarbe mit Leuchten, zukünftige blass (Antippen = Hinweis)
    private var tage: some View {
        ScrollViewReader { leser in
            ScrollView(.horizontal) {
                HStack(spacing: 6) {
                    ForEach(aktuelleReise.tage) { t in
                        let spaeter = TagesRueckblick.zukunft(t.schluessel, heute: heute)
                        let an = t.schluessel == tag
                        Button {
                            if spaeter { hinweis = true } else { wechseln(t.schluessel) }
                        } label: {
                            HStack(spacing: 4) {
                                Text("\(t.nummer)").font(.system(size: 13, weight: .semibold))
                                Text(Self.wochentag(t)).font(.system(size: 13, weight: .medium)).opacity(0.7)
                            }
                            .foregroundStyle(an ? .white : .white.opacity(0.72))
                            .padding(.horizontal, 10)
                            .frame(minWidth: 38, minHeight: 32)
                            .background {
                                if an { Capsule().fill(Farbe.tag(t.nummer)).shadow(color: Farbe.tag(t.nummer).opacity(0.7), radius: 9) }
                            }
                            .scaleEffect(an ? 1.05 : 1)
                            .opacity(spaeter ? 0.35 : 1)
                        }
                        .buttonStyle(.plain)
                        .id(t.schluessel)
                        .accessibilityLabel("Tag \(t.nummer), \(Datum.kurz(t.schluessel))" + (spaeter ? ", noch nicht verfügbar" : ""))
                        .accessibilityAddTraits(an ? .isSelected : [])
                    }
                }
                .padding(4)
            }
            .scrollGrundAus()
            .scrollIndicators(.hidden)
            .glassEffect(.regular, in: Capsule())
            .onAppear { leser.scrollTo(tag, anchor: .center) }
            .onChange(of: tag) { withAnimation(.smooth) { leser.scrollTo(tag, anchor: .center) } }
        }
    }

    /// Nachbartag in Wischrichtung (dx < 0 = nächster), nil am Rand oder wenn er noch nicht begonnen hat
    private func nachbar(_ dx: CGFloat) -> String? {
        let t = aktuelleReise.tage
        guard let i = t.firstIndex(where: { $0.schluessel == tag }) else { return nil }
        let j = i + (dx < 0 ? 1 : -1)
        guard t.indices.contains(j), !TagesRueckblick.zukunft(t[j].schluessel, heute: heute) else { return nil }
        return t[j].schluessel
    }

    /// Tag wechseln; neuer Tag kommt von der Seite, auf der er in der Tagesleiste liegt
    private func wechseln(_ k: String) {
        guard k != tag else { return }
        let t = aktuelleReise.tage
        let neu = t.firstIndex { $0.schluessel == k } ?? 0, alt = t.firstIndex { $0.schluessel == tag } ?? 0
        richtung = neu > alt ? .trailing : .leading
        withAnimation(.smooth(duration: 0.32)) { zug = 0; tag = k }
    }

    private var wischen: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { w in
                let dx = w.translation.width, dy = w.translation.height
                if waagrecht == nil {
                    // Rand frei lassen (Zurückwischen des Systems), nur deutlich seitliche Bewegung
                    guard w.startLocation.x > 20 else { waagrecht = false; return }
                    waagrecht = abs(dx) > abs(dy) * 1.5
                }
                guard waagrecht == true else { return }
                zug = nachbar(dx) != nil ? dx : dx * 0.25
            }
            .onEnded { w in
                defer { waagrecht = nil }
                guard waagrecht == true else { return }
                let dx = w.translation.width
                if let nb = nachbar(dx), abs(dx) > 80 || abs(w.predictedEndTranslation.width) > 220 {
                    wechseln(nb)
                } else {
                    withAnimation(.smooth(duration: 0.22)) { zug = 0 }
                }
            }
    }

    /// „Mo“ (Kalendertag ohne Uhrzeit, darum UTC)
    static func wochentag(_ t: Tag) -> String {
        guard let d = t.datum else { return "" }
        let stil = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"),
                                    timeZone: TimeZone(identifier: "UTC")!).weekday(.abbreviated)
        return d.formatted(stil).replacingOccurrences(of: ".", with: "")
    }
}

/// Inhalt eines Tages; wird je Tag neu aufgebaut (Route zeichnet sich neu)
private struct RueckblickInhalt: View {
    let reise: Reise
    let rb: TagesRueckblick
    let heute: String
    let ich: String
    let besitzer: String
    let foto: ([String], String) -> Void
    let ortOeffnen: (Ort) -> Void
    let weiter: (String) -> Void
    let ganzeReise: () -> Void

    private var farbe: Color { Farbe.tag(rb.tag.nummer) }
    private var alleFotos: [String] { rb.fotos.map(\.foto) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            kopf
            VStack(alignment: .leading, spacing: 34) {
                abschnitt("Route", klein: "\(rb.stationen.filter { $0.ort.hatLage }.count) Stationen") {
                    RueckblickKarte(rb: rb, farbe: farbe, reise: reise.id)
                }
                abschnitt(rb.geplant ? "Geplant" : "Stationen", klein: "\(rb.stationen.count)") { stationen }
                if alleFotos.count > 1 {
                    abschnitt("Momente", klein: "\(alleFotos.count) Fotos") { momente }
                }
                if let t = rb.tagebuch {
                    abschnitt("Tagebuch", klein: nil) { zitat(t) }
                }
                naechster
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
        }
        .padding(.bottom, 60)
        .foregroundStyle(.white)
    }

    // MARK: Kopf

    /// Ziel und Unterkunft des Tages (`.rc-sub`: „Lissabon · 🛏 Casa do Bairro“)
    /// Bett als feines Symbol statt farbigem Emoji (keine Emojis in der Oberfläche, Web zeigt es einfarbig)
    private var unterzeile: Text? {
        let k = rb.tag.schluessel
        let ziel = reise.planZiele.first { ($0.von ?? reise.start) <= k && k <= ($0.bis ?? reise.ende) }?.name ?? ""
        let hotel = reise.unterkunftEnde(k)?.name ?? ""
        if ziel.isEmpty && hotel.isEmpty { return nil }
        if hotel.isEmpty { return Text(ziel) }
        let bett = Text(Image(systemName: "bed.double")).accessibilityLabel("Unterkunft")   // VoiceOver las sonst „Schlafenszeit“
        return ziel.isEmpty ? Text("\(bett) \(hotel)") : Text("\(ziel) · \(bett) \(hotel)")
    }

    private var kopf: some View {
        VStack(alignment: .leading, spacing: 0) {
            Spacer(minLength: 0)
            RueckblickKick(text: "\(rb.kicker(heute: heute)) · \(reise.name)", farbe: farbe)
            Text("Tag \(rb.tag.nummer)")
                .font(.system(size: 86, weight: .semibold))
                .tracking(-4.3)
                .lineLimit(1).minimumScaleFactor(0.6)
                .rueckblickGlanz(farbe)
                .padding(.top, 14)
            Text(TagesplanSeite.langesDatum(rb.tag)).font(.system(size: 22, weight: .semibold)).padding(.top, 2)
            if let u = unterzeile {
                u.font(.system(size: 15)).foregroundStyle(.white.opacity(0.66)).padding(.top, 6)
            }
            HStack(spacing: 10) {
                RueckblickZahl(wert: "\(rb.stationen.count)", text: rb.geplant ? "geplante Orte" : "besuchte Orte", gross: 30)
                RueckblickZahl(wert: rb.kmText, text: "km Luftlinie", gross: 30)
                RueckblickZahl(wert: "\(alleFotos.count)", text: alleFotos.count == 1 ? "Foto" : "Fotos", gross: 30)
            }
            .padding(.top, 22)
            if let hl = rb.highlight {
                HStack(spacing: 10) {
                    Image(systemName: "star.fill").font(.system(size: 17)).foregroundStyle(Color(hex: 0xFFD60A))
                        .shadow(color: Color(hex: 0xFFD60A).opacity(0.7), radius: 6)
                    VStack(alignment: .leading, spacing: 1) {
                        Text(hl).font(.system(size: 15.5, weight: .semibold))
                        Text("Highlight des Tages").font(.system(size: 12)).foregroundStyle(.white.opacity(0.62))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 14).padding(.vertical, 12)
                .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                .padding(.top, 12)
            }
        }
        .padding(.horizontal, 22)
        .padding(.bottom, 34)
        .frame(maxWidth: .infinity, alignment: .leading)
        .containerRelativeFrame(.vertical) { h, _ in h * 0.84 }
        .background {
            ZStack {
                if let f = rb.titelFoto {
                    FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: nil)
                    RueckblickLichter(farbe: farbe).opacity(0.55).blendMode(.screen)
                } else {
                    RueckblickLichter(farbe: farbe)
                }
                LinearGradient(stops: [.init(color: RueckblickFarbe.grund.opacity(0.15), location: 0),
                                       .init(color: RueckblickFarbe.grund.opacity(0.1), location: 0.35),
                                       .init(color: RueckblickFarbe.grund.opacity(0.75), location: 0.72),
                                       .init(color: RueckblickFarbe.grund, location: 1)],
                               startPoint: .top, endPoint: .bottom)
            }
            .clipped()
        }
    }

    // MARK: Abschnitte

    /// Überschrift wie `.rc-h`: groß, daneben klein in Großbuchstaben
    private func abschnitt<I: View>(_ titel: String, klein: String?, @ViewBuilder inhalt: () -> I) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline, spacing: 10) {
                Text(titel).font(.system(size: 26, weight: .semibold)).tracking(-0.5)
                if let klein {
                    Text(klein.uppercased()).font(.system(size: 13, weight: .semibold)).tracking(0.5).foregroundStyle(.white.opacity(0.5))
                }
            }
            .padding(.horizontal, 4)
            inhalt()
        }
    }

    /// Zeitleiste (`.rc-tl`): Nummer im Kreis mit Rand in Tagesfarbe, Linie dahinter, Karten aus Glas
    @ViewBuilder private var stationen: some View {
        if rb.stationen.isEmpty {
            Text("Für diesen Tag ist noch nichts eingeplant.").font(.system(size: 15)).foregroundStyle(.white.opacity(0.55))
                .padding(.horizontal, 4)
        } else {
            VStack(alignment: .leading, spacing: 14) {
                ForEach(rb.stationen) { s in
                    HStack(alignment: .top, spacing: 6) {
                        Text("\(s.nummer)").font(.system(size: 15, weight: .semibold))
                            .frame(width: 40, height: 40)
                            .background(Color(hex: 0x0D1117), in: Circle())
                            .overlay(Circle().strokeBorder(farbe, lineWidth: 2))
                            .shadow(color: farbe.opacity(0.55), radius: 8)
                            .padding(.top, 12)
                        Button { ortOeffnen(s.ort) } label: { karte(s) }.buttonStyle(.plain)
                    }
                }
            }
            .background(alignment: .leading) {
                LinearGradient(colors: [farbe, RueckblickFarbe.lila, Color(hex: 0x64D2FF).opacity(0.2)], startPoint: .top, endPoint: .bottom)
                    .frame(width: 2)
                    .clipShape(Capsule())
                    .padding(.leading, 19)
                    .padding(.vertical, 8)
            }
        }
    }

    private func karte(_ s: TagesRueckblick.Station) -> some View {
        let stufe = reise.bewertung(s.ort.id, von: ich, besitzer: besitzer)
        return VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 8) {
                if let u = s.uhrzeit { Text(u).monospacedDigit(); Text("·") }
                HStack(spacing: 5) {
                    Circle().fill(Farbe.leise).frame(width: 8, height: 8)
                    Text(Kategorie.name(s.ort.kategorie))
                }
                if s.highlight { Text("★ Highlight").foregroundStyle(Color(hex: 0xFFD60A)) }
            }
            .font(.system(size: 12, weight: .semibold)).foregroundStyle(.white.opacity(0.62))
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(s.ort.name).font(.system(size: 19, weight: .semibold))
                if stufe != 0, let n = Bewertung.name(stufe), let f = Bewertung.farbe(stufe) {
                    Text(n).font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Color(hex: f).opacity(0.3), in: Capsule())
                        .overlay(Capsule().strokeBorder(Color(hex: f).opacity(0.7), lineWidth: 0.5))
                }
            }
            .padding(.top, 6)
            if let n = s.notiz {
                Text(n).font(.system(size: 14)).foregroundStyle(.white.opacity(0.78)).lineSpacing(2).padding(.top, 6)
            }
            if !s.fotos.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 8) {
                        ForEach(s.fotos, id: \.self) { f in
                            Button { foto(alleFotos, f) } label: {
                                Color(hex: 0x1A1F28)
                                    .frame(width: 118, height: 148)
                                    .overlay(FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: 160))
                                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.horizontal, 14)
                }
                .scrollGrundAus()
                .scrollIndicators(.hidden)
                .padding(.horizontal, -14)
                .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    /// „Momente“ (`.rc-mo`): Mosaik aus drei Spalten, abwechselnd ein großes Foto (2×2) mit zwei kleinen daneben
    /// und eine Reihe aus drei kleinen (Web: jedes fünfte Foto groß, dichtes Raster)
    private var momente: some View {
        let f = alleFotos
        let gruppen = stride(from: 0, to: f.count, by: 3).map { Array(f[$0..<min($0 + 3, f.count)]) }
        return VStack(spacing: 6) {
            ForEach(Array(gruppen.enumerated()), id: \.offset) { i, g in
                if i.isMultiple(of: 2) && g.count == 3 {
                    // große Kachel = zwei Spalten breit und zwei Reihen hoch
                    GeometryReader { geo in
                        let w = (geo.size.width - 12) / 3
                        HStack(spacing: 6) {
                            kachel(g[0], hoehe: 226).frame(width: 2 * w + 6)
                            VStack(spacing: 6) { kachel(g[1], hoehe: 110); kachel(g[2], hoehe: 110) }
                                .frame(width: w)
                        }
                    }
                    .frame(height: 226)
                } else {
                    HStack(spacing: 6) {
                        ForEach(g, id: \.self) { kachel($0, hoehe: 110).frame(maxWidth: .infinity) }
                        ForEach(0..<(3 - g.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 110) }
                    }
                }
            }
        }
    }

    private func kachel(_ foto: String, hoehe: CGFloat) -> some View {
        Button { self.foto(alleFotos, foto) } label: {
            Color(hex: 0x1A1F28).frame(height: hoehe)
                .overlay(FotoFlaeche(quelle: .reise(reise: reise.id, foto: foto), kante: hoehe > 150 ? 300 : 150))
                .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    /// Tagebuch als Zitat (`.rc-quote`) mit großem Anführungszeichen in Tagesfarbe
    private func zitat(_ t: String) -> some View {
        Text(t).font(.system(size: 17, weight: .medium)).lineSpacing(5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 20).padding(.top, 22).padding(.bottom, 20)
            .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
            .overlay(alignment: .topLeading) {
                Text("“").font(.custom("Georgia", size: 96).weight(.semibold))
                    .foregroundStyle(LinearGradient(colors: [farbe, RueckblickFarbe.lila], startPoint: .top, endPoint: .bottom))
                    .offset(x: 14, y: -34)
                    .accessibilityHidden(true)
            }
            .padding(.top, 14)
    }

    /// „Nächster Tag“ bzw. am letzten Tag „Rückblick auf die ganze Reise“ (`.rc-next`)
    @ViewBuilder private var naechster: some View {
        let tage = reise.tage
        if let i = tage.firstIndex(of: rb.tag) {
            let n = i + 1 < tage.count ? tage[i + 1] : nil
            Button { if let n { weiter(n.schluessel) } else { ganzeReise() } } label: {
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(n == nil ? "ENDE DER REISE" : "NÄCHSTER TAG")
                            .font(.system(size: 12, weight: .semibold)).tracking(1).foregroundStyle(.white.opacity(0.6))
                        Text(n.map { "Tag \($0.nummer) · \(TagesplanSeite.langesDatum($0))" } ?? "Rückblick auf die ganze Reise")
                            .font(.system(size: 20, weight: .semibold))
                            .multilineTextAlignment(.leading)
                    }
                    Spacer(minLength: 0)
                    Image(systemName: "arrow.right").font(.system(size: 18, weight: .semibold))
                        .frame(width: 44, height: 44)
                        .background(farbe, in: Circle())
                        .shadow(color: farbe.opacity(0.7), radius: 11)
                }
                .padding(.horizontal, 20).padding(.vertical, 18)
                .glassEffect(.regular.interactive(), in: RoundedRectangle(cornerRadius: 24, style: .continuous))
                .opacity(n.map { TagesRueckblick.zukunft($0.schluessel, heute: heute) } == true ? 0.45 : 1)
            }
            .buttonStyle(.plain)
        }
    }
}


/// Karte mit Route, die sich von selbst zeichnet (Länge gleichmäßig nach Strecke, weiche Kurve). Stationen erscheinen,
/// sobald die Linie sie erreicht: mit Foto rund, sonst mit Nummer. „Karte bewegen“ gibt die Karte frei.
private struct RueckblickKarte: View {
    let rb: TagesRueckblick
    let farbe: Color
    let reise: String
    @State private var beginn: Date?
    @State private var gezeichnet = false
    @State private var frei = false
    @State private var position: MapCameraPosition = .automatic
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    private var punkte: [(lage: Lage, station: TagesRueckblick.Station?, index: Int)] {
        var mitLage = rb.stationen.filter { $0.ort.hatLage }.makeIterator()
        return rb.route.enumerated().map { i, l in
            let ist = i >= rb.ersteStation && i < rb.ersteStation + rb.stationen.filter { $0.ort.hatLage }.count
            return (l, ist ? mitLage.next() : nil, i)
        }
    }

    var body: some View {
        if rb.route.isEmpty {
            Text("Keine Orte mit Lage für diesen Tag.")
                .font(.system(size: 15)).foregroundStyle(Farbe.leise)
                .frame(maxWidth: .infinity, minHeight: 120)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
        } else {
            TimelineView(.animation(paused: beginn == nil || gezeichnet)) { kontext in
                let q = gezeichnet ? 1 : anteil(kontext.date)
                let teil = TagesRueckblick.teilRoute(rb.route, anteil: TagesRueckblick.kurve(q))
                Map(position: $position, interactionModes: frei ? .all : []) {
                    if teil.punkte.count > 1 {
                        let c = teil.punkte.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
                        MapPolyline(coordinates: c).stroke(farbe.opacity(0.45), style: StrokeStyle(lineWidth: 12, lineCap: .round, lineJoin: .round))
                        MapPolyline(coordinates: c).stroke(.white, style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round))
                        MapPolyline(coordinates: c).stroke(farbe, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                    }
                    ForEach(punkte, id: \.index) { p in
                        let erreicht = q >= 1 || p.index <= teil.abschnitt || p.index == 0
                        Annotation("", coordinate: CLLocationCoordinate2D(latitude: p.lage.breite, longitude: p.lage.laenge)) {
                            marke(p.station)
                                .scaleEffect(erreicht ? 1 : 0.2)
                                .opacity(erreicht ? 1 : 0)
                                .animation(.spring(duration: 0.4, bounce: 0.35), value: erreicht)
                        }
                        .annotationTitles(.hidden)
                    }
                }
                .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .excludingAll))
            }
            .frame(height: 320)
            .clipShape(RoundedRectangle(cornerRadius: 20))
            .overlay(alignment: .bottomTrailing) {
                Button(frei ? "Fertig" : "Karte bewegen") { withAnimation(.smooth) { frei.toggle() } }
                    .font(.system(size: 13.5, weight: .semibold))
                    .buttonStyle(.glass)
                    .padding(10)
            }
            .onAppear {
                // kurz nach dem Erscheinen zeichnen (wie im Web, wenn die Karte ins Bild kommt)
                guard beginn == nil else { return }
                beginn = Date().addingTimeInterval(wenigBewegung ? -100 : 0.35)
            }
            .task {
                // danach ruht die Zeitleiste (kein Neuzeichnen je Bild mehr)
                try? await Task.sleep(for: .seconds(wenigBewegung ? 0.1 : dauer + 0.6))
                gezeichnet = true
            }
        }
    }

    private var dauer: Double { TagesRueckblick.dauer(punkte: rb.route.count) }

    private func anteil(_ jetzt: Date) -> Double {
        guard let beginn else { return 0 }
        return min(1, max(0, jetzt.timeIntervalSince(beginn) / dauer))
    }

    @ViewBuilder private func marke(_ s: TagesRueckblick.Station?) -> some View {
        if let s {
            if let f = s.fotos.first {
                FotoKachel(reise: reise, foto: f, kante: 38)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2.5))
                    .overlay(alignment: .topTrailing) {
                        Text("\(s.nummer)").font(.system(size: 10, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 17, height: 17).background(farbe, in: Circle())
                            .offset(x: 5, y: -5)
                    }
                    .shadow(color: .black.opacity(0.25), radius: 4, y: 2)
            } else {
                Text("\(s.nummer)").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                    .frame(width: 28, height: 28).background(farbe, in: Circle())
                    .overlay(Circle().stroke(.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.25), radius: 3, y: 1)
            }
        } else {
            Image(systemName: "bed.double.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(Color(uiColor: .systemBackground))
                .frame(width: 28, height: 28).background(Farbe.text, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
        }
    }
}
