import SwiftUI
import MapKit
import YovamoKern

/// Tagesrückblick (Vorbild Web-App `openRecap`/`rcHTML`, 19-start-rueckblick.js): großer Kopf mit Foto, Zahlen
/// zählen hoch (Orte, km Luftlinie, Fotos), Highlight, Karte mit gezeichneter Route (Apple Karten), Stationen mit
/// Notiz und Fotos, „Momente“, Tagebuch, „Nächster Tag“. Oben die Tage zum Wechseln; zukünftige Tage sind
/// ausgegraut (Rückblick erst ab dem Tag selbst). Als Vollbild über allem, × rechts.
struct TagesRueckblickSeite: View {
    let reise: Reise
    @State private var tag: String
    @State private var galerie: GalerieAuswahl?
    @State private var ort: Ort?
    @State private var hinweis = false
    @Environment(\.dismiss) private var schliessen
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    init(reise: Reise, tag: String) {
        self.reise = reise
        _tag = State(initialValue: tag)
    }

    private var heute: String { heuteSchluessel() }
    private var aktuelleReise: Reise { modell?.reise ?? reise }

    var body: some View {
        NavigationStack {
            ScrollView {
                if let rb = TagesRueckblick(reise: aktuelleReise, tag: tag) {
                    RueckblickInhalt(reise: aktuelleReise, rb: rb, heute: heute,
                                     foto: { fotos, start in galerie = GalerieAuswahl(fotos: fotos, start: start) },
                                     ortOeffnen: { ort = $0 },
                                     weiter: { k in
                                         if TagesRueckblick.zukunft(k, heute: heute) { hinweis = true } else { withAnimation(.smooth) { tag = k } }
                                     })
                    .id(tag)
                }
            }
            .background(Farbe.grund)
            .scrollIndicators(.hidden)
            .safeAreaInset(edge: .top, spacing: 0) {
                if aktuelleReise.tage.count > 1 { leiste }
            }
            .navigationTitle("Rückblick")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") } } }
            .fullScreenCover(item: $galerie) { g in
                FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: aktuelleReise.fotoTexte)
            }
            .sheet(item: $ort) { o in OrtBlatt(reise: aktuelleReise, ort: o, tag: tag).environment(modell) }
            .alert(TagesRueckblick.zukunftHinweis, isPresented: $hinweis) { Button("OK", role: .cancel) {} }
            .sensoryFeedback(.selection, trigger: tag)
        }
    }

    /// Tage wie im Tagesplan; zukünftige ausgegraut, Antippen = kurzer Hinweis
    private var leiste: some View {
        ScrollViewReader { leser in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(aktuelleReise.tage) { t in
                        let spaeter = TagesRueckblick.zukunft(t.schluessel, heute: heute)
                        Button {
                            if spaeter { hinweis = true } else { tag = t.schluessel }
                        } label: {
                            TagKreis(nummer: t.nummer, groesse: 32)
                                .padding(3)
                                .overlay(Circle().stroke(t.schluessel == tag ? Farbe.text : .clear, lineWidth: 2))
                                .opacity(spaeter ? 0.3 : t.schluessel == tag ? 1 : 0.7)
                        }
                        .buttonStyle(.plain)
                        .id(t.schluessel)
                        .accessibilityLabel("Tag \(t.nummer), \(Datum.kurz(t.schluessel))" + (spaeter ? ", noch nicht verfügbar" : ""))
                        .accessibilityAddTraits(t.schluessel == tag ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
            }
            .scrollIndicators(.hidden)
            .glassEffect(.regular, in: Capsule())
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .onAppear { leser.scrollTo(tag, anchor: .center) }
            .onChange(of: tag) { withAnimation(.smooth) { leser.scrollTo(tag, anchor: .center) } }
        }
    }
}

/// Inhalt eines Tages; wird je Tag neu aufgebaut (Zahlen zählen und Route zeichnet sich neu)
private struct RueckblickInhalt: View {
    let reise: Reise
    let rb: TagesRueckblick
    let heute: String
    let foto: ([String], String) -> Void
    let ortOeffnen: (Ort) -> Void
    let weiter: (String) -> Void
    @State private var gezeigt = false
    @Environment(\.accessibilityReduceMotion) private var wenigBewegung

    private var farbe: Color { Farbe.tag(rb.tag.nummer) }
    private var alleFotos: [String] { rb.fotos.map(\.foto) }

    var body: some View {
        VStack(alignment: .leading, spacing: 22) {
            kopf
            Group {
                abschnitt("Route", klein: "\(rb.stationen.filter { $0.ort.hatLage }.count) Stationen") {
                    RueckblickKarte(rb: rb, farbe: farbe, reise: reise.id)
                }
                abschnitt(rb.geplant ? "Geplant" : "Stationen", klein: "\(rb.stationen.count)") { stationen }
                if alleFotos.count > 1 {
                    abschnitt("Momente", klein: "\(alleFotos.count) Fotos") { momente }
                }
                if let t = rb.tagebuch {
                    abschnitt("Tagebuch", klein: nil) {
                        Text(t).font(.system(size: 16)).italic().foregroundStyle(Farbe.text)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(16)
                            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                    }
                }
                naechster
            }
            .padding(.horizontal, 16)
        }
        .padding(.bottom, 32)
        .onAppear {
            if wenigBewegung { gezeigt = true } else { withAnimation(.easeOut(duration: 1.3).delay(0.25)) { gezeigt = true } }
        }
    }

    // MARK: Kopf

