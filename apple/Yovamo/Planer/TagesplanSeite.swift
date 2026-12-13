import SwiftUI
import YovamoKern

/// Tagesplan eines Tages (Vorbild `renderDay`, Planungsmodus „Reiter oben“ der Web-App), nur lesen:
/// Flug, Start in der Unterkunft, Stopps mit Tagesnummer, Wege dazwischen (Antippen = Etappen-Menü),
/// Platzhalter (Antippen = Alternativen), Ende in der Unterkunft, Tagebuch.
/// Oben eine Leiste mit allen Tagen zum Wechseln. Beobachter: keine Wege, keine Platzhalter.
struct TagesplanSeite: View {
    let reise: Reise
    let beobachter: Bool
    @State private var tag: String
    @State private var etappe: Etappe?
    @State private var platzhalter: Ort?
    @State private var ort: Ort?
    @State private var galerie: GalerieAuswahl?
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    init(reise: Reise, start: String, beobachter: Bool) {
        self.reise = reise
        self.beobachter = beobachter
        _tag = State(initialValue: start)
    }

    private var aktuell: Tag? { reise.tage.first { $0.schluessel == tag } }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if let t = aktuell {
                    kopf(t)
                    plan(t)
                    if let text = reise.tagebuch(t.schluessel) { tagebuch(text, highlight: reise.istHighlightTag(t.schluessel)) }
                } else {
                    ContentUnavailableView("Kein Tag", systemImage: "calendar", description: Text("Diese Reise hat noch keinen Zeitraum."))
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .background(Farbe.grund)
        .safeAreaInset(edge: .top, spacing: 0) {
            if reise.tage.count > 1 { TagesLeiste(tage: reise.tage, gewaehlt: $tag) }
        }
        .navigationTitle(aktuell.map { "Tag \($0.nummer)" } ?? "Tagesplan")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(item: $etappe) { e in EtappenMenue(etappe: e, reise: reise).environment(modell) }
        .sheet(item: $platzhalter) { p in PlatzhalterBlatt(reise: reise, platzhalter: p, tag: tag).environment(modell) }
        .sheet(item: $ort) { o in OrtBlatt(reise: reise, ort: o, tag: tag).environment(modell) }
        .fullScreenCover(item: $galerie) { g in FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte) }
        .sensoryFeedback(.selection, trigger: tag)
    }

    // MARK: Kopf

    private func kopf(_ t: Tag) -> some View {
        let stopps = reise.echteStopps(t.schluessel)
        let fertig = stopps.filter { reise.erledigt($0.id) }.count
        var teile: [String] = []
        let ziele = reise.planZiele.filter { z in
            guard let v = z.von else { return false }
            return v <= t.schluessel && t.schluessel <= (z.bis ?? reise.ende)
        }
        if reise.planZiele.filter({ $0.von != nil }).count > 1, !ziele.isEmpty { teile.append(ziele.map(\.name).joined(separator: " → ")) }
        teile.append(stopps.isEmpty ? "noch leer" : beobachter ? "\(stopps.count) \(stopps.count == 1 ? "Ort" : "Orte")" : "\(fertig) von \(stopps.count) erledigt")
        return HStack(spacing: 12) {
            TagKreis(nummer: t.nummer, groesse: 40)
            VStack(alignment: .leading, spacing: 2) {
                Text(Self.langesDatum(t))
                    .font(.system(size: 21, weight: .bold))
                    .foregroundStyle(Farbe.text)
                Text(teile.joined(separator: " · "))
                    .font(.system(size: 13.5))
                    .foregroundStyle(Farbe.leise)
            }
            Spacer()
        }
        .padding(.horizontal, 4)
        .padding(.top, 8)
    }

    /// „Montag, 3. Mai“ – Kalendertag ohne Uhrzeit, darum in UTC formatieren
    static func langesDatum(_ t: Tag) -> String {
        guard let d = t.datum else { return t.schluessel }
        let stil = Date.FormatStyle(date: .omitted, time: .omitted, locale: Locale(identifier: "de_DE"),
                                    timeZone: TimeZone(identifier: "UTC")!).weekday(.wide).day().month(.wide)
        return d.formatted(stil)
    }

    // MARK: Plan

    @ViewBuilder private func plan(_ t: Tag) -> some View {
        let zeilen = reise.planZeilen(t.schluessel, beobachter: beobachter)
        if zeilen.isEmpty {
            Insel {
                VStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse").font(.system(size: 22)).foregroundStyle(Farbe.leise)
                    Text("Noch keine Stopps an diesem Tag")
                        .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
            }
        } else {
            Insel {
                ForEach(zeilen) { z in zeile(z, t) }
            }
        }
    }

    @ViewBuilder private func zeile(_ z: PlanZeile, _ t: Tag) -> some View {
        switch z {
        case .flug(let f):
            InselZeile(titel: f.titel, unter: f.zeiten, pfeil: false) { SymbolKreis(symbol: "airplane") }
        case .unterkunftStart(let h, let wechsel):
            InselZeile(titel: h.name, unter: "Start" + (wechsel ? " · Check-out" + (h.checkOut.map { " \($0)" } ?? "") : ""), pfeil: false) {
                SymbolKreis(symbol: "bed.double")
            }
        case .unterkunftEnde(let h, let beides, let wechsel):
            InselZeile(titel: h.name,
                       unter: (beides ? "Start und Ziel" : "Ziel") + (wechsel ? " · Check-in" + (h.checkIn.map { " \($0)" } ?? "") : ""),
                       pfeil: false) {
                SymbolKreis(symbol: "bed.double")
            }
        case .weg(let a, let b, let art, _, let meter, _):
            Button {
                etappe = Etappe(von: a, nach: b, tag: t.schluessel, uhr: reise.uhrzeit(b.id) ?? reise.uhrzeit(a.id))
            } label: {
                WegZeile(art: art, meter: meter)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Weg von \(a.name) nach \(b.name): \(art.name), etwa \(art.minuten(meter)) Minuten")
        case .stopp(let o, let n):
            stoppZeile(o, nummer: n, t)
        case .platzhalter(let p, let anzahl):
            Button { platzhalter = p } label: {
                InselZeile(titel: p.name,
                           unter: (reise.uhrzeit(p.id).map { "\($0) · " } ?? "") + "Platzhalter · " +
                               (anzahl == 0 ? "noch keine Alternative" : anzahl == 1 ? "1 Alternative" : "\(anzahl) Alternativen")) {
                    Image(systemName: PlatzhalterBlatt.symbol(p))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Farbe.tag(t.nummer))
                        .frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(Farbe.tag(t.nummer), style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.6])))
                }
            }
            .buttonStyle(.plain)
        }
    }

    private func stoppZeile(_ o: Ort, nummer: Int, _ t: Tag) -> some View {
        let fertig = reise.erledigt(o.id)
        let fotos = reise.fotos(o.id)
        let ph = beobachter ? nil : reise.platzhalter(fuer: o.id)
        return VStack(alignment: .leading, spacing: 0) {
            Button { ort = o } label: {
                InselZeile(titel: o.name.isEmpty ? "Ohne Namen" : o.name, unter: unterzeile(o)) {
                    if o.art == "hotel" { SymbolKreis(symbol: "bed.double") }
                    else { TagKreis(nummer: t.nummer, groesse: 32, erledigt: fertig, zahl: nummer) }
                }
                .opacity(fertig ? 0.6 : 1)
            }
            .buttonStyle(.plain)
            if let ph {
                Button { platzhalter = ph } label: {
                    let n = reise.alternativen(ph.id).filter { $0.id != (o.unterortVon ?? o.id) }.count
                    Label(ph.name + (n > 0 ? " · \(n) \(n == 1 ? "Alternative" : "Alternativen")" : ""), systemImage: "arrow.left.arrow.right")
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(Farbe.text)
                        .padding(.horizontal, 10)
                        .frame(height: 28)
                        .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.plain)
                .padding(.leading, 60)
                .padding(.bottom, 8)
                .accessibilityLabel("Statt \(ph.name): Alternativen")
            }
            if !fotos.isEmpty {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(fotos, id: \.self) { f in
                            Button { galerie = GalerieAuswahl(fotos: fotos, start: f) } label: {
                                FotoKachel(reise: reise.id, foto: f, kante: 58)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.leading, 60)
                    .padding(.trailing, 16)
                }
                .scrollIndicators(.hidden)
                .padding(.bottom, 10)
            }
        }
    }

    private func unterzeile(_ o: Ort) -> String? {
        var t: [String] = []
        if let u = reise.uhrzeit(o.id) { t.append(u) }
        if o.art == "hotel" { t.append("Zwischenstopp in der Unterkunft") }
        else if let k = KategorieName.text(o) { t.append(k) }
        if let n = reise.notiz(o.id) { t.append(n) }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }

    private func tagebuch(_ text: String, highlight: Bool) -> some View {
        VStack(spacing: 6) {
            InselTitel(text: highlight ? "Tagebuch · Highlight" : "Tagebuch")
            Insel {
                Text(text)
                    .font(.system(size: 15))
                    .foregroundStyle(Farbe.text)
                    .padding(16)
            }
        }
    }
}

