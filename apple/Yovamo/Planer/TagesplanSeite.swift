import SwiftUI
import YovamoKern

/// Tagesplan eines Tages (Vorbild `renderDay`, Planungsmodus „Reiter oben“ der Web-App):
/// Flug, Start in der Unterkunft, Stopps mit Tagesnummer, Wege dazwischen (Antippen = Etappen-Menü),
/// Platzhalter (Antippen = Alternativen), Ende in der Unterkunft, Tagebuch.
/// Oben eine Leiste mit allen Tagen zum Wechseln. Beobachter: keine Wege, keine Platzhalter.
/// Mitreisende: Stopp gedrückt halten = Nach oben/unten, anderer Tag, zurück zu Gemerkt; unten Gemerkt einplanen,
/// Ort suchen und Tagebuch schreiben.
struct TagesplanSeite: View {
    let reise: Reise
    let beobachter: Bool
    @State private var tag: String
    @State private var etappe: Etappe?
    @State private var platzhalter: Ort?
    @State private var ort: Ort?
    @State private var galerie: GalerieAuswahl?
    @State private var tagWahl: Ort?
    @State private var gemerktOffen = false
    @State private var sucheOffen = false
    @State private var tagebuchOffen = false
    @State private var platzhalterNeu = false
    @State private var geschlossenHinweis: String?
    @State private var reihenfolgeOffen = false
    @State private var rueckgaengig: AlteReihenfolge?
    @State private var erledigteZeigen = false
    @State private var gruppeWahl: OrtsGruppe?
    /// Gruppe am Tag bearbeiten (Stift am Gruppenkopf, Web `dgedit`)
    @State private var tagesGruppeWahl: OrtsGruppe?
    /// Ansicht: aufgeklappte Gruppen am Tag (Web `jgtoggle`, Standard zu)
    @State private var offeneGruppen: Set<String> = []
    /// Gruppe im Chat schicken (Web grpshare am Gruppenkopf)
    @State private var gruppeSenden: OrtsGruppe?
    /// Tag im Chat schicken (Web `dayshare` im ⋯ des Tages)
    @State private var tagSenden = false
    /// Gemeinsam mit dem kompakten Plan der Karte (Web dayMoreItems: rtoggle/legHid, legsList rp-legs)
    @AppStorage("karte.routeAus") private var routeAus = ""
    @AppStorage("karte.wegeAus") private var wegeAus = false
    /// Auge je Etappe (Web legvis), gemeinsam mit der Karte
    @AppStorage(EtappenAus.speicher) private var etappenAus = ""
    /// Ansicht (Web 3.9 Tagesablauf): Schalter „Erledigte ausblenden“
    @State private var erledigteAusblenden = false
    private let infos = OrtInfoDienst.shared
    @State private var rueckblick = false
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.openURL) private var oeffnen
    @Environment(\.reiseAufKarte) private var aufKarte
    @Environment(\.xImKopf) private var xImKopf

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }

    /// Im Kartenbereich „Plan“ (wie Web): kompakter Kopf „2 Stopps · 2,3 km / 0 von 2 erledigt“ mit × rechts,
    /// ohne Navigationsleiste und Tagesreihe. Tag (Tag-Kapsel der Karte) und Schließen kommen von außen.
    let imKartenBereich: (() -> Void)?
    private let startTag: String

    init(reise: Reise, start: String, beobachter: Bool, imKartenBereich: (() -> Void)? = nil) {
        self.reise = reise
        self.beobachter = beobachter
        self.imKartenBereich = imKartenBereich
        self.startTag = start
        _tag = State(initialValue: start)
    }

    private var aktuell: Tag? { reise.tage.first { $0.schluessel == tag } }

    var body: some View {
        #if DEBUG
        let _ = ZiehLog.aenderungen { Self._printChanges() }
        #endif
        // Liste (statt ScrollView), damit Stopps die iOS-Wischaktionen haben (Web 3.3: links→rechts Gemerkt, rechts→links Löschen)
        List {
            if let t = aktuell {
                Section { kopf(t).frei() }
                // Web `rolenote`: Hinweis für Beobachter unter dem Kopf
                if beobachter {
                    Section {
                        Label("Du beobachtest diese Reise – ansehen und kommentieren, aber nichts ändern.", systemImage: "eye")
                            .font(.system(size: 14)).foregroundStyle(Farbe.leise)
                            .padding(.horizontal, 14).padding(.bottom, 4)
                            .frei()
                    }
                }
                // Web `zieladd`: Reise ohne Ziele → Hinweis „Reiseziele eintragen“ öffnet den Planer
                if kannAendern && imKartenBereich == nil && reise.planZiele.isEmpty {
                    Section {
                        NavigationLink(value: ReiseWeg.planer) {
                            InselZeile(titel: "Reiseziele eintragen", unter: "Städte mit Nächten, danach Flüge und Unterkünfte", pfeil: false) {
                                SymbolKreis(symbol: "mappin")
                            }
                        }
                        .listRowInsets(EdgeInsets())
                    }
                }
                plan(t)
                if kannAendern { Section { hinzufuegen(t).frei() } }   // Web „+ Ort hinzufügen“ unter dem Plan
                if let text = reise.tagebuch(t.schluessel) {
                    Section { tagebuch(text, highlight: reise.istHighlightTag(t.schluessel)).frei() }
                }
            } else if reise.istOption {
                // Web renderDay: Option ohne Termin
                ContentUnavailableView("Option ohne Termin", systemImage: "calendar",
                                       description: Text("Sammle Orte unter Gemerkt. Für Tagespläne im Planer unter „Zeitraum“ An- und Abreise eintragen."))
                    .frei()
            } else {
                ContentUnavailableView("Kein Tag", systemImage: "calendar",
                                       description: Text("Diese Reise hat noch keine gültigen Daten. Trage im Planer unter „Zeitraum“ An- und Abreise ein."))
                    .frei()
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(12)
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(Farbe.grund)
        .overlay(alignment: .bottom) { rueckgaengigHinweis }
        .toolbar(imKartenBereich == nil ? .automatic : .hidden, for: .navigationBar)
        .onChange(of: startTag) { _, neu in tag = neu }
        .ohneLeiste()
        .navigationTitle(aktuell.map { "Tag \($0.nummer) · \(Datum.kurz($0.schluessel))" } ?? "Tagesplan")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            // Vorschlag 1 (Ferdinand): Tag-Kapsel mit Menü statt eigener Tagesreihe
            if let t = aktuell, reise.tage.count > 1 {
                ToolbarItem(placement: .principal) { tagWahl(t) }
            }
            // Web 2E: Rückblick und Route stehen im ⋯ des Tages, keine eigenen Knöpfe
            if aktuell != nil {
                ToolbarItem(placement: .topBarTrailing) { tagMenue }
            }
        }
        .fullScreenCover(isPresented: $rueckblick) { TagesRueckblickSeite(reise: reise, tag: tag).environment(modell) }
        .sheet(item: $etappe) { e in EtappenMenue(etappe: e, reise: reise).environment(modell) }
        .sheet(item: $platzhalter) { p in PlatzhalterBlatt(reise: reise, platzhalter: p, tag: tag).environment(modell) }
        .sheet(item: $ort) { o in OrtBlatt(reise: reise, ort: o, tag: tag).environment(modell) }
        .fullScreenCover(item: $galerie) { g in FotoGalerie(reise: reise.id, fotos: g.fotos, aktuell: g.start, texte: reise.fotoTexte) }
        .sheet(item: $tagWahl) { o in
            TagWahlBlatt(reise: reise, ort: o) { k in reiseAendern(.stoppAufTag(ort: o.id, tag: k), modell, frage: $frage, meldung: $meldung) }
        }
        .sheet(isPresented: $gemerktOffen) {
            GemerktBlatt(reise: reise, tag: tag, dazwischen: { o, i in dazwischenEinplanen(o, i) }) { o in
                let t = tag
                reiseAendern(.einplanen(ort: o.id, tag: t), modell, frage: $frage, meldung: $meldung) {
                    geschlossenPruefen(o, t)
                    // Web: Meldung mit Rückgängig nach dem Einplanen
                    withAnimation(.smooth) {
                        rueckgaengig = AlteReihenfolge(tag: t, ids: [], text: "„\(o.name)“ eingeplant", wiederEntfernen: o.id)
                    }
                }
            }
        }
        .sheet(isPresented: $sucheOffen) {
            OrtSucheAnsicht(titel: "Ort hinzufügen", umgebung: GemerktBlatt.umgebung(reise, tag)) { treffer in ortHinzu(treffer) }
        }
        .sheet(item: $gruppeWahl) { g in
            GruppeEinplanenBlatt(reise: reise, gruppe: g, tag: tag) { a, k in
                reiseAendern(a, modell, frage: $frage, meldung: $meldung)
                if k != tag { withAnimation(.smooth) { tag = k } }
            }
        }
        .sheet(isPresented: $tagSenden) { Group {
            if let x = ChatTeilen.tagNachricht(reise, tag: tag) {
                AnChatSenden(uid: modell?.ich ?? "", nachricht: x.nachricht, vorschau: x.vorschau)
            }
        }.blattGrund() }
        .sheet(item: $gruppeSenden) { g in Group {
            if let x = ChatTeilen.gruppeNachricht(reise, gruppe: g.id) {
                AnChatSenden(uid: modell?.ich ?? "", nachricht: x.nachricht, vorschau: x.vorschau)
            }
        }.blattGrund() }
        .sheet(item: $tagesGruppeWahl) { g in
            GruppeAmTagBlatt(reise: reise, tag: tag, gruppe: g.id) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) }
        }
        .sheet(isPresented: $reihenfolgeOffen) {
            ReihenfolgeBlatt(reise: reise, tag: tag) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) }
        }
        .sheet(isPresented: $platzhalterNeu) {
            PlatzhalterNeuBlatt(reise: reise, tag: tag) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) }
        }
        .sheet(isPresented: $tagebuchOffen) {
            TagebuchBlatt(text: reise.tagebuch(tag) ?? "", titel: aktuell.map { "Tag \($0.nummer) · \(Datum.kurz($0.schluessel))" } ?? "Tagebuch") { neu in
                reiseAendern(.tagebuch(tag: tag, text: neu), modell, frage: $frage, meldung: $meldung)
            }
        }
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
        .sensoryFeedback(.selection, trigger: tag)
        .alert("Geschlossen?", isPresented: Binding(get: { geschlossenHinweis != nil }, set: { if !$0 { geschlossenHinweis = nil } })) {
            Button("OK", role: .cancel) {}
        } message: { Text(geschlossenHinweis ?? "") }
        .task(id: tag) {
            guard !beobachter else { return }
            let liste: [(name: String, lage: Lage)] = reise.echteStopps(tag).compactMap { o in
                guard !o.name.isEmpty, let l = Lage.aus(o.roh) else { return nil }
                return (o.name, l)
            }
            await infos.vorladen(liste)
        }
    }

    /// Anreisetag (`arrDay`): Unterkunft am Abend, aber keine in der Vornacht
    private var anreisetag: Bool { !reise.unterkunftFrei(tag) && reise.unterkunftEnde(tag) != nil && reise.unterkunftVornacht(tag) == nil }

    /// Hinweis wie `ohWarn` nach dem Einplanen: hat der Ort laut OpenStreetMap an dem Tag geschlossen?
    private func geschlossenPruefen(_ o: Ort, _ k: String) {
        guard o.art != "hotel", !o.name.isEmpty, let l = Lage.aus(o.roh) else { return }
        Task {
            guard let oh = await infos.oeffnungszeiten(name: o.name, lage: l),
                  let w = OrtInfos.warnung(name: o.name, tag: k, uhrzeit: reise.uhrzeit(o.id), oeffnung: oh) else { return }
            geschlossenHinweis = w.satz
        }
    }

    /// Kurzer Hinweis in der Tageszeile (`ohRowMark`), sobald die Öffnungszeiten geladen sind
    private func geschlossen(_ o: Ort, _ k: String) -> String? {
        guard !beobachter, o.art != "hotel", !reise.erledigt(o.id), let l = Lage.aus(o.roh),
              let oh = infos.bekannt(name: o.name, lage: l) else { return nil }
        return OrtInfos.warnung(name: o.name, tag: k, uhrzeit: reise.uhrzeit(o.id), oeffnung: oh)?.kurz
    }

    // MARK: Hinzufügen

    /// Web: ein großer Knopf „+ Ort hinzufügen“ (Suche, darin Platzhalter und Gemerkt). Hier als Menü nach Apple-Art.
    private func hinzufuegen(_ t: Tag) -> some View {
        let n = GemerktBlatt.liste(reise, t.schluessel).count
        return Menu {
            Button { sucheOffen = true } label: { Label("Ort suchen", systemImage: "magnifyingglass") }
            Button { gemerktOffen = true } label: { Label(n > 0 ? "Aus Gemerkt (\(n))" : "Aus Gemerkt", systemImage: "bookmark") }
                .disabled(n == 0)
            Button { platzhalterNeu = true } label: { Label("Platzhalter (z. B. Mittagessen)", systemImage: "circle.dashed") }
            // Web 17c `gtOpen`: ganze Gruppe auf diesen Tag legen
            if !reise.gruppen.isEmpty {
                Menu {
                    ForEach(reise.gruppen) { g in
                        Button(g.name) { gruppeWahl = g }
                    }
                } label: { Label("Gruppe einplanen", systemImage: "square.stack.3d.up") }
            }
        } label: {
            // Web „+ Ort hinzufügen“: Plus sichtbar (Label zeigte im Menü-Knopf nur den Text)
            HStack(spacing: 8) {
                Image(systemName: "plus")
                Text("Ort hinzufügen")
            }
                .font(.body.weight(.semibold))
                .frame(maxWidth: .infinity)
                .frame(height: 30)
        }
        .menuStyle(.button)
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        .tint(Farbe.akzent)
        .padding(.top, 4)
    }

    /// Gesuchten Ort hinzufügen: gibt es ihn schon (gleicher Name, unter 80 m, wie `poiExisting`), wird der eingeplant
    private func ortHinzu(_ t: OrtTreffer) {
        let kurz: (String) -> String = { String($0.lowercased().filter { $0.isLetter || $0.isNumber }.prefix(8)) }
        let ziel = Lage(breite: t.breite, laenge: t.laenge)
        if let da = reise.orte.values.first(where: { o in
            guard let l = o.breite.flatMap({ la in o.laenge.map { Lage(breite: la, laenge: $0) } }) else { return false }
            return !o.istPlatzhalter && l.entfernung(ziel) < 80 && kurz(o.name) == kurz(t.name)
        }) {
            let wurzel = da.unterortVon ?? da.id
            if let k = reise.tag(von: wurzel) {
                meldung = "\(da.name) ist schon am \(Datum.kurz(k)) eingeplant."
            } else {
                reiseAendern(.einplanen(ort: wurzel, tag: tag), modell, frage: $frage, meldung: $meldung)
            }
            return
        }
        let a = ReiseAenderung.ortAnlegen(id: ReiseBearbeiten.neueId(), eintrag: JSONWert(beliebig: t.placesEintrag), tag: tag)
        reiseAendern(a, modell, frage: $frage, meldung: $meldung)
    }

    // MARK: Stopp-Menü (gedrückt halten)

    @ViewBuilder private func stoppMenue(_ o: Ort, _ t: Tag) -> some View {
        let l = reise.roh["order"]?[t.schluessel]?.textListe ?? []
        if let i = l.firstIndex(of: o.id) {
            Button { umsortieren(l, i, i - 1, t) } label: { Label("Nach oben", systemImage: "arrow.up") }
                .disabled(i == 0)
            Button { umsortieren(l, i, i + 1, t) } label: { Label("Nach unten", systemImage: "arrow.down") }
                .disabled(i == l.count - 1)
        }
        Button { tagWahl = o } label: { Label("Auf anderen Tag", systemImage: "calendar") }
        Button(role: .destructive) {
            reiseAendern(.stoppEntfernen(ort: o.id), modell, frage: $frage, meldung: $meldung)
        } label: {
            Label(o.unterortVon != nil ? "Weiteren Besuch entfernen" : "Aus dem Tag nehmen", systemImage: o.unterortVon != nil ? "minus.circle" : "bookmark")
        }
    }

    private func umsortieren(_ l: [String], _ i: Int, _ j: Int, _ t: Tag) {
        guard l.indices.contains(j) else { return }
        var n = l
        n.swapAt(i, j)
        neueReihenfolge(n, alt: l, t)
    }

    /// Gezogenen Ort `q` an die Stelle von `z` setzen (wie Listen in iOS: nach unten gezogen landet er hinter `z`)
    private func verschieben(_ q: String, an z: String, _ t: Tag) {
        let alt = reise.roh["order"]?[t.schluessel]?.textListe ?? []
        if q.hasPrefix("@") || z.hasPrefix("@") {
            // Start-/End-Unterkunft gezogen oder als Ziel (Web `applyOrderH`): Tag wird frei, Hotel zu Hotel-Stopps;
            // zurück an Anfang und Ende stellt die Vorlage wieder her. Kein Rückgängig (neue Hotel-Stopps).
            var vis: [String] = []
            if reise.tagesStart(t.schluessel) != nil { vis.append("@hs") }
            vis += alt
            if reise.tagesEnde(t.schluessel) != nil { vis.append("@he") }
            guard let i = vis.firstIndex(of: q), let j = vis.firstIndex(of: z), i != j else { return }
            vis.remove(at: i)
            vis.insert(q, at: j)
            withAnimation(.smooth) {
                reiseAendern(.tagesReihenfolge(tag: t.schluessel, sichtbar: vis,
                                               startId: ReiseBearbeiten.neueId("v"), endeId: ReiseBearbeiten.neueId("v")),
                             modell, frage: $frage, meldung: $meldung)
            }
            return
        }
        guard let i = alt.firstIndex(of: q), let j = alt.firstIndex(of: z), i != j else { return }
        var n = alt
        n.remove(at: i)
        n.insert(q, at: j)
        neueReihenfolge(n, alt: alt, t)
    }

    private func neueReihenfolge(_ n: [String], alt: [String], _ t: Tag) {
        withAnimation(.smooth) {
            reiseAendern(.reihenfolge(tag: t.schluessel, ids: n), modell, frage: $frage, meldung: $meldung) {
                withAnimation(.smooth) { rueckgaengig = AlteReihenfolge(tag: t.schluessel, ids: alt) }
            }
        }
    }

    /// Hinweis „Reihenfolge geändert · Rückgängig“ (Web: Rückgängig nach dem Verschieben), verschwindet nach 5 s
    @ViewBuilder private var rueckgaengigHinweis: some View {
        if let r = rueckgaengig {
            HStack(spacing: 14) {
                Text(r.text).font(.system(size: 15)).foregroundStyle(Farbe.text).lineLimit(1)
                Button("Rückgängig") {
                    withAnimation(.smooth) { rueckgaengig = nil }
                    guard let m = modell else { return }
                    Task {
                        if let id = r.zurueckholen, let aus = r.aus {
                            meldung = await m.aendern(.gemerkt(.zurueckholen(ort: id, aus: aus))); return
                        }
                        if let id = r.wiederEntfernen { meldung = await m.aendern(.stoppEntfernen(ort: id)); return }
                        if let id = r.wiederEinplanen {
                            if let f = await m.aendern(.einplanen(ort: id, tag: r.tag)) { meldung = f; return }
                        }
                        meldung = await m.aendern(.reihenfolge(tag: r.tag, ids: r.ids))
                    }
                }
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Farbe.akzent)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .glassEffect(.regular, in: Capsule())
            .padding(.bottom, 12)
            .transition(.move(edge: .bottom).combined(with: .opacity))
            .task(id: r) {
                try? await Task.sleep(for: .seconds(5))
                withAnimation(.smooth) { if rueckgaengig == r { rueckgaengig = nil } }
            }
        }
    }

    private func tagWahl(_ t: Tag) -> some View {
        Menu {
            Picker("Tag", selection: $tag) {
                ForEach(reise.tage) { d in
                    Label("Tag \(d.nummer) · \(Datum.kurz(d.schluessel))", systemImage: d.nummer <= 50 ? "\(d.nummer).circle" : "calendar")
                        .tag(d.schluessel)
                }
            }
        } label: {
            HStack(spacing: 7) {
                TagKreis(nummer: t.nummer, groesse: 24)
                Text(Datum.kurz(t.schluessel))
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(Farbe.text)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Farbe.leise)
            }
            .padding(.leading, 4)
            .padding(.trailing, 8)
        }
        .accessibilityLabel("Tag \(t.nummer), \(Datum.kurz(t.schluessel)) – Tag wählen")
    }

    /// ⋯ des Tages in der Reihenfolge der Web-App (`dayMoreItems`): Rückblick des Tages · Route auf der Karte · Wege ·
    /// Im Hotel starten · Platzhalter hinzufügen · Tag im Chat schicken; danach iPhone-Zusätze Reihenfolge und Tagebuch
    private var tagMenue: some View {
        let stopps = !reise.echteStopps(tag).isEmpty
        return Menu {
            if stopps && !TagesRueckblick.zukunft(tag, heute: heuteSchluessel()) {
                Button { rueckblick = true } label: { Label("Rückblick des Tages", systemImage: "play.circle") }
            }
            if kannAendern && stopps {
                let routeVersteckt = KartenFilter.menge(routeAus).contains(tag)
                Button {
                    var m = KartenFilter.menge(routeAus)
                    if routeVersteckt { m.remove(tag) } else { m.insert(tag) }
                    routeAus = KartenFilter.text(m)
                } label: {
                    Label(routeVersteckt ? "Route auf der Karte zeigen" : "Route auf der Karte ausblenden", systemImage: routeVersteckt ? "eye" : "eye.slash")
                }
                Button { withAnimation(.smooth) { wegeAus.toggle() } } label: {
                    Label(wegeAus ? "Wege zwischen den Orten zeigen" : "Wege ausblenden", systemImage: "figure.walk")
                }
            }
            if kannAendern && anreisetag {
                Toggle(isOn: Binding(get: { reise.startImHotel(tag) }, set: { an in
                    reiseAendern(.imHotelStarten(tag: tag, an: an), modell, frage: $frage, meldung: $meldung)
                })) { Label("Im Hotel starten", systemImage: "bed.double") }
            }
            if kannAendern {
                Button { platzhalterNeu = true } label: { Label("Platzhalter hinzufügen", systemImage: "circle.dashed") }
            }
            if !beobachter, !(modell?.ich ?? "").isEmpty, stopps {
                Button { tagSenden = true } label: { Label("Tag im Chat schicken", systemImage: "paperplane") }
                    .disabled(ChatTeilen.tagNachricht(reise, tag: tag) == nil)
            }
            if kannAendern {
                Divider()
                Button { reihenfolgeOffen = true } label: { Label("Reihenfolge ändern", systemImage: "arrow.up.arrow.down") }
                    .disabled((reise.roh["order"]?[tag]?.textListe ?? []).isEmpty && reise.tagesStart(tag) == nil)
                Button { tagebuchOffen = true } label: {
                    Label(reise.tagebuch(tag) == nil ? "Tagebuch schreiben" : "Tagebuch ändern", systemImage: "book")
                }
            }
        } label: { Image(systemName: "ellipsis") }
        .tint(Farbe.text) // Web `.tp-more`: ⋯ dunkel wie ×, nicht App-Blau
        .accessibilityLabel("Tag bearbeiten")
    }

    // MARK: Kopf

    /// Web-Kopf des Tagesplans: „2 Stopps · 2,3 km“, darunter „0 von 2 erledigt“ (Beobachter: Anzahl Orte)
    private func kopf(_ t: Tag) -> some View {
        let stopps = reise.echteStopps(t.schluessel)
        let fertig = stopps.filter { reise.erledigt($0.id) }.count
        let meter = reise.planZeilen(t.schluessel, beobachter: beobachter).reduce(0.0) { s, z in
            if case .weg(_, _, _, _, let m, _) = z { return s + m }
            return s
        }
        var oben = stopps.isEmpty ? "Noch keine Stopps" : "\(stopps.count) \(stopps.count == 1 ? "Stopp" : "Stopps")"
        if meter > 0 && !beobachter { oben += " · " + Geo.text(meter) }
        var unten: [String] = []
        let ziele = reise.planZiele.filter { z in
            guard let v = z.von else { return false }
            return v <= t.schluessel && t.schluessel <= (z.bis ?? reise.ende)
        }
        if reise.planZiele.filter({ $0.von != nil }).count > 1, !ziele.isEmpty { unten.append(ziele.map(\.name).joined(separator: " → ")) }
        if !stopps.isEmpty && !beobachter { unten.append("\(fertig) von \(stopps.count) erledigt") }
        return HStack(alignment: .top, spacing: 8) {
        VStack(alignment: .leading, spacing: 2) {
            Text(oben)
                .font(.system(size: 16.5, weight: .medium))
                .foregroundStyle(Farbe.text)
                .contentTransition(.numericText())
            if !unten.isEmpty {
                Text(unten.joined(separator: " · "))
                    .font(.system(size: 14))
                    .foregroundStyle(Farbe.leise)
                    .contentTransition(.numericText())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        if let zu = imKartenBereich {
            tagMenue.buttonStyle(.glass).buttonBorderShape(.circle).controlSize(.large)
            // × steht über der Karte im Kopf des Bereichs neben dem Umschalter (Ferdinand 20.12.2026, `xImKopf`)
            if !xImKopf {
                Button(role: .close) { zu() } label: { Image(systemName: "xmark").foregroundStyle(Farbe.text) }
                    .buttonStyle(.glass)
                    .buttonBorderShape(.circle)
                    .controlSize(.large)
                    .tint(Farbe.text)
            }
        }
        }
        // Abstand zum Rand: die Listen-Abschnitte runden ihre Ecken ab und schnitten sonst das erste Zeichen an (Mac-Prüfer 13.12.)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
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
        let alle = reise.planZeilen(t.schluessel, beobachter: beobachter)
        // Web `hidedone`: im Planen sind Erledigte von selbst eingeklappt, Zeile „n erledigt · zeigen“ klappt sie auf
        let fertig = Set(reise.echteStopps(t.schluessel).filter { reise.erledigt($0.id) }.map(\.id))
        let einklappen = !fertig.isEmpty && (kannAendern ? !erledigteZeigen : erledigteAusblenden)
        // Web 3.9 `jgtoggle`: in der Ansicht stehen Spots einer Gruppe am Tag ab zwei besuchten als ein aufklappbarer Eintrag
        let zuGruppen = kannAendern ? [] : reise.tagesGruppen(t.schluessel).filter { gid in
            !offeneGruppen.contains(gid) && reise.tagesGruppeMitglieder(t.schluessel, gid).filter { reise.erledigt($0) }.count >= 2
        }
        let inGruppe = Set(zuGruppen.flatMap { reise.tagesGruppeMitglieder(t.schluessel, $0) })
        let weg = einklappen ? fertig.union(inGruppe) : inGruppe
        let zeilen = weg.isEmpty && !wegeAus ? alle : alle.filter { z in
            switch z {
            case .weg where wegeAus: return false
            case .stopp(let o, _): return !weg.contains(o.id)
            // Web `dayLegs`: der Weg zum nächsten offenen Stopp bleibt, auch wenn er an einem eingeklappten
            // erledigten Stopp beginnt; nur Wege ZU eingeklappten Stopps fallen weg
            case .weg(_, let b, _, _, _, _): return !weg.contains(b.id)
            default: return true
            }
        }
        if alle.isEmpty {
            Section { Insel {
                VStack(spacing: 8) {
                    Image(systemName: "mappin.and.ellipse").font(.system(size: 22)).foregroundStyle(Farbe.leise)
                    Text("Noch keine Stopps an diesem Tag")
                        .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 26)
            }.frei() }
        } else {
            Section {
                if !kannAendern && !fertig.isEmpty {
                    Toggle(isOn: $erledigteAusblenden.animation(.smooth)) {
                        Text("Erledigte ausblenden").font(.system(size: 15)).foregroundStyle(Farbe.text)
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 8)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color(uiColor: .secondarySystemGroupedBackground))
                }
                if kannAendern && !fertig.isEmpty {
                    Button { withAnimation(.smooth) { erledigteZeigen.toggle() } } label: {
                        HStack(spacing: 10) {
                            Image(systemName: erledigteZeigen ? "chevron.up" : "checkmark.circle")
                                .font(.system(size: 15, weight: .medium))
                                .frame(width: 32)
                            Text(erledigteZeigen ? "Erledigte einklappen" : "\(fertig.count) erledigt · zeigen")
                                .font(.system(size: 15, weight: .medium))
                            Spacer()
                        }
                        .foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .listRowInsets(EdgeInsets())
                    .listRowSeparator(.hidden)
                    .listRowBackground(Color(uiColor: .secondarySystemGroupedBackground))
                }
                ForEach(planEintraege(alle, sichtbar: Set(zeilen.map(\.id)), t)) { e in
                    switch e {
                    case .kopf(let g, let n):
                        gruppenKopf(g, n, zu: zuGruppen.contains(g.id), aufklappbar: aufklappbar(g.id, t))
                            .listRowInsets(EdgeInsets())
                            .listRowSeparator(.hidden)
                            .listRowBackground(Color(uiColor: .secondarySystemGroupedBackground))
                    case .zeile(let z):
                    zeile(z, t)
                        .listRowInsets(EdgeInsets())
                        .listRowSeparator(.hidden)
                        .listRowBackground(Color(uiColor: .secondarySystemGroupedBackground))
                        .modifier(StoppWischen(zeile: z, an: kannAendern, erledigt: { reise.erledigt($0) },
                                               gemerkt: { o in zuGemerkt(o, t) }, loeschen: { sofortLoeschen($0) }))
                    }
                }
            }
        }
    }

    /// Web „Dazwischen“: einplanen (Kern wählt die Stelle), dann an Stelle `i` setzen; Rückgängig nimmt ihn wieder heraus
    private func dazwischenEinplanen(_ o: Ort, _ i: Int) {
        guard let m = modell else { return }
        let k = tag
        Task {
            if let f = await m.aendern(.einplanen(ort: o.id, tag: k)) { meldung = f; return }
            var l = m.reise?.roh["order"]?[k]?.textListe ?? []
            let neu = o.id
            guard let alt = l.firstIndex(of: neu) else { return }
            l.remove(at: alt)
            l.insert(neu, at: min(i, l.count))
            meldung = await m.aendern(.reihenfolge(tag: k, ids: l))
            geschlossenPruefen(o, k)
            withAnimation(.smooth) {
                rueckgaengig = AlteReihenfolge(tag: k, ids: [], text: "„\(o.name)“ eingeplant", wiederEntfernen: neu)
            }
        }
    }

    /// Zeilen mit Gruppenköpfen (Web 3.10: Ortsgruppe am Tag als Überschrift vor ihrem ersten Stopp, `dg`)
    /// `sichtbar`: Ids der gezeigten Zeilen (ohne eingeklappte); Köpfe stehen auch vor eingeklappten Gruppen
    private func planEintraege(_ alle: [PlanZeile], sichtbar: Set<String>, _ t: Tag) -> [PlanEintrag] {
        let gids = reise.tagesGruppen(t.schluessel)
        guard !gids.isEmpty else { return alle.filter { sichtbar.contains($0.id) }.map { .zeile($0) } }
        var offen = Set(gids)
        var out: [PlanEintrag] = []
        for z in alle {
            if case .stopp(let o, _) = z, let w = reise.orte[o.unterortVon ?? o.id] {
                for gid in reise.gruppenIds(w) where offen.contains(gid) {
                    offen.remove(gid)
                    if let g = reise.gruppen.first(where: { $0.id == gid }) {
                        let n = reise.stopps(t.schluessel).filter { s in
                            reise.orte[s.unterortVon ?? s.id].map { reise.gruppenIds($0).contains(gid) } ?? false
                        }.count
                        out.append(.kopf(g, n))
                    }
                }
            }
            if sichtbar.contains(z.id) { out.append(.zeile(z)) }
        }
        return out
    }

    /// Ansicht: Gruppe mit mindestens zwei besuchten Spots lässt sich auf- und zuklappen (`jgtoggle`)
    private func aufklappbar(_ gid: String, _ t: Tag) -> Bool {
        !kannAendern && reise.tagesGruppeMitglieder(t.schluessel, gid).filter { reise.erledigt($0) }.count >= 2
    }

    private func gruppenKopf(_ g: OrtsGruppe, _ n: Int, zu: Bool, aufklappbar: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: reise.gruppeIstOrt(g.id) ? "mappin" : "square.stack.3d.up")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Farbe.leise)
                .frame(width: 32, height: 32)
            VStack(alignment: .leading, spacing: 1) {
                Text(g.name).font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text)
                Text("\(n) \(n == 1 ? "Spot" : "Spots")").font(.system(size: 12.5)).foregroundStyle(Farbe.leise)
            }
            Spacer()
            if aufklappbar {
                Image(systemName: "chevron.down")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(Farbe.leise)
                    .rotationEffect(.degrees(zu ? -90 : 0))
                    .frame(width: 36, height: 36)
            }
            if !beobachter, let ich = modell?.ich, !ich.isEmpty, ChatTeilen.gruppeNachricht(reise, gruppe: g.id) != nil {
                Button { gruppeSenden = g } label: {
                    Image(systemName: "paperplane").fein(15).foregroundStyle(Farbe.leise).frame(width: 36, height: 36)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Gruppe \(g.name) im Chat schicken")
            }
            if kannAendern {
                Button { tagesGruppeWahl = g } label: {
                    Image(systemName: "pencil").fein(15).foregroundStyle(Farbe.leise).frame(width: 36, height: 36)
                }
                .buttonStyle(FlaechenStil())
                .accessibilityLabel("Gruppe \(g.name) bearbeiten")
            }
        }
        .padding(.horizontal, 16)
        .padding(.top, 10)
        .padding(.bottom, 2)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .contentShape(Rectangle())
        .onTapGesture {
            guard aufklappbar else { return }
            withAnimation(.smooth) {
                if offeneGruppen.contains(g.id) { offeneGruppen.remove(g.id) } else { offeneGruppen.insert(g.id) }
            }
        }
        .accessibilityAddTraits(aufklappbar ? .isButton : [])
        .accessibilityHint(aufklappbar ? (zu ? "Spots zeigen" : "Spots einklappen") : "")
    }

    /// Wischen rechts→links (Web `swdel` → `deletePlace`): sofort löschen, ohne Nachfrage, danach „Rückgängig“
    /// (Ferdinand 20.12.2026, vorher Rückfrage „Ort löschen?“)
    private func sofortLoeschen(_ o: Ort) {
        let vorher = reise.roh
        reiseAendern(o.istPlatzhalter ? ReiseAenderung.platzhalterLoeschen(platzhalter: o.id) : ReiseAenderung.gemerkt(.loeschen(ort: o.id)),
                     modell, frage: $frage, meldung: $meldung) {
            withAnimation(.smooth) {
                rueckgaengig = AlteReihenfolge(tag: "", ids: [], text: "„\(o.name)“ gelöscht", zurueckholen: o.id, aus: vorher)
            }
        }
    }

    /// Wischen links→rechts (Web `unplan`): zurück zu Gemerkt, danach „Rückgängig“ (wieder an derselben Stelle einplanen)
    private func zuGemerkt(_ o: Ort, _ t: Tag) {
        let alt = reise.roh["order"]?[t.schluessel]?.textListe ?? []
        reiseAendern(.stoppEntfernen(ort: o.id), modell, frage: $frage, meldung: $meldung) {
            guard o.unterortVon == nil else { return }   // weiterer Besuch ist danach ganz weg
            withAnimation(.smooth) {
                rueckgaengig = AlteReihenfolge(tag: t.schluessel, ids: alt, text: "„\(o.name)“ zurück in Gemerkt", wiederEinplanen: o.id)
            }
        }
    }

    // MARK: Etappen-Knöpfe (Ferdinand 16.12.: wie Web auch im Tagesplan, nicht nur im kompakten Plan der Karte)

    @ViewBuilder private func etappenKnoepfe(von a: Ort, nach b: Ort, art: Wegart, _ t: Tag) -> some View {
        let s = EtappenAus.schluessel(tag: t.schluessel, nach: b.id)
        let aus = KartenFilter.menge(etappenAus).contains(s)
        let w = reise.kartenWege(tag: t.schluessel, beobachter: false).first { $0.nach.id == b.id }
        let n = w?.wegpunkte.count ?? 0
        HStack(spacing: 6) {
            if art != .oepnv, art != .faehre {
                etappenKnopf(symbol: "point.topleft.down.to.point.bottomright.curvepath", text: n > 0 ? "\(n)" : nil, an: n > 0,
                             label: n > 0 ? "Wegpunkte setzen, \(n) gesetzt" : "Wegpunkte setzen") {
                    zurKarte(t) { WegpunkteWahl.shared.etappe = .init(tag: t.schluessel, von: a, nach: b, art: art) }
                }
            }
            if art == .fuss, let w {
                let z = vorschlagZahl(w)
                etappenKnopf(symbol: "star", text: z > 0 ? (z > 9 ? "9+" : "\(z)") : nil, an: false,
                             label: z > 0 ? "Vorschläge auf diesem Weg: \(z) in der Nähe" : "Vorschläge auf diesem Weg") {
                    zurKarte(t) { WegVorschlaegeWahl.shared.weg = .init(tag: t.schluessel, weg: w) }
                }
            }
            etappenKnopf(symbol: aus ? "eye.slash" : "eye", text: nil, an: false,
                         label: aus ? "Etappe auf der Karte einblenden" : "Etappe auf der Karte ausblenden") {
                var m = KartenFilter.menge(etappenAus)
                if aus { m.remove(s) } else { m.insert(s) }
                etappenAus = KartenFilter.text(m)
            }
        }
    }

    /// Wegpunkte/Vorschläge laufen auf der Karte: Bereich „Plan“ schließen bzw. von der Reiseseite zur Karte wechseln,
    /// dann (nach dem Wechsel, damit das Blatt der Karte erscheinen kann) die Auswahl setzen
    private func zurKarte(_ t: Tag, _ setzen: @escaping () -> Void) {
        if let zu = imKartenBereich { zu() } else if let aufKarte { aufKarte(reise.id, t.schluessel) }
        Task {
            try? await Task.sleep(for: .milliseconds(450))
            setzen()
        }
    }

    /// Web sugCount: Gemerkt + in Zielen gemerkt + Freunde (Ziele/Freunde nur, wenn schon geladen)
    private func vorschlagZahl(_ w: KartenWeg) -> Int {
        let p = WegVorschlaege.pfad(w)
        let z = WegVorschlaege.inZielen(ZieleModell.shared.ziele, reise: reise, pfad: p)
        let f = WegVorschlaege.vonFreunden(EntdeckenModell.shared.freunde.values.flatMap { $0 }, name: { _ in "" }, reise: reise, pfad: p)
        return (WegVorschlaege.gemerkt(reise, weg: w) + z + f).filter { !$0.inReise }.count
    }

    private func etappenKnopf(symbol: String, text: String?, an: Bool, label: String, aktion: @escaping () -> Void) -> some View {
        Button(action: aktion) {
            HStack(spacing: 3) {
                Image(systemName: symbol).font(.system(size: 12))
                if let text { Text(text).font(.system(size: 12, weight: .semibold)).monospacedDigit() }
            }
            .foregroundStyle(an ? Farbe.akzent : Farbe.leise)
            .padding(.horizontal, 9)
            .frame(height: 28)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }

    @ViewBuilder private func zeile(_ z: PlanZeile, _ t: Tag) -> some View {
        switch z {
        case .flug(let f):
            flugZeile(f, t)
        case .unterkunftStart(let h, let wechsel):
            HotelZeile(name: h.name, text: "Start" + (wechsel ? " · Check-out" : "") + (h.checkOut.map { " \($0)" } ?? ""))
                .modifier(Verschiebbar(id: "@hs", an: kannAendern) { q in verschieben(q, an: "@hs", t) })
        case .unterkunftEnde(let h, let beides, let wechsel):
            HotelZeile(name: h.name, text: (beides ? "Start und Ziel" : "Ziel") + (wechsel ? " · Check-in" : "") + (h.checkIn.map { " \($0)" } ?? ""))
                .modifier(Verschiebbar(id: "@he", an: kannAendern && !beides) { q in verschieben(q, an: "@he", t) })
        case .weg(let a, let b, let art, _, let meter, _):
            VStack(alignment: .leading, spacing: 0) {
                Button {
                    etappe = Etappe(von: a, nach: b, tag: t.schluessel, uhr: reise.uhrzeit(b.id) ?? reise.uhrzeit(a.id))
                } label: {
                    WegZeile(art: art, meter: meter)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Weg von \(a.name) nach \(b.name): \(art.name), etwa \(art.minuten(meter)) Minuten")
                // Web viaBtn · sugBtn · legvis: Wegpunkte, Vorschläge auf dem Weg (nur zu Fuß), Auge – rechts in der Etappen-Zeile
                .overlay(alignment: .trailing) {
                    if kannAendern { etappenKnoepfe(von: a, nach: b, art: art, t).padding(.trailing, 36) }
                }
                // Web `cb-leg` (Haupt-Thread, Karte/LeihradEbene.swift): Rad holen/abgeben an Leihrad-Stationen
                if art == .rad && !beobachter {
                    LeihradEtappe(reise: reise, von: a, nach: b)
                        .padding(.leading, 60).padding(.trailing, 16).padding(.bottom, 8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(Farbe.feld.opacity(0.7))
                }
            }
        case .stopp(let o, let n):
            stoppZeile(o, nummer: n, t)
        case .platzhalter(let p, let anzahl):
            Button { platzhalter = p } label: {
                InselZeile(titel: p.name,
                           unter: "Platzhalter · " +
                               (anzahl == 0 ? "noch keine Alternative" : anzahl == 1 ? "1 Alternative" : "\(anzahl) Alternativen"),
                           fett: reise.uhrzeit(p.id)) {
                    Image(systemName: PlatzhalterBlatt.symbol(p))
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Farbe.tag(t.nummer))
                        .frame(width: 32, height: 32)
                        .overlay(Circle().strokeBorder(Farbe.tag(t.nummer), style: StrokeStyle(lineWidth: 1.6, dash: [3, 2.6])))
                }
            }
            .buttonStyle(.plain)
            .modifier(Verschiebbar(id: p.id, an: kannAendern) { q in verschieben(q, an: p.id, t) })
        }
    }

    /// Flug am Tag wie Web `flRow`: „MUC → LIS“ fett mit „Landung 09:25“ bzw. „07:10–09:25 (+1)“ · Flugnummer,
    /// darunter „Munich → Lisbon“ und (nur Mitreisende) Sitz/Buchung mit Schloss. Ankunft oben am Tag mit Unterkunft:
    /// Knopf „Weg vom Flughafen zur Unterkunft“ (`flhotel`, eigene Navigation wie Route am Stopp).
    private func flugZeile(_ f: Flug, _ t: Tag) -> some View {
        let k = t.schluessel
        let landung = f.anTag == k && f.abTag != k
        let zeit = landung ? "Landung" + (f.anZeit.isEmpty ? "" : " \(f.anZeit)")
            : f.abZeit + (f.anZeit.isEmpty ? "" : "–\(f.anZeit)" + (!f.anTag.isEmpty && f.anTag != f.abTag ? " (+1)" : ""))
        let unter = [zeit, f.nummer].filter { !$0.isEmpty }.joined(separator: " · ")
        let ort = { (h: Flughafen?) in h.map { $0.stadt.isEmpty ? $0.name : $0.stadt } ?? "?" }
        let bk = beobachter ? nil : reise.flugBuchung(f.id)
        let privat = [bk?["seat"]?.text.map { "Sitz \($0)" }, bk?["bc"]?.text.map { "Buchung \($0)" }].compactMap { $0 }.joined(separator: " · ")
        let oben = (f.anTag == k && f.abTag < k) || (f.abTag == k && reise.fluege.first == f && f.abTag <= reise.start)
        let hotel = oben && kannAendern ? reise.unterkunftEnde(k) : nil
        return HStack(spacing: 12) {
            SymbolKreis(symbol: "airplane")
            VStack(alignment: .leading, spacing: 2) {
                Text("\(Text("\(f.von?.code ?? "?") → \(f.nach?.code ?? "?")").font(.system(size: 15.5, weight: .semibold)).foregroundStyle(Farbe.text))  \(Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise))")
                    .lineLimit(1)
                Text("\(ort(f.von)) → \(ort(f.nach))").font(.system(size: 13)).foregroundStyle(Farbe.leise).lineLimit(1)
                if let w = reise.flugHinweis(f), !beobachter {
                    Text(w).font(.system(size: 12.5, weight: .medium)).foregroundStyle(.orange)
                }
                if !privat.isEmpty {
                    Label(privat, systemImage: "lock").font(.system(size: 12.5)).foregroundStyle(Farbe.leise).labelStyle(.titleAndIcon)
                }
            }
            Spacer(minLength: 4)
            if let h = hotel, let l = h.lage {
                Button { route(NavigationModell.Ziel(id: "hotel|" + h.id, name: h.name, lage: l), t) } label: {
                    Image(systemName: "arrow.triangle.turn.up.right.diamond")
                        .font(.system(size: 17, weight: .light))
                        .foregroundStyle(Farbe.leise)
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Weg vom Flughafen zur Unterkunft \(h.name)")
            }
        }
        .padding(.leading, 16).padding(.trailing, 6).padding(.vertical, 9)
        .accessibilityElement(children: .contain)
    }

    /// Route am Stopp (Web `go` → openGo): eigene Navigations-Vorschau auf der Karte wie die Ortskarte. Außerhalb der Karte
    /// (Tagesplan von der Reiseseite) erst zur Karte an diesem Tag wechseln; ohne Karte (Vorschau) Apple Karten.
    private func route(_ o: Ort, _ l: Lage, _ t: Tag) {
        route(NavigationModell.Ziel(id: o.id, name: o.name, lage: l, ortId: o.id), t)
    }

    private func route(_ z: NavigationModell.Ziel, _ t: Tag) {
        if imKartenBereich != nil {
            NavigationModell.shared.vorschau(z)
        } else if let aufKarte {
            aufKarte(reise.id, t.schluessel)
            NavigationModell.shared.vorschau(z)
        } else if let u = URL(string: "maps://?daddr=\(z.lage.breite),\(z.lage.laenge)&dirflg=w") {
            oeffnen(u)
        }
    }

    private func stoppZeile(_ o: Ort, nummer: Int, _ t: Tag) -> some View {
        let fertig = reise.erledigt(o.id)
        let fotos = reise.fotos(o.id)
        let ph = beobachter ? nil : reise.platzhalter(fuer: o.id)
        return VStack(alignment: .leading, spacing: 0) {
            // Web `li.stop`: Nummer in Tagesfarbe, Name, „10:00 · Sehenswürdigkeit“, rechts Erledigt-Kreis und Navigation
            HStack(spacing: 0) {
                Button { ort = o } label: {
                    HStack(spacing: 12) {
                        if o.art == "hotel" { SymbolKreis(symbol: "bed.double") }
                        else { TagKreis(nummer: t.nummer, groesse: 32, zahl: nummer) }
                        VStack(alignment: .leading, spacing: 2) {
                            Text(o.name.isEmpty ? "Ohne Namen" : o.name)
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(Farbe.text)
                                .lineLimit(2)
                            if let u = unterzeileText(o) { u.font(.system(size: 14)).foregroundStyle(Farbe.leise).lineLimit(2) }
                        }
                        Spacer(minLength: 6)
                    }
                    .padding(.leading, 16)
                    .padding(.vertical, 12)
                    .contentShape(Rectangle())
                    .opacity(fertig ? 0.55 : 1)
                }
                .buttonStyle(.plain)
                if kannAendern && o.art != "hotel" {
                    Button {
                        reiseAendern(.erledigt(ort: o.id, an: !fertig), modell, frage: $frage, meldung: $meldung)
                    } label: {
                        Image(systemName: fertig ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22, weight: .light))
                            .foregroundStyle(fertig ? Farbe.akzent : Farbe.leise.opacity(0.6))
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                            .contentTransition(.symbolEffect(.replace))
                    }
                    .buttonStyle(.plain)
                    .sensoryFeedback(.success, trigger: fertig) { _, neu in neu }
                    .accessibilityLabel(fertig ? "Erledigt, antippen zum Zurücknehmen" : "Als erledigt markieren")
                }
                if let b = o.breite, let l = o.laenge {
                    Button { route(o, Lage(breite: b, laenge: l), t) } label: {
                        Image(systemName: "location")
                            .font(.system(size: 17, weight: .light))
                            .foregroundStyle(Farbe.leise)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Route zu \(o.name)")
                }
            }
            .padding(.trailing, 6)
            .contextMenu { if kannAendern { stoppMenue(o, t) } }
            // Wie Web (12.12.): Halten zeigt das Menü, Finger bewegen hebt den Ort an, Loslassen auf einem anderen sortiert
            .modifier(Verschiebbar(id: o.id, an: kannAendern) { q in verschieben(q, an: o.id, t) })
            if let w = geschlossen(o, t.schluessel) {
                Label(w, systemImage: "clock.badge.exclamationmark")
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(Farbe.loeschen)
                    .padding(.leading, 60)
                    .padding(.trailing, 16)
                    .padding(.bottom, 8)
            }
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
                .scrollGrundAus()
                .scrollIndicators(.hidden)
                .padding(.bottom, 10)
            }
        }
    }

    /// Unterzeile mit fetter Uhrzeit (Web: „<b>10:00</b> · Sehenswürdigkeit“)
    private func unterzeileText(_ o: Ort) -> Text? {
        let rest = unterzeileOhneZeit(o)
        guard let u = reise.uhrzeit(o.id) else { return rest.map { Text($0) } }
        let zeit = Text(u).fontWeight(.semibold).foregroundStyle(Farbe.text)
        guard let rest else { return zeit }
        return Text("\(zeit) · \(rest)")
    }

    private func unterzeileOhneZeit(_ o: Ort) -> String? {
        var t: [String] = []
        if o.art == "hotel" { t.append("Zwischenstopp in der Unterkunft") }
        else if let k = KategorieName.text(o) { t.append(k) }
        if let n = reise.notiz(o.id) { t.append(n) }
        return t.isEmpty ? nil : t.joined(separator: " · ")
    }

    private func tagebuch(_ text: String, highlight: Bool) -> some View {
        VStack(spacing: 6) {
            InselTitel(text: reise.tagesHighlight(tag).map { "Tagebuch · Highlight: \($0)" } ?? (highlight ? "Tagebuch · Highlight" : "Tagebuch"))
            Button { tagebuchOffen = true } label: {
                Insel {
                    Text(text)
                        .font(.system(size: 15))
                        .foregroundStyle(Farbe.text)
                        .multilineTextAlignment(.leading)
                        .padding(16)
                }
            }
            .buttonStyle(.plain)
            .disabled(!kannAendern)
        }
    }
}

/// Weg zwischen zwei Stopps: Symbol der Art, geschätzte Dauer und Entfernung (wie `.leg.tleg`)
struct WegZeile: View {
    let art: Wegart
    let meter: Double

    // Web `.leg.tleg`: graues Band, Symbol im weißen Kreis, „13 Min.“ fett, „· 1,0 km (ca.)“
    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: WegSymbol.weg(art))
                .font(.system(size: 13, weight: .regular))
                .foregroundStyle(Farbe.text)
                .frame(width: 32, height: 32)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: Circle())
                .overlay(Circle().strokeBorder(Farbe.leise.opacity(0.18), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.08), radius: 2, y: 1) // Web: weißer Kreis hebt sich mit leichtem Schatten vom Band ab
            // lange Wege als „5 Std. 43 Min.“ statt „343 Min.“ (Rundgang 21.12.2026)
            Text("\(Text(Navigation.dauer(Double(art.minuten(meter)) * 60)).font(.system(size: 15, weight: .semibold)).foregroundStyle(Farbe.text))\(Text(" · \(Geo.text(art == .fuss ? meter * 1.25 : meter)) (ca.)").font(.system(size: 14)).foregroundStyle(Farbe.leise))")
            Spacer()
            Image(systemName: "chevron.right").font(.system(size: 12, weight: .semibold)).foregroundStyle(Farbe.leise.opacity(0.5))
        }
        .padding(.leading, 16)
        .padding(.trailing, 16)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity)
        .background(Farbe.feld.opacity(0.7))
        .contentShape(Rectangle())
    }
}

