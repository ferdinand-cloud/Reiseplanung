import SwiftUI
import FirebaseAuth
import YovamoKern

/// „Auf Tage verteilen“ (`openDaySug`): Vorschlag je Tag ansehen, dann übernehmen. Bereits geplante Stopps bleiben.
struct VerteilenBlatt: View {
    let reise: Reise
    let pool: [Ort]
    let uebernehmen: ([GemerktVerteilung]) -> Void
    @Environment(\.dismiss) private var schliessen

    private var plan: [GemerktVerteilung] { reise.gemerktVerteilen(pool, heute: heuteSchluessel()) }

    var body: some View {
        let p = plan
        let mitLage = pool.filter { Lage.von($0.roh) != nil }.count
        NavigationStack {
            List {
                if !p.isEmpty {
                    Section {
                        Text("\(mitLage == 1 ? "1 Ort" : "\(mitLage) Orte") nach Nähe gruppiert"
                             + (mitLage < pool.count ? " (Orte ohne Adresse bleiben gemerkt)" : "") + ". Bereits geplante Stopps bleiben.")
                            .font(.system(size: 14))
                            .foregroundStyle(Farbe.leise)
                            .listRowBackground(Color.clear)
                    }
                }
                ForEach(p, id: \.tag.schluessel) { v in
                    Section {
                        ForEach(v.orte) { o in
                            HStack(spacing: 12) {
                                SymbolKreis(symbol: Kategorie.symbol(o), groesse: 28)
                                Text(o.name).font(.system(size: 15)).foregroundStyle(Farbe.text)
                            }
                        }
                    } header: {
                        HStack(spacing: 8) {
                            TagKreis(nummer: v.tag.nummer, groesse: 22)
                            Text(Datum.kurz(v.tag.schluessel))
                            Spacer()
                            Text((v.vorher > 0 ? "\(v.vorher) geplant + " : "") + "\(v.orte.count) neu").textCase(nil)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .overlay {
                if p.isEmpty {
                    ContentUnavailableView(mitLage == 0 ? "Keine Orte mit Adresse" : "Keine Reisetage mehr übrig",
                                           systemImage: "calendar",
                                           description: Text(mitLage == 0 ? "Die angezeigten gemerkten Orte brauchen eine Adresse." : ""))
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !p.isEmpty {
                    Button {
                        uebernehmen(p)
                        schliessen()
                    } label: {
                        Text("Übernehmen").font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
            .navigationTitle("Auf Tage verteilen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
        }
        .presentationDetents([.large])
        .blattGrund()
    }
}

/// „Aus deinen Zielen übernehmen“ (`zOffer`/`zTake`): gemerkte Orte aus passenden Zielen, einzeln abwählbar
struct ZieleUebernehmenBlatt: View {
    let reise: Reise
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @State private var ziele = ZieleModell.shared
    @State private var ab: Set<String> = []
    @State private var meldung: String?
    var body: some View {
        let angebot = GemerktZiele.angebot(fuer: modell?.reise ?? reise, ziele: ziele.ziele)
        let gruppen = Dictionary(grouping: angebot, by: \.ziel)
        let folge = angebot.map(\.ziel).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        let gewaehlt = angebot.filter { !ab.contains($0.id) }
        NavigationStack {
            List {
                if !angebot.isEmpty {
                    Section {
                        Text("Was du in dieser Reise besuchst und bewertest, siehst du danach auch im Ziel.")
                            .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                            .listRowBackground(Color.clear)
                    }
                }
                ForEach(folge, id: \.self) { zid in
                    Section(gruppen[zid]?.first?.zielName ?? "Ziel") {
                        ForEach(gruppen[zid] ?? []) { a in
                            Button {
                                if ab.contains(a.id) { ab.remove(a.id) } else { ab.insert(a.id) }
                            } label: {
                                HStack(spacing: 12) {
                                    SymbolKreis(symbol: Kategorie.symbol(a.ort))
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(a.ort.name).font(.system(size: 15.5, weight: .medium)).foregroundStyle(Farbe.text)
                                        if let u = KategorieName.text(a.ort) ?? a.ort.adresse {
                                            Text(u).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    Image(systemName: ab.contains(a.id) ? "circle" : "checkmark.circle.fill")
                                        .font(.system(size: 20))
                                        .foregroundStyle(ab.contains(a.id) ? Farbe.leise : Farbe.akzent)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .overlay {
                if ziele.laedt { ProgressView() }
                else if angebot.isEmpty {
                    ContentUnavailableView("Nichts zu übernehmen", systemImage: "bookmark",
                                           description: Text("In deinen gemerkten Zielen rund um diese Reise gibt es keine weiteren Orte."))
                }
            }
            .safeAreaInset(edge: .bottom) {
                if !angebot.isEmpty {
                    Button {
                        let a = GemerktZiele.uebernehmen(gewaehlt) { ReiseBearbeiten.neueId("w") }
                        Task {
                            meldung = await modell?.aendern(.gemerkt(a))
                            if meldung == nil { schliessen() }
                        }
                    } label: {
                        Text(gewaehlt.count == 1 ? "1 Ort übernehmen" : "\(gewaehlt.count) Orte übernehmen")
                            .font(.headline).frame(maxWidth: .infinity).padding(.vertical, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(gewaehlt.isEmpty)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 8)
                }
            }
            .navigationTitle("Aus Zielen übernehmen")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text) }
            }
            .speicherMeldung($meldung)
        }
        .task { ziele.starten(uid: eigeneUid()) }
    }
}

/// Hinweis auf der Reiseseite einer neuen, noch leeren Reise (`zOfferHint`): gemerkte Orte aus passenden Zielen übernehmen.
/// Lädt die Ziele nur, solange die Reise noch keine Orte hat.
struct ZieleAngebotHinweis: View {
    let reise: Reise
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @State private var ziele = ZieleModell.shared
    @State private var offen = false

    private var leer: Bool { !reise.orte.values.contains { $0.kategorie != "hotel" && $0.art != "hotel" } }

    var body: some View {
        let a = leer && (modell?.kannAendern ?? false) ? GemerktZiele.angebot(fuer: reise, ziele: ziele.ziele) : []
        let namen = a.map(\.zielName).reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
        Group {
            if !a.isEmpty {
                Button { offen = true } label: {
                    HStack(spacing: 12) {
                        SymbolKreis(symbol: "bookmark")
                        VStack(alignment: .leading, spacing: 2) {
                            Text(a.count == 1 ? "1 gemerkter Ort" : "\(a.count) gemerkte Orte")
                                .font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text)
                            Text("aus " + namen.map { "„\($0)“" }.joined(separator: ", "))
                                .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(1)
                        }
                        Spacer()
                        Text("Übernehmen").font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.akzent)
                    }
                    .padding(12)
                    .glassEffect(.regular, in: RoundedRectangle(cornerRadius: 20))
                }
                .buttonStyle(.plain)
                .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.25), value: a.count)
        .task(id: leer) { if leer { ziele.starten(uid: modell?.ich ?? "") } }
        .sheet(isPresented: $offen) { ZieleUebernehmenBlatt(reise: reise).environment(modell) }
    }
}
