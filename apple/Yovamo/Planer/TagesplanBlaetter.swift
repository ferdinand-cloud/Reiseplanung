import SwiftUI
import MapKit
import YovamoKern

/// Bereiche von unten zum Tagesplan (× rechts, Hauptaktion unten über die volle Breite):
/// Tag wählen (Stopp verschieben), Gemerkt einplanen, Tagebuch schreiben.

/// „Auf welchen Tag verschieben?“ (Vorbild `openDayPop` mit `dayPopMove`): Tage je Ziel, aktueller Tag gesperrt
struct TagWahlBlatt: View {
    let reise: Reise
    let ort: Ort
    let gewaehlt: (String) -> Void
    @Environment(\.dismiss) private var schliessen

    private var von: String? { reise.tag(von: ort.id) }
    private var schonDa: Set<String> {
        let wurzel = ort.unterortVon ?? ort.id
        var s = Set<String>()
        for t in reise.tage where t.schluessel != von {
            let l = reise.roh["order"]?[t.schluessel]?.textListe ?? []
            if l.contains(where: { $0 == wurzel || reise.orte[$0]?.unterortVon == wurzel }) { s.insert(t.schluessel) }
        }
        return s
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(reise.tage) { t in
                    let hier = t.schluessel == von, da = schonDa.contains(t.schluessel)
                    let n = reise.echteStopps(t.schluessel).count
                    Button {
                        gewaehlt(t.schluessel)
                        schliessen()
                    } label: {
                        HStack(spacing: 12) {
                            TagKreis(nummer: t.nummer, groesse: 32)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(TagesplanSeite.langesDatum(t)).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                Text((hier ? "aktueller Tag · " : da ? "schon eingeplant · " : "")
                                     + (n == 0 ? "noch leer" : n == 1 ? "1 Stopp" : "\(n) Stopps"))
                                    .font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                            }
                            Spacer()
                            if hier { Image(systemName: "checkmark").foregroundStyle(Farbe.akzent) }
                        }
                    }
                    .disabled(hier || da)
                }
            }
            .navigationTitle("Auf welchen Tag verschieben?")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }
}

/// Gemerkte Orte zum Einplanen an diesem Tag: die des Ziels, in dem man übernachtet, sonst alle
struct GemerktBlatt: View {
    let reise: Reise
    let tag: String
    var titel = "Gemerkt einplanen"
    var ohne: Set<String> = []
    /// Web „Dazwischen“ (`planins`): an Stelle `index` der Tagesreihenfolge einplanen (0 = am Anfang)
    var dazwischen: ((Ort, Int) -> Void)? = nil
    let gewaehlt: (Ort) -> Void
    @Environment(\.dismiss) private var schliessen

    /// Einfügestellen: „Am Anfang“, „Nach <Stopp>“ … (ohne letzte = Ans Ende)
    private var stellen: [(index: Int, text: String)] {
        let l = reise.roh["order"]?[tag]?.textListe ?? []
        guard !l.isEmpty else { return [] }
        var out: [(index: Int, text: String)] = [(0, "Am Anfang")]
        for (i, id) in l.enumerated().dropLast() {
            out.append((i + 1, "Nach „\(reise.orte[id]?.name ?? "Stopp")“"))
        }
        return out
    }

    private var eintraege: [Ort] { Self.liste(reise, tag).filter { !ohne.contains($0.id) } }

    /// Ziel des Tages (wie `tagZiel`), dazu dessen Gemerkte; ohne Ziel alle Gemerkten
    static func liste(_ r: Reise, _ k: String) -> [Ort] {
        if let zid = r.tagZiel[k], let z = r.planZiele.first(where: { $0.gespeicherteId == zid }) {
            let g = r.gemerkt(bei: z)
            if !g.isEmpty { return g }
        }
        return r.gemerkt
    }

    /// Suchgebiet: um die Stopps des Tages, sonst um das Ziel
    static func umgebung(_ r: Reise, _ k: String) -> MKCoordinateRegion? {
        let stopps = r.echteStopps(k).compactMap { o in o.breite.flatMap { la in o.laenge.map { (la, $0) } } }
        if let p = stopps.first {
            return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: p.0, longitude: p.1), latitudinalMeters: 20_000, longitudinalMeters: 20_000)
        }
        let z = r.tagZiel[k].flatMap { zid in r.planZiele.first { $0.gespeicherteId == zid } } ?? r.planZiele.first
        guard let l = z?.lage else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge), latitudinalMeters: 30_000, longitudinalMeters: 30_000)
    }

    var body: some View {
        NavigationStack {
            List {
                ForEach(eintraege) { o in
                    Button {
                        gewaehlt(o)
                        schliessen()
                    } label: {
                        HStack(spacing: 12) {
                            SymbolKreis(symbol: Kategorie.symbol(o))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(o.name.isEmpty ? "Ohne Namen" : o.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                if let u = KategorieName.text(o) ?? o.adresse {
                                    Text(u).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                                }
                            }
                            Spacer()
                            Image(systemName: "plus.circle").foregroundStyle(Farbe.akzent)
                        }
                    }
                    .contextMenu {
                        if let d = dazwischen, !stellen.isEmpty {
                            Button { gewaehlt(o); schliessen() } label: { Label("Ans Ende", systemImage: "arrow.down.to.line") }
                            Menu {
                                ForEach(stellen, id: \.index) { st in
                                    Button(st.text) { d(o, st.index); schliessen() }
                                }
                            } label: { Label("Dazwischen", systemImage: "arrow.right.to.line") }
                        }
                    }
                }
            }
            .overlay {
                if eintraege.isEmpty {
                    ContentUnavailableView("Nichts gemerkt", systemImage: "bookmark", description: Text("Gemerkte Orte erscheinen hier zum Einplanen."))
                }
            }
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
        }
        .presentationDetents([.medium, .large])
        .blattGrund()
        .presentationDragIndicator(.visible)
    }
}

/// Tagebuch eines Tages schreiben (`journal[Tag].text`)
struct TagebuchBlatt: View {
    let titel: String
    let fertig: (String) -> Void
    @State private var text: String
    @FocusState private var fokus: Bool
    @Environment(\.dismiss) private var schliessen
    private let alt: String

    init(text: String, titel: String, fertig: @escaping (String) -> Void) {
        self.titel = titel
        self.fertig = fertig
        self.alt = text
        _text = State(initialValue: text)
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                TextField("Was war heute?", text: $text, axis: .vertical)
                    .font(.system(size: 16))
                    .lineLimit(6...)
                    .focused($fokus)
                    .padding(16)
                    .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
                    .padding(.horizontal, 16)
                    .padding(.top, 8)
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .background(Farbe.grund)
            .navigationTitle(titel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) } }
            .safeAreaInset(edge: .bottom) {
                Button {
                    fertig(text)
                    schliessen()
                } label: {
                    Text("Speichern").font(.system(size: 16.5, weight: .semibold)).frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.glassProminent)
                .controlSize(.large)
                .disabled(text == alt)
                .padding(.horizontal, 18)
                .padding(.bottom, 8)
            }
            .onAppear { if alt.isEmpty { fokus = true } }
        }
        .presentationDetents([.large])
        .blattGrund()
        .presentationDragIndicator(.visible)
        .interactiveDismissDisabled(text != alt)
    }
}
