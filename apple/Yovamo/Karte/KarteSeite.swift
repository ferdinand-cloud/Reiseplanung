import SwiftUI
import MapKit
import YovamoKern

/// Karte (Apple Karten, Ferdinand 13.12.2026): Stopps der gewählten Reise als nummerierte Punkte
/// in der Tagesfarbe. Keine Luftlinien zwischen Stopps (Regel); echte Wege folgen mit den Routen.
struct KarteSeite: View {
    let uid: String
    let reisen: ReisenModell
    /// Treffer aus dem Such-Reiter: Karte fliegt hin und zeigt eine Markierung.
    @Binding var suchZiel: OrtTreffer?
    @State private var gewaehlteId: String?
    @State private var tag: String?          // nil = alle Tage
    @State private var modell = ReiseModell()
    @State private var kamera: MapCameraPosition = .automatic
    @State private var auswahl: String?
    @State private var etappe: Etappe?
    @State private var weg: OEPNV.Verbindung?
    @State private var wegeModell = KartenWegeModell()
    @State private var besuchtOffen = false
    @State private var gemerktOffen = false
    @State private var ortBlatt: OrtAuswahl?
    /// Welt-Ansicht (Web: Kapsel „Welt“, 24-karte-v1): alle Reisen auf dem Globus, Tipp öffnet die Reise
    @State private var welt = false
    @State private var weltModell = WeltModell()

    nonisolated struct OrtAuswahl: Identifiable { let ort: Ort; let tag: String; var id: String { ort.id } }

    private var beobachter: Bool { kopf?.istBeobachter(uid) ?? true }
    private var tagesWege: [KartenWeg] {
        guard let r = modell.reise, let t = tag else { return [] }
        return r.kartenWege(tag: t, beobachter: beobachter)
    }

    private var kopf: ReiseKopf? {
        reisen.reisen.first { $0.id == gewaehlteId } ?? reisen.reisen.first
    }

