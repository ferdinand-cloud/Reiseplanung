import SwiftUI
import YovamoKern

/// Liste „Besucht“ als Bereich von unten auf der Karte (Ferdinand 13.12.2026: Liste in der Karte statt eigener Reiter).
/// Fotos-Thread (docs/funktionen/07 Nr. 1, 7.4) nach renderList der Web-App: Darstellung Alle · Orte · Highlights · Fotos
/// (Menü oben links statt Bereich von oben, Apple-Bedienung), Filter „Noch nicht bewertet“, Tage einklappen, Tag auf der Karte,
/// Zeile nach links wischen = „Karte“ und „Sichtbarkeit“, „Bewerten“ bei „Noch nicht bewertet“ (live über ein eigenes ReiseModell).
/// Inhalt aus Kern `BesuchtUebersicht`.
struct BesuchtListe: View {
    let start: Reise
    let gewaehlt: (Ort, String) -> Void
    @Environment(KontoModell.self) private var konto: KontoModell?   // optional: Vorschauen ohne Konto
    @Environment(\.dismiss) private var schliessen
    @Environment(\.reiseAufKarte) private var reiseAufKarte
    @AppStorage("rp-lstab") private var darstellung: BesuchtUebersicht.Darstellung = .orte   // Web lsTab = "places"
    @State private var filter: BesuchtUebersicht.Filter = .alle
    @State private var zu: Set<String> = []
    @State private var galerie: GalerieZiel?
    @State private var modell = ReiseModell()
    @State private var sichtbarOrt: SichtbarZiel?
    @State private var hinweis: UntenMeldung?

    struct SichtbarZiel: Identifiable { let id: String; let name: String }

    init(reise: Reise, gewaehlt: @escaping (Ort, String) -> Void) {
        self.start = reise
        self.gewaehlt = gewaehlt
    }

    /// aktueller Stand (live), sonst der übergebene
    private var reise: Reise { modell.reise ?? start }

    struct GalerieZiel: Identifiable { let fotos: [String]; let aktuell: String; var id: String { aktuell } }

    private var u: BesuchtUebersicht {
        let ich = konto?.uid ?? ""
        return BesuchtUebersicht(reise, ich: ich, besitzer: ich)
    }