    private var kopf: some View {
        ZStack(alignment: .bottomLeading) {
            Group {
                if let f = rb.titelFoto {
                    FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: nil)
                        .overlay(LinearGradient(colors: [.black.opacity(0.05), .black.opacity(0.65)], startPoint: .top, endPoint: .bottom))
                } else {
                    LinearGradient(colors: [farbe.opacity(0.55), farbe.opacity(0.18)], startPoint: .topLeading, endPoint: .bottomTrailing)
                }
            }
            .frame(height: 330)
            .frame(maxWidth: .infinity)
            .clipped()

            let hell = rb.titelFoto != nil
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Circle().fill(farbe).frame(width: 8, height: 8)
                    Text("\(rb.kicker(heute: heute)) · \(reise.name)").font(.system(size: 13, weight: .semibold))
                }
                .opacity(0.9)
                Text("Tag \(rb.tag.nummer)").font(.system(size: 44, weight: .bold))
                Text(Datum.tagMonat(rb.tag.schluessel)).font(.system(size: 17, weight: .medium)).opacity(0.85)
                HStack(spacing: 8) {
                    zahl(Double(rb.stationen.count), rb.geplant ? "geplante Orte" : "besuchte Orte", komma: false)
                    zahl((rb.meter / 100).rounded() / 10, "km Luftlinie", komma: true)
                    zahl(Double(alleFotos.count), "Fotos", komma: false)
                }
                .padding(.top, 10)
                if let hl = rb.highlight {
                    Label {
                        VStack(alignment: .leading, spacing: 0) {
                            Text(hl).font(.system(size: 15, weight: .semibold))
                            Text("Highlight des Tages").font(.system(size: 12)).opacity(0.75)
                        }
                    } icon: {
                        Image(systemName: "star.fill").foregroundStyle(.yellow)
                    }
                    .padding(.horizontal, 12).padding(.vertical, 8)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14))
                    .padding(.top, 4)
                }
            }
            .foregroundStyle(hell ? Color.white : Farbe.text)
            .padding(18)
        }
    }

    private func zahl(_ wert: Double, _ text: String, komma: Bool) -> some View {
        let v = gezeigt ? wert : 0
        return VStack(alignment: .leading, spacing: 1) {
            Text(komma ? String(format: "%.1f", v).replacingOccurrences(of: ".", with: ",") : String(Int(v.rounded())))
                .font(.system(size: 22, weight: .bold))
                .monospacedDigit()
                .contentTransition(.numericText(value: v))
            Text(text).font(.system(size: 11.5)).opacity(0.8)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12).padding(.vertical, 9)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 14))
    }

    // MARK: Abschnitte

    private func abschnitt<I: View>(_ titel: String, klein: String?, @ViewBuilder inhalt: () -> I) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                Text(titel).font(.system(size: 20, weight: .bold)).foregroundStyle(Farbe.text)
                if let klein { Text(klein).font(.system(size: 14)).foregroundStyle(Farbe.leise) }
            }
            inhalt()
        }
    }

    @ViewBuilder private var stationen: some View {
        if rb.stationen.isEmpty {
            Text("Für diesen Tag ist noch nichts eingeplant.").font(.system(size: 15)).foregroundStyle(Farbe.leise)
        } else {
            VStack(alignment: .leading, spacing: 10) {
                ForEach(rb.stationen) { s in
                    HStack(alignment: .top, spacing: 12) {
                        Text("\(s.nummer)").font(.system(size: 13, weight: .bold)).foregroundStyle(.white)
                            .frame(width: 26, height: 26).background(farbe, in: Circle())
                        Button { ortOeffnen(s.ort) } label: { karte(s) }.buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func karte(_ s: TagesRueckblick.Station) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                if let u = s.uhrzeit { Text(u).monospacedDigit(); Text("·") }
                Image(systemName: Kategorie.symbol(s.ort.kategorie))
                Text(Kategorie.name(s.ort.kategorie))
                if s.highlight { Label("Highlight", systemImage: "star.fill").labelStyle(.titleAndIcon).foregroundStyle(.orange) }
            }
            .font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
            Text(s.ort.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
            if let n = s.notiz { Text(n).font(.system(size: 14.5)).foregroundStyle(Farbe.text.opacity(0.85)) }
            if !s.fotos.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(s.fotos, id: \.self) { f in
                            Button { foto(alleFotos, f) } label: { FotoKachel(reise: reise.id, foto: f, kante: 72) }
                                .buttonStyle(.plain)
                        }
                    }
                }
                .scrollIndicators(.hidden)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
    }

    private var momente: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
            ForEach(alleFotos, id: \.self) { f in
                Button { foto(alleFotos, f) } label: {
                    Color.clear.aspectRatio(1, contentMode: .fit)
                        .overlay(FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: 130))
                        .clipped()
                }
                .buttonStyle(.plain)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    @ViewBuilder private var naechster: some View {
        let tage = reise.tage
        if let i = tage.firstIndex(of: rb.tag), i + 1 < tage.count {
            let n = tage[i + 1]
            Button { weiter(n.schluessel) } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Nächster Tag").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
                        Text("Tag \(n.nummer) · \(Datum.tagMonat(n.schluessel))").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                    }
                    Spacer()
                    Image(systemName: "arrow.right").foregroundStyle(Farbe.akzent)
                }
                .padding(16)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
                .opacity(TagesRueckblick.zukunft(n.schluessel, heute: heute) ? 0.45 : 1)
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
            Image(systemName: "bed.double.fill").font(.system(size: 12, weight: .semibold)).foregroundStyle(.white)
                .frame(width: 28, height: 28).background(Farbe.text, in: Circle())
                .overlay(Circle().stroke(.white, lineWidth: 2))
        }
    }
}