/// Weg zwischen zwei Stopps: Symbol der Art, geschätzte Dauer und Entfernung (wie `.leg.tleg`)
struct WegZeile: View {
    let art: Wegart
    let meter: Double

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: WegSymbol.weg(art))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(Farbe.leise)
                .frame(width: 26, height: 22)
                .background(Farbe.feld, in: Capsule())
            Text("ca. \(art.minuten(meter)) Min. · \(Geo.text(meter))")
                .font(.system(size: 13))
                .foregroundStyle(Farbe.leise)
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.5))
        }
        .padding(.leading, 19)
        .padding(.trailing, 16)
        .padding(.vertical, 4)
        .overlay(alignment: .leading) {
            // feine senkrechte Linie unter den Kreisen (Weg, keine Luftlinie auf der Karte)
            Rectangle().fill(Farbe.feld).frame(width: 2).padding(.leading, 31).padding(.vertical, -2)
                .hidden()
        }
        .contentShape(Rectangle())
    }
}

/// Waagerechte Leiste mit allen Tagen (Pastellkreise), gewählter Tag mit Ring
struct TagesLeiste: View {
    let tage: [Tag]
    @Binding var gewaehlt: String

    var body: some View {
        ScrollViewReader { leser in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    ForEach(tage) { t in
                        Button { gewaehlt = t.schluessel } label: {
                            TagKreis(nummer: t.nummer, groesse: 32)
                                .padding(3)
                                .overlay(Circle().stroke(t.schluessel == gewaehlt ? Farbe.text : .clear, lineWidth: 2))
                                .opacity(t.schluessel == gewaehlt ? 1 : 0.7)
                        }
                        .buttonStyle(.plain)
                        .id(t.schluessel)
                        .accessibilityLabel("Tag \(t.nummer), \(Datum.kurz(t.schluessel))")
                        .accessibilityAddTraits(t.schluessel == gewaehlt ? .isSelected : [])
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
            }
            .scrollIndicators(.hidden)
            .glassEffect(.regular, in: Capsule())
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .onAppear { leser.scrollTo(gewaehlt, anchor: .center) }
            .onChange(of: gewaehlt) { withAnimation(.smooth) { leser.scrollTo(gewaehlt, anchor: .center) } }
        }
    }
}