    var body: some View {
        NavigationStack {
            Map(position: $kamera, selection: $auswahl) {
                if welt {
                    ForEach(weltModell.staedte + weltModell.geplant) { p in
                        Annotation(p.name, coordinate: CLLocationCoordinate2D(latitude: p.breite, longitude: p.laenge), anchor: .center) {
                            Button {
                                gewaehlteId = p.reise
                                welt = false
                            } label: {
                                Circle()
                                    .fill(p.art == "v" ? Farbe.akzent : Color.white)
                                    .overlay(Circle().stroke(p.art == "v" ? Color.white : Farbe.akzent, lineWidth: 2))
                                    .frame(width: 16, height: 16)
                                    .shadow(radius: 2)
                            }
                            .accessibilityLabel("\(p.reiseName): \(p.name)")
                        }
                    }
                }
                // Freunde als Profilbilder (Thread „Standort und Startseite“, Ordner Standort/)
                FreundeAufKarte()
                if !welt, let r = modell.reise, let t = tag, let tg = r.tage.first(where: { $0.schluessel == t }) {
                    KartenWegeAufKarte(wege: tagesWege, linien: wegeModell.linien, farbe: Farbe.tag(tg.nummer))
                }
                if let weg { VerbindungAufKarte(v: weg) }
                if let z = suchZiel {
                    Marker(z.name, systemImage: Kategorie.symbol(z.kategorie),
                           coordinate: CLLocationCoordinate2D(latitude: z.breite, longitude: z.laenge))
                        .tint(Farbe.akzent)
                }
                if !welt, let r = modell.reise {
                    ForEach(punkte(r)) { p in
                        Annotation(p.ort.name, coordinate: p.koordinate, anchor: .center) {
                            Punkt(nummer: p.nummer, farbe: Farbe.tag(p.tagNummer), erledigt: r.erledigt(p.ort.id),
                                  gewaehlt: auswahl == p.id)
                        }
                        .tag(p.id)
                        .annotationTitles(auswahl == p.id ? .visible : .hidden)
                    }
                }
            }
            .mapStyle(.standard(elevation: .realistic, pointsOfInterest: .including([.cafe, .restaurant, .museum, .park, .publicTransport])))
            .mapControls {
                MapCompass()
                MapScaleView()
            }
            .onMapCameraChange(frequency: .onEnd) { c in
                // Kartenbreite in Metern: nahe Freunde werden ab ~40 pt Abstand gebündelt
                FreundeStandort.shared.kartenBreite = c.region.span.longitudeDelta * 111_320 * max(0.05, cos(c.region.center.latitude * .pi / 180))
            }
            // Startseite je nach Lage (Ordner Start/): innen, damit Kopfleiste oben und Tagesfeld unten am Rand bleiben
            .startseite(uid: uid, reisen: reisen, gewaehlteId: $gewaehlteId, tag: $tag, welt: $welt, auswahl: $auswahl,
                        drehen: { k in kamera = .camera(MapCamera(centerCoordinate: k, distance: 22_000_000)) }) { id in
                weltModell.staedte.first { $0.reise == id }.map { CLLocationCoordinate2D(latitude: $0.breite, longitude: $0.laenge) }
            }
            .safeAreaInset(edge: .top) { kopfleiste }
            .safeAreaInset(edge: .bottom) {
                if !welt, let r = modell.reise, let t = tag {
                    TagesFeld(reise: r, tag: t, auswahl: $auswahl) { von, nach in
                        weg = nil
                        etappe = Etappe(von: von, nach: nach, tag: t, uhr: r.uhrzeit(von.id))
                    }
                        .padding(.horizontal, 12)
                        .padding(.bottom, 6)
                }
            }
            .toolbarVisibility(.hidden, for: .navigationBar)
            .onChange(of: suchZiel) { _, z in
                guard let z else { return }
                withAnimation {
                    kamera = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: z.breite, longitude: z.laenge),
                                                        latitudinalMeters: 1200, longitudinalMeters: 1200))
                }
            }
            .sheet(item: $etappe) { e in
                VerbindungenAnsicht(etappe: e, gewaehlt: $weg)
            }
            .sheet(isPresented: $besuchtOffen) {
                if let r = modell.reise {
                    BesuchtListe(reise: r) { o, t in
                        tag = t
                        if let la = o.breite, let lo = o.laenge {
                            withAnimation(.smooth) {
                                kamera = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: la, longitude: lo),
                                                                    latitudinalMeters: 900, longitudinalMeters: 900))
                            }
                        }
                    }
                }
            }
            .sheet(isPresented: $gemerktOffen) {
                if let r = modell.reise {
                    GemerktListe(reise: r, tag: tag) { o in
                        if let la = o.breite, let lo = o.laenge {
                            withAnimation(.smooth) {
                                kamera = .region(MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: la, longitude: lo),
                                                                    latitudinalMeters: 900, longitudinalMeters: 900))
                            }
                        }
                    }
                    .environment(modell)
                }
            }
            .sheet(item: $ortBlatt, onDismiss: { auswahl = nil }) { a in
                if let r = modell.reise {
                    OrtBlatt(reise: r, ort: a.ort, tag: a.tag)
                        .environment(modell)
                        .presentationDetents([.medium, .large])
                }
            }
            .onChange(of: auswahl) { _, id in
                guard let id, let r = modell.reise, let o = r.orte[id] else { return }
                ortBlatt = OrtAuswahl(ort: o, tag: tag ?? r.tag(von: id) ?? "")
            }
            .task(id: tagesWege.map(\.id).joined(separator: ",")) { wegeModell.laden(tagesWege) }
            .overlay {
                if reisen.laedt { ProgressView() }
                else if reisen.reisen.isEmpty {
                    ContentUnavailableView("Noch keine Reise", systemImage: "suitcase",
                                           description: Text("Lege deine erste Reise vorerst in der Web-App an."))
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 24))
                        .padding(40)
                }
            }
        }
        .task(id: kopf?.id) {
            guard let k = kopf else { return }
            tag = nil
            auswahl = nil
            modell.starten(id: k.id, uid: uid, beobachter: k.istBeobachter(uid))
            tag = Self.startTag(k)
        }
        .onChange(of: welt) { _, an in
            if an {
                weltModell.starten(ich: uid)
                withAnimation(.smooth(duration: 0.8)) {
                    kamera = .camera(MapCamera(centerCoordinate: CLLocationCoordinate2D(latitude: 35, longitude: 10), distance: 22_000_000))
                }
            } else {
                withAnimation(.smooth) { kamera = .automatic }
            }
        }
        .onChange(of: tag) { weg = nil; withAnimation(.smooth) { kamera = .automatic } }
        .onChange(of: weg?.id) { if weg != nil { withAnimation(.smooth) { kamera = .automatic } } }
        .onChange(of: modell.reise?.id) { withAnimation(.smooth) { kamera = .automatic } }
    }

    /// Laufende Reise: heute; sonst alle Tage
    static func startTag(_ k: ReiseKopf) -> String? {
        let heute = heuteSchluessel()
        return k.status(heute: heute) == .jetzt ? heute : nil
    }

    // MARK: Kopfleiste (Reise wählen + Tage)

    private var kopfleiste: some View {
        VStack(spacing: 8) {
            HStack {
                Menu {
                    Button {
                        welt = true
                    } label: {
                        Label("Welt", systemImage: "globe.europe.africa")
                    }
                    Divider()
                    ForEach(reisen.reisen) { r in
                        Button {
                            gewaehlteId = r.id
                            welt = false
                        } label: {
                            if r.id == kopf?.id { Label(r.name, systemImage: "checkmark") } else { Text(r.name) }
                        }
                    }
                } label: {
                    HStack(spacing: 6) {
                        if welt { Image(systemName: "globe.europe.africa").foregroundStyle(Farbe.text) }
                        Text(welt ? "Welt" : (kopf?.name ?? "Reise"))
                            .font(.system(size: 15.5, weight: .semibold))
                            .foregroundStyle(Farbe.text)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Farbe.leise)
                    }
                    .padding(.horizontal, 16)
                    .frame(height: 40)
                    .glassEffect(.regular.interactive(), in: Capsule())
                }
                .disabled(reisen.reisen.isEmpty)
                Spacer()
                FreundeKnopf(uid: uid) { c, genau in
                    withAnimation(.smooth) {
                        kamera = .region(MKCoordinateRegion(center: c, latitudinalMeters: genau ? 1500 : 20_000, longitudinalMeters: genau ? 1500 : 20_000))
                    }
                }
                if !welt, modell.reise != nil {
                    Button { besuchtOffen = true } label: {
                        Image(systemName: "list.bullet")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Farbe.text)
                            .frame(width: 40, height: 40)
                            .glassEffect(.regular.interactive(), in: Circle())
                    }
                    .accessibilityLabel("Besucht")
                    Button { gemerktOffen = true } label: {
                        Image(systemName: "bookmark")
                            .font(.system(size: 16, weight: .medium))
                            .foregroundStyle(Farbe.text)
                            .frame(width: 40, height: 40)
                            .glassEffect(.regular.interactive(), in: Circle())
                    }
                    .accessibilityLabel("Gemerkt")
                }
            }
            if !welt, let r = modell.reise, !r.tage.isEmpty {
                TageLeiste(tage: r.tage, gewaehlt: $tag)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
    }

    // MARK: Punkte

    nonisolated struct KartenPunkt: Identifiable {
        let id: String
        let ort: Ort
        let nummer: Int
        let tagNummer: Int
        let koordinate: CLLocationCoordinate2D
    }

    private func punkte(_ r: Reise) -> [KartenPunkt] {
        let tage = r.tage.filter { tag == nil || $0.schluessel == tag }
        var p: [KartenPunkt] = []
        var gesehen = Set<String>()
        for t in tage {
            var n = 0
            for o in r.stopps(t.schluessel) {
                guard let la = o.breite, let lo = o.laenge else { continue }
                n += 1
                guard gesehen.insert(o.id).inserted else { continue }
                p.append(KartenPunkt(id: o.id, ort: o, nummer: n, tagNummer: t.nummer,
                                     koordinate: CLLocationCoordinate2D(latitude: la, longitude: lo)))
            }
        }
        return p
    }
}

