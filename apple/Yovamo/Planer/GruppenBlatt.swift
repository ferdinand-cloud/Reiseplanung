import SwiftUI
import YovamoKern

/// „Gruppen“ der Reise (Web `openGrpPop` ohne Ort, 17-wunschliste-reise.js) als Bereich von unten: vorhandene Gruppen mit Art
/// und Anzahl, darunter **Vorschläge** (`gsMenuRows`) – Tipp öffnet den Vorschlag (`gsRender`).
struct GruppenBlatt: View {
    let reise: Reise
    let speichern: (ReiseAenderung) -> Void
    @State private var vorschlag: GruppenVorschlag?
    @State private var bearbeiten: OrtsGruppe?
    @State private var neu = ""
    @State private var neuArt = "o"
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    private func anlegen() {
        let n = neu.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !n.isEmpty else { return }
        speichern(.gruppeNeu(id: ReiseBearbeiten.neueId("g"), name: n, art: neuArt))
        neu = ""
    }

    private var aktuell: Reise { modell?.reise ?? reise }

    var body: some View {
        let gs = aktuell.gruppen
        let vs = aktuell.gruppenVorschlaege
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    if gs.isEmpty {
                        Text("Noch keine Gruppen. Gruppen entstehen beim Gruppieren am Tag oder aus einem Vorschlag.")
                            .font(.system(size: 14)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
                    } else {
                        Insel {
                            ForEach(Array(gs.enumerated()), id: \.element.id) { i, g in
                                if i > 0 { InselLinie() }
                                let n = aktuell.gruppenOrte(g.id).count
                                Button { bearbeiten = g } label: {
                                    InselZeile(titel: g.name, unter: (aktuell.gruppeIstOrt(g.id) ? "Ort" : "Thema") + " · \(n) \(n == 1 ? "Ort" : "Orte")", pfeil: true) {
                                        SymbolKreis(symbol: aktuell.gruppeIstOrt(g.id) ? "mappin.and.ellipse" : "square.stack")
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                    // Neue Gruppe (`grpNew`): Name + Art, gleichnamige wird nicht doppelt angelegt
                    HStack(spacing: 8) {
                        TextField("Neue Gruppe", text: $neu)
                            .submitLabel(.done)
                            .onSubmit(anlegen)
                            .padding(.horizontal, 16).frame(height: 44)
                            .background(Farbe.feld, in: Capsule())
                        Picker("Art", selection: $neuArt) {
                            Text("Ort").tag("o")
                            Text("Thema").tag("t")
                        }
                        .pickerStyle(.menu)
                        Button("Anlegen", action: anlegen)
                            .buttonStyle(.bordered)
                            .disabled(neu.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                    if !vs.isEmpty {
                        InselTitel(text: "Vorschläge")
                        Insel {
                            ForEach(Array(vs.enumerated()), id: \.element.id) { i, v in
                                if i > 0 { InselLinie() }
                                Button { vorschlag = v } label: {
                                    InselZeile(titel: v.name + "?", unter: (v.art == "o" ? "Ort" : "Thema") + " · \(v.orte.count) Orte ohne Gruppe", pfeil: true) {
                                        SymbolKreis(symbol: "plus")
                                    }
                                }
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16).padding(.bottom, 20)
            }
            .scrollGrundAus()
            .background(Farbe.grund)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: "Gruppen", untertitel: aktuell.name) { Color.clear.frame(width: 44, height: 44) }
                    .padding(.top, 14)
            }
            .sheet(item: $bearbeiten) { g in
                GruppeBearbeitenBlatt(gruppe: g, istOrt: aktuell.gruppeIstOrt(g.id), speichern: speichern)
            }
            .sheet(item: $vorschlag) { v in
                GruppenVorschlagBlatt(reise: aktuell, vorschlag: v, speichern: speichern)
            }
        }
        .bereich()
    }
}

/// „Vorschlag: neue Gruppe“ (`gsRender`): Name, Art Ort/Thema, Orte an/aus, „Als Gruppe übernehmen · n Orte“,
/// „Nein, nicht mehr vorschlagen“ (`gsNo`)
struct GruppenVorschlagBlatt: View {
    let reise: Reise
    let vorschlag: GruppenVorschlag
    let speichern: (ReiseAenderung) -> Void
    @State private var name: String
    @State private var art: String
    @State private var gewaehlt: Set<String>
    @Environment(\.dismiss) private var schliessen

    init(reise: Reise, vorschlag: GruppenVorschlag, speichern: @escaping (ReiseAenderung) -> Void) {
        self.reise = reise
        self.vorschlag = vorschlag
        self.speichern = speichern
        _name = State(initialValue: vorschlag.name)
        _art = State(initialValue: vorschlag.art)
        _gewaehlt = State(initialValue: Set(vorschlag.orte))
    }

    private var anzahl: Int { vorschlag.orte.filter { gewaehlt.contains($0) }.count }
    private var nameOk: Bool { !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    TextField("Name der Gruppe", text: $name)
                        .submitLabel(.done)
                        .padding(.horizontal, 16).frame(height: 46)
                        .background(Farbe.feld, in: Capsule())
                        .onChange(of: name) { _, n in if n.count > 40 { name = String(n.prefix(40)) } }
                    Picker("Art", selection: $art) {
                        Text("Ort").tag("o")
                        Text("Thema").tag("t")
                    }
                    .pickerStyle(.segmented)
                    Text((vorschlag.art == "o" ? "Diese Orte liegen nah beieinander." : "Diese Orte haben dieselbe Kategorie.") + " Abgewählte Orte bleiben ohne Gruppe.")
                        .font(.system(size: 13.5)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
                    Insel {
                        ForEach(Array(vorschlag.orte.compactMap { reise.orte[$0] }.enumerated()), id: \.element.id) { i, o in
                            if i > 0 { InselLinie() }
                            zeile(o)
                        }
                    }
                    Button {
                        speichern(.gruppenVorschlag(key: vorschlag.key, orte: [], name: "", art: art, neueGruppe: "", annehmen: false))
                        schliessen()
                    } label: {
                        Text("Nein, nicht mehr vorschlagen").font(.system(size: 16, weight: .medium))
                            .frame(maxWidth: .infinity).frame(height: 30)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                    .padding(.top, 6)
                }
                .padding(.horizontal, 16).padding(.bottom, 20)
            }
            .scrollGrundAus()
            .scrollDismissesKeyboard(.interactively)
            .background(Farbe.grund)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: "Vorschlag: neue Gruppe") { Color.clear.frame(width: 44, height: 44) }
                    .padding(.top, 14)
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: "Als Gruppe übernehmen · \(anzahl) \(anzahl == 1 ? "Ort" : "Orte")") {
                    let ids = vorschlag.orte.filter { gewaehlt.contains($0) }
                    speichern(.gruppenVorschlag(key: vorschlag.key, orte: ids, name: name, art: art, neueGruppe: ReiseBearbeiten.neueId("g"), annehmen: true))
                    schliessen()
                }
                .disabled(anzahl < 2 || !nameOk)
            }
        }
        .bereich()
        .sensoryFeedback(.selection, trigger: gewaehlt)
    }

    private func zeile(_ o: Ort) -> some View {
        let an = gewaehlt.contains(o.id)
        let k = reise.tag(von: o.id)
        return Button {
            if an { gewaehlt.remove(o.id) } else { gewaehlt.insert(o.id) }
        } label: {
            HStack(spacing: 0) {
                InselZeile(titel: o.name.isEmpty ? "Ohne Namen" : o.name,
                           unter: k.flatMap { s in reise.tage.first { $0.schluessel == s } }.map { "Stopp · Tag \($0.nummer)" } ?? "Gemerkt", pfeil: false) {
                    SymbolKreis(symbol: Kategorie.symbol(o))
                }
                Image(systemName: an ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 21))
                    .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
                    .padding(.trailing, 14)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
    }
}

/// „Gruppe bearbeiten“ (Stift im Gruppen-Menü der Web-App, `grpRen`/`grpkind`/`grpdel`): Name, Art, Speichern,
/// „Gruppe löschen“ rot mit Rückfrage – die Orte bleiben gemerkt
struct GruppeBearbeitenBlatt: View {
    let gruppe: OrtsGruppe
    let speichern: (ReiseAenderung) -> Void
    @State private var name: String
    @State private var art: String
    @State private var loeschenFragen = false
    @Environment(\.dismiss) private var schliessen

    init(gruppe: OrtsGruppe, istOrt: Bool, speichern: @escaping (ReiseAenderung) -> Void) {
        self.gruppe = gruppe
        self.speichern = speichern
        _name = State(initialValue: gruppe.name)
        _art = State(initialValue: istOrt ? "o" : "t")
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 14) {
                Text("Name").font(.system(size: 13.5)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
                TextField("Name der Gruppe", text: $name)
                    .submitLabel(.done)
                    .padding(.horizontal, 16).frame(height: 46)
                    .background(Farbe.feld, in: Capsule())
                    .onChange(of: name) { _, n in if n.count > 40 { name = String(n.prefix(40)) } }
                Text("Art").font(.system(size: 13.5)).foregroundStyle(Farbe.leise).padding(.horizontal, 4)
                Picker("Art", selection: $art) {
                    Text("Ort").tag("o")
                    Text("Thema").tag("t")
                }
                .pickerStyle(.segmented)
                Button(role: .destructive) { loeschenFragen = true } label: {
                    Label("Gruppe löschen", systemImage: "trash")
                        .font(.system(size: 16, weight: .medium))
                        .frame(maxWidth: .infinity).frame(height: 30)
                }
                .buttonStyle(.bordered)
                .tint(Farbe.loeschen)
                .controlSize(.large)
                .padding(.top, 6)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 16)
            .background(Farbe.grund)
            .toolbar(.hidden, for: .navigationBar)
            .safeAreaInset(edge: .top, spacing: 8) {
                BereichKopf(titel: "Gruppe bearbeiten") { Color.clear.frame(width: 44, height: 44) }
                    .padding(.top, 14)
            }
            .safeAreaInset(edge: .bottom) {
                HauptAktion(titel: "Speichern") {
                    speichern(.gruppeBearbeiten(gruppe: gruppe.id, name: name, art: art))
                    schliessen()
                }
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .confirmationDialog("Gruppe löschen?", isPresented: $loeschenFragen, titleVisibility: .visible) {
                Button("Löschen", role: .destructive) {
                    speichern(.gruppeLoeschen(gruppe: gruppe.id))
                    schliessen()
                }
                Button("Abbrechen", role: .cancel) {}
            } message: {
                Text("Die Orte bleiben gemerkt, nur nicht mehr in „\(gruppe.name)“.")
            }
        }
        .bereich()
    }
}