/// Start/Ende in der Unterkunft (Web `li.ht.hx`): kleines „H“, Name und „Start 11:00“, alles gedämpft in einer Zeile
struct HotelZeile: View {
    let name: String
    let text: String
    var body: some View {
        HStack(spacing: 12) {
            Text("H")
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(Farbe.leise)
                .frame(width: 24, height: 24)
                .background(Farbe.feld, in: Circle())
                .frame(width: 32)
            Text("\(Text(name).font(.system(size: 14.5, weight: .medium)))  \(Text(text).font(.system(size: 13)))")
                .foregroundStyle(Farbe.leise)
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 9)
        .accessibilityElement(children: .combine)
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
            .scrollGrundAus()
            .scrollIndicators(.hidden)
            .glassEffect(.regular, in: Capsule())
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .onAppear { leser.scrollTo(gewaehlt, anchor: .center) }
            .onChange(of: gewaehlt) { withAnimation(.smooth) { leser.scrollTo(gewaehlt, anchor: .center) } }
        }
    }
}

/// Reihenfolge vor dem Verschieben (für „Rückgängig“)
private struct AlteReihenfolge: Equatable {
    let tag: String
    let ids: [String]
    var text = "Reihenfolge geändert"
    /// nach „Zurück zu Gemerkt“: erst wieder einplanen, dann die alte Reihenfolge
    var wiederEinplanen: String?
    /// nach dem Einplanen: wieder aus dem Tag nehmen
    var wiederEntfernen: String?
    /// nach dem Löschen: Ort bzw. Platzhalter aus dem Stand davor (`aus`) zurückholen
    var zurueckholen: String?
    var aus: JSONWert?
}