/// Nummerierter Kreis in der Tagesfarbe, Zahl weiß; erledigt blasser
struct Punkt: View {
    let nummer: Int
    let farbe: Color
    let erledigt: Bool
    let gewaehlt: Bool

    var body: some View {
        Text("\(nummer)")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: 26, height: 26)
            .background(farbe, in: Circle())
            .overlay(Circle().stroke(.white, lineWidth: 2))
            .shadow(color: .black.opacity(0.18), radius: 3, y: 1)
            .opacity(erledigt ? 0.55 : 1)
            .scaleEffect(gewaehlt ? 1.25 : 1)
            .animation(.spring(duration: 0.3, bounce: 0.3), value: gewaehlt)
    }
}

/// Waagerechte Leiste: „Alle“ + Tage als Pastellkreise
struct TageLeiste: View {
    let tage: [Tag]
    @Binding var gewaehlt: String?

    var body: some View {
        ScrollViewReader { leser in
            ScrollView(.horizontal) {
                HStack(spacing: 8) {
                    Button { gewaehlt = nil } label: {
                        Text("Alle")
                            .font(.system(size: 13.5, weight: .medium))
                            .foregroundStyle(gewaehlt == nil ? .white : Farbe.text)
                            .padding(.horizontal, 12)
                            .frame(height: 32)
                            .background(gewaehlt == nil ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Color.clear), in: Capsule())
                    }
                    ForEach(tage) { t in
                        Button { gewaehlt = t.schluessel } label: {
                            Text("\(t.nummer)")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                                .frame(width: 32, height: 32)
                                .background(Farbe.tag(t.nummer), in: Circle())
                                .overlay(Circle().stroke(gewaehlt == t.schluessel ? Farbe.text : .clear, lineWidth: 2))
                                .opacity(gewaehlt == nil || gewaehlt == t.schluessel ? 1 : 0.6)
                        }
                        .id(t.schluessel)
                        .accessibilityLabel("Tag \(t.nummer)")
                    }
                }
                .padding(.horizontal, 6)
                .padding(.vertical, 4)
            }
            .scrollIndicators(.hidden)
            .glassEffect(.regular, in: Capsule())
            .onAppear { if let g = gewaehlt { leser.scrollTo(g, anchor: .center) } }
            .onChange(of: gewaehlt) { if let g = gewaehlt { withAnimation { leser.scrollTo(g, anchor: .center) } } }
        }
    }
}