    var body: some View {
        let u = u
        NavigationStack {
            List {
                switch darstellung {
                case .alle: alle(u)
                case .orte: orte(u)
                case .highlights: highlights(u)
                case .fotos: fotos(u)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(reise.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) { auswahl(u) }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(role: .close) { schliessen() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                        .tint(Farbe.text)
                }
            }
            .fullScreenCover(item: $galerie) { g in
                FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.aktuell, modell: modell)
            }
            .sheet(item: $sichtbarOrt) { z in
                // Sichtbarkeit je Ort (placevispick) mit den Rückfragen des gemeinsamen Knopfs
                NavigationStack {
                    VStack(alignment: .leading, spacing: 14) {
                        Text("Wer sieht „\(z.name)“?").font(.subheadline).foregroundStyle(Farbe.leise)
                        SichtbarkeitKnopf(modell: modell, ort: z.id)
                        Spacer(minLength: 0)
                    }
                    .padding(20)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .navigationTitle("Sichtbarkeit")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(role: .close) { sichtbarOrt = nil } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                                .tint(Farbe.text)
                        }
                    }
                }
                .presentationDetents([.height(220)])
                .blattGrund()
            }
            .untenMeldung($hinweis)
        }
        .task(id: start.id) {
            guard FirebaseStart.an, let ich = konto?.uid else { return }
            modell.starten(id: start.id, uid: ich, beobachter: false)
        }
    }

    // MARK: Menü „Darstellung“ (fbopen/fbtab der Web-App)

    private func auswahl(_ u: BesuchtUebersicht) -> some View {
        Menu {
            Picker("Darstellung", selection: $darstellung) {
                ForEach(BesuchtUebersicht.Darstellung.allCases, id: \.self) { d in
                    Label("\(Self.titel(d)) · \(u.anzahl(d))", systemImage: Self.symbol(d)).tag(d)
                }
            }
            if darstellung == .orte {
                Picker("Filter", selection: $filter) {
                    Text("Alle besuchten · \(u.besucht.count)").tag(BesuchtUebersicht.Filter.alle)
                    Text("Noch nicht bewertet · \(u.unbewertet.count)").tag(BesuchtUebersicht.Filter.unbewertet)
                }
            }
        } label: {
            HStack(spacing: 4) {
                Text(Self.titel(darstellung))
                if darstellung == .orte, filter == .unbewertet { Image(systemName: "line.3.horizontal.decrease") }
                Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
            }
            .font(.system(size: 15, weight: .semibold))
            .foregroundStyle(Farbe.text)
        }
        .menuActionDismissBehavior(.disabled)
    }

    static func titel(_ d: BesuchtUebersicht.Darstellung) -> String {
        switch d { case .alle: "Alle"; case .orte: "Orte"; case .highlights: "Highlights"; case .fotos: "Fotos" }
    }
    static func symbol(_ d: BesuchtUebersicht.Darstellung) -> String {
        switch d { case .alle: "square.grid.2x2"; case .orte: "mappin"; case .highlights: "star"; case .fotos: "camera" }
    }

    // MARK: Darstellungen

    @ViewBuilder private func alle(_ u: BesuchtUebersicht) -> some View {
        let hl = u.highlightOrte
        if u.anzahl(.alle) == 0 {
            leer("mappin", "Noch nichts erlebt. Abgehakte Stopps, Highlights und Fotos erscheinen hier.")
        }
        ForEach(u.tage) { t in
            let vs = u.besucht.filter { $0.tag == t.schluessel }
            let hx = u.highlights.filter { $0.tag == t.schluessel && $0.ort == nil }
            let ps = u.fotos.filter { $0.tag == t.schluessel }
            let n = vs.count + hx.count + (ps.isEmpty ? 0 : 1)
            if n > 0 {
                Section {
                    if !zu.contains(t.schluessel) {
                        ForEach(vs, id: \.ort) { v in zeile(v.ort, tag: t.schluessel, highlight: hl.contains(v.ort), u: u) }
                        ForEach(hx, id: \.name) { x in
                            Label { VStack(alignment: .leading) { Text(x.name); Text("Highlight des Tages").font(.footnote).foregroundStyle(Farbe.leise) } }
                                icon: { Image(systemName: "star.fill").foregroundStyle(Farbe.leise) }
                        }
                        if !ps.isEmpty { raster(ps) }
                    }
                } header: { kopf(t, "\(n) \(n == 1 ? "Eintrag" : "Einträge")", karte: !vs.isEmpty) }
            }
        }
        let ohne = u.fotos.filter { $0.tag == nil }
        if !ohne.isEmpty { Section("Ohne Tag") { raster(ohne) } }
    }

    @ViewBuilder private func orte(_ u: BesuchtUebersicht) -> some View {
        let liste = filter == .unbewertet ? u.unbewertet : u.besucht
        if u.besucht.isEmpty {
            leer("mappin", "Noch keine besuchten Orte. Abgehakte Stopps erscheinen hier.")
        } else if liste.isEmpty {
            leer("checkmark", "Alle besuchten Orte sind bewertet.")
        }
        ForEach(u.tage) { t in
            let vs = liste.filter { $0.tag == t.schluessel }
            if !vs.isEmpty {
                Section {
                    if !zu.contains(t.schluessel) {
                        ForEach(vs, id: \.ort) { v in
                            HStack(spacing: 8) {
                                zeile(v.ort, tag: t.schluessel, highlight: false, u: u)
                                if filter == .unbewertet { bewerten(v.ort) }
                            }
                        }
                    }
                } header: { kopf(t, "\(vs.count) \(vs.count == 1 ? "Ort" : "Orte")", karte: true) }
            }
        }
    }

    @ViewBuilder private func highlights(_ u: BesuchtUebersicht) -> some View {
        if u.highlights.isEmpty, u.beste.isEmpty {
            leer("star", "Noch keine Highlights. Markiere in der Bewertung eines Ortes „Highlight des Tages“ oder bewerte Orte mit Outstanding oder Must Have.")
        }
        if !u.highlights.isEmpty {
            Section("Highlights der Tage") {
                ForEach(u.highlights, id: \.tag) { x in
                    if let o = x.ort { zeile(o, tag: x.tag, highlight: false, u: u, unter: tagText(x.tag)) }
                    else { VStack(alignment: .leading) { Text(x.name); Text(tagText(x.tag)).font(.footnote).foregroundStyle(Farbe.leise) } }
                }
            }
        }
        if !u.beste.isEmpty {
            Section("Bestbewertet") {
                ForEach(u.beste, id: \.ort) { v in zeile(v.ort, tag: v.tag, highlight: false, u: u, unter: tagText(v.tag)) }
            }
        }
    }

    @ViewBuilder private func fotos(_ u: BesuchtUebersicht) -> some View {
        if u.fotos.isEmpty { leer("camera", "Noch keine Fotos in dieser Reise.") }
        ForEach(u.tage) { t in
            let ps = u.fotos.filter { $0.tag == t.schluessel }
            if !ps.isEmpty {
                Section {
                    if !zu.contains(t.schluessel) { raster(ps) }
                } header: { kopf(t, "\(ps.count) \(ps.count == 1 ? "Foto" : "Fotos")", karte: false) }
            }
        }
        let ohne = u.fotos.filter { $0.tag == nil }
        if !ohne.isEmpty { Section("Ohne Tag") { raster(ohne) } }
    }

    // MARK: Bausteine

    /// Tag-Kopf (lsDh): Tageskreis und Datum, „n Orte ⌄“ klappt zu/auf, Karte-Knopf zeigt den Tag auf der Karte
    private func kopf(_ t: Tag, _ zahl: String, karte: Bool) -> some View {
        HStack(spacing: 8) {
            Button {
                withAnimation(.snappy) { if zu.contains(t.schluessel) { zu.remove(t.schluessel) } else { zu.insert(t.schluessel) } }
            } label: {
                HStack(spacing: 6) {
                    TagKopf(tag: t)
                    Spacer(minLength: 4)
                    Text(zahl).font(.footnote).foregroundStyle(Farbe.leise).textCase(nil)
                    Image(systemName: "chevron.down")
                        .font(.system(size: 10, weight: .semibold)).foregroundStyle(Farbe.leise)
                        .rotationEffect(.degrees(zu.contains(t.schluessel) ? -90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint(zu.contains(t.schluessel) ? "aufklappen" : "zuklappen")
            if karte, let reiseAufKarte {
                Button {
                    schliessen()
                    reiseAufKarte(reise.id, t.schluessel)
                } label: {
                    Image(systemName: "map").font(.system(size: 13)).foregroundStyle(Farbe.akzent)
                        .frame(width: 30, height: 30).background(Farbe.feld, in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Tag auf der Karte")
            }
        }
    }

    /// Zeile (row): Foto oder Symbol, Name, Uhrzeit · Kategorie bzw. Tag, Bewertung grau; nach links wischen = Karte
    private func zeile(_ id: String, tag: String, highlight: Bool, u: BesuchtUebersicht, unter: String? = nil) -> some View {
        let o = reise.orte[id]
        let ph = reise.fotos(id)
        return Button {
            if let o { gewaehlt(o, tag); schliessen() }
        } label: {
            HStack(spacing: 12) {
                Group {
                    if let f = ph.last {
                        FotoFlaeche(quelle: .reise(reise: reise.id, foto: f), kante: 44)
                    } else {
                        Image(systemName: o.map { Kategorie.symbol($0) } ?? "mappin").font(.system(size: 15)).foregroundStyle(Farbe.leise)
                    }
                }
                .frame(width: 44, height: 44)
                .background(Farbe.feld)
                .clipShape(RoundedRectangle(cornerRadius: 10))
                VStack(alignment: .leading, spacing: 2) {
                    Text(o?.name ?? "").font(.system(size: 15.5)).foregroundStyle(Farbe.text).lineLimit(1)
                    // wie Web row(): (Sichtbarkeit) Uhrzeit · Kategorie (oder Tag) · Bewertung · n Fotos
                    let grund = unter.map { [$0] } ?? [reise.uhrzeit(id), o.map { Kategorie.name($0.kategorie) }]
                    let teile = ([highlight ? "Highlight" : nil] + grund
                                 + [Bewertung.name(u.bewertung(id) == 0 ? nil : u.bewertung(id)),
                                    ph.isEmpty ? nil : "\(ph.count) \(ph.count == 1 ? "Foto" : "Fotos")"])
                        .compactMap { $0 }.filter { !$0.isEmpty }
                    let stufe = Sichtbarkeit.stufe(reise.roh, ort: id)
                    if !teile.isEmpty || stufe != .reise {
                        HStack(spacing: 4) {
                            if stufe != .reise, o?.art != "hotel" {
                                Image(systemName: Self.sichtSymbol(stufe)).font(.system(size: 11)).foregroundStyle(Farbe.leise)
                                    .accessibilityLabel("Sichtbarkeit")
                            }
                            Text(teile.joined(separator: " · ")).font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                    }
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.6))
            }
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if let o, o.art != "hotel", modell.reise != nil {
                Button { sichtbarOrt = SichtbarZiel(id: id, name: o.name) } label: {
                    Label("Sichtbarkeit", systemImage: Self.sichtSymbol(Sichtbarkeit.stufe(reise.roh, ort: id)))
                }
                .tint(Farbe.leise)
            }
            if let o, o.hatLage {
                Button { gewaehlt(o, tag); schliessen() } label: { Label("Karte", systemImage: "map") }
                    .tint(Farbe.akzent)
            }
        }
    }

    static func sichtSymbol(_ s: Sichtbarkeit.Stufe) -> String {
        switch s { case .privat: "lock"; case .reise: "suitcase"; case .freunde: "person.2"; case .alle: "globe" }
    }

    /// „Bewerten“ (ratepick) bei „Noch nicht bewertet“: Stufen wie die Web-App
    private func bewerten(_ ort: String) -> some View {
        Menu {
            ForEach(Bewertung.stufen, id: \.code) { s in
                Button(s.name) {
                    guard let ich = konto?.uid else { return }
                    Task {
                        if let f = await modell.aendern(.bewertung(ort: ort, uid: ich, stufe: s.code)) {
                            hinweis = UntenMeldung(f, fehler: true)
                        }
                    }
                }
            }
        } label: {
            Label("Bewerten", systemImage: "star").font(.system(size: 13, weight: .medium))
                .padding(.horizontal, 10).padding(.vertical, 6)
                .background(Farbe.feld, in: Capsule())
        }
        .disabled(modell.reise == nil)
    }

    /// Fotos als Raster (ls-grid); Tipp öffnet die Galerie mit allen Fotos der Gruppe
    private func raster(_ ps: [BesuchtUebersicht.Foto]) -> some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 3), spacing: 3) {
            ForEach(ps, id: \.foto) { x in
                Button { galerie = GalerieZiel(fotos: ps.map(\.foto), aktuell: x.foto) } label: {
                    Color.clear.aspectRatio(1, contentMode: .fit)
                        .overlay { FotoFlaeche(quelle: .reise(reise: reise.id, foto: x.foto), kante: 120) }
                        .clipped()
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Foto von \(reise.orte[x.ort]?.name ?? "")")
            }
        }
        .listRowInsets(EdgeInsets(top: 3, leading: 3, bottom: 3, trailing: 3))
    }

    private func leer(_ symbol: String, _ text: String) -> some View {
        Label { Text(text).font(.subheadline).foregroundStyle(Farbe.leise) } icon: { Image(systemName: symbol).foregroundStyle(Farbe.leise) }
            .listRowBackground(Color.clear)
    }

    private func tagText(_ schluessel: String) -> String {
        guard let t = reise.tage.first(where: { $0.schluessel == schluessel }) else { return "" }
        return "Tag \(t.nummer) · " + (t.datum?.formatted(.dateTime.weekday(.abbreviated).day().month(.twoDigits).locale(Locale(identifier: "de_DE"))) ?? "")
    }
}