private extension View {
    /// Zeile ohne Listen-Hintergrund und -Einzug (Kopf, Knopf, Inseln)
    func frei() -> some View {
        listRowInsets(EdgeInsets()).listRowBackground(Color.clear).listRowSeparator(.hidden)
    }
}

/// iOS-Wischaktionen an Stopps (Web 3.3.1): links→rechts „Gemerkt“ (nicht bei erledigten Stopps und Platzhaltern),
/// rechts→links „Löschen“ (rot, sofort, Meldung mit Rückgängig; Ferdinand 20.12.2026). Weiterer Besuch: links „Besuch entfernen“.
private struct StoppWischen: ViewModifier {
    let zeile: PlanZeile
    let an: Bool
    let erledigt: (String) -> Bool
    let gemerkt: (Ort) -> Void
    let loeschen: (Ort) -> Void

    private var ort: Ort? {
        switch zeile {
        case .stopp(let o, _): o.art == "hotel" ? nil : o
        case .platzhalter(let p, _): p
        default: nil
        }
    }

    func body(content: Content) -> some View {
        if an, let o = ort {
            content
                .swipeActions(edge: .leading, allowsFullSwipe: true) {
                    if !o.istPlatzhalter && !erledigt(o.id) {
                        Button { gemerkt(o) } label: {
                            Label(o.unterortVon != nil ? "Besuch entfernen" : "Gemerkt",
                                  systemImage: o.unterortVon != nil ? "minus.circle" : "bookmark")
                        }
                        .tint(Farbe.akzent)
                    }
                }
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button { loeschen(o) } label: { Label("Löschen", systemImage: "trash") }
                        .tint(Farbe.loeschen)
                }
        } else {
            content
        }
    }
}

/// Ort im Tagesplan ziehbar und Ablageziel (iOS: Halten hebt an, gemeinsam mit dem Kontextmenü)
private struct Verschiebbar: ViewModifier {
    let id: String
    let an: Bool
    let fallen: (String) -> Void
    @State private var ziel = false

    func body(content: Content) -> some View {
        if an {
            content
                .draggable(id)
                .dropDestination(for: String.self) { ids, _ in
                    guard let q = ids.first, q != id else { return false }
                    fallen(q)
                    return true
                } isTargeted: { ziel = $0 }
                .background(ziel ? Farbe.akzent.opacity(0.12) : .clear)
                .sensoryFeedback(.impact(weight: .light), trigger: ziel) { _, neu in neu }
        } else {
            content
        }
    }
}

/// Eintrag im Plan: Gruppenkopf oder Planzeile
private enum PlanEintrag: Identifiable {
    case kopf(OrtsGruppe, Int)
    case zeile(PlanZeile)
    var id: String {
        switch self {
        case .kopf(let g, _): "k:" + g.id
        case .zeile(let z): z.id
        }
    }
}