/// Unten: die Stopps des Tages als Glasinsel (kompakt, scrollbar)
struct TagesFeld: View {
    let reise: Reise
    let tag: String
    @Binding var auswahl: String?
    var etappeWaehlen: (Ort, Ort) -> Void = { _, _ in }

    var body: some View {
        let stopps = reise.stopps(tag)
        VStack(alignment: .leading, spacing: 0) {
            if stopps.isEmpty {
                Text("Noch nichts geplant")
                    .font(.system(size: 13.5))
                    .foregroundStyle(Farbe.leise)
                    .padding(16)
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(Array(stopps.enumerated()), id: \.element.id) { i, o in
                            if i > 0, stopps[i - 1].hatLage, o.hatLage {
                                Button { etappeWaehlen(stopps[i - 1], o) } label: {
                                    Label("Verbindungen", systemImage: "tram")
                                        .font(.system(size: 12.5, weight: .medium))
                                        .foregroundStyle(Farbe.akzent)
                                        .padding(.leading, 58)
                                        .padding(.vertical, 2)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("ÖPNV-Verbindungen von \(stopps[i - 1].name) nach \(o.name)")
                            }
                            Button { auswahl = o.id } label: {
                                StoppZeile(ort: o, reise: reise)
                                    .padding(.horizontal, 14)
                                    .padding(.vertical, 8)
                                    .background(auswahl == o.id ? Farbe.feld : .clear)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxHeight: 210)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 24))
    }
}
