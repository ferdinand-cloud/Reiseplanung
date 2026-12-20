import SwiftUI
import YovamoKern

/// Planer „Reiseablauf zum Aufklappen“ als Reisefaden (Ferdinand 20.12.2026, Entwurf G Variante 2; Vorbild `plHTML`):
/// Vollbildseite ohne Karte. Eine Liste an einer Linie links: jedes Ziel steht einmal als Karte (nummerierter Knoten,
/// Nächte, Angaben-Zeile „Unterkunft · Tage · Stopps“), die Fahrt als kleiner Knoten dazwischen, Hinreise vor dem ersten
/// und Abreise nach dem letzten Ziel. Tipp auf die Angaben klappt „Unterkunft“ und „Tage“ auf. Darunter runde Knöpfe.
/// Mitreisende ändern Nächte (− / +), Reihenfolge und Entfernen (Ziel gedrückt halten), Verkehrsmittel; „Reiseziel“ fügt hinzu.
/// Fallen dabei Tagespläne weg oder ziehen Unterkünfte mit, kommt vorher die Rückfrage wie in der Web-App.
struct PlanerSeite: View {
    let reise: Reise
    let beobachter: Bool
    /// von Hand auf-/zugeklappte Ziele (Web `PL.zo`); ohne Eintrag gilt `standardOffen`
    @State private var zielOffen: [String: Bool] = [:]
    @State private var offen: Set<String> = []     // aufgeklappte Tage
    @State private var gemerktOffen: Set<String> = []
    /// offene Verkehrsmittel-Wahl: „e<Index>“ = Fahrt zum Ziel, „hin“ = Hinreise, „ab“ = Abreise (Web `PL.leg`)
    @State private var wahlOffen: String?
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    @State private var zielSuche = false
    @State private var neuesZiel: OrtTreffer?          // wartet auf die Wahl, woher die Nacht kommt
    @State private var nachtGeber: Int?
    @State private var entfernen: PlanZiel?
    @State private var flugOffen: FlugWahl?
    @State private var zeitraumOffen = false
    /// Bereich „Unterkunft in <Ziel>“ (Nacht für Nacht, 20.12.2026)
    @State private var unterkunftZiel: UnterkunftZielWahl?
    /// wohin das gesuchte Reiseziel kommt (Web `pladd` mit data-i: Ende oder zwischen zwei Zielen)
    @State private var zielIndex = 0
    @Environment(\.reiseAufKarte) private var aufKarte
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                routeKopf
                faden
                knoepfe
                ohneZiel
                if !kannAendern && !beobachter {
                    NurLesenHinweis(text: "Nächte, Reihenfolge und Verkehrsmittel ändern geht vorerst in der Web-App.")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 92)   // Luft unter dem letzten Tag (wie v1080)
        }
        .scrollGrundAus()
        .background(Farbe.grund)
        .speicherMeldung($meldung)
        .rueckfrage($frage, meldung: $meldung, modell: modell)
        .sheet(item: $flugOffen) { w in
            FlugBlatt(reise: reise, flug: w.flug) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) }
        }
        .sheet(isPresented: $zielSuche) {
            OrtSucheAnsicht(titel: "Reiseziel suchen") { t in zielHinzu(t) }
        }
        .confirmationDialog("Alle Nächte sind vergeben", isPresented: Binding(get: { neuesZiel != nil }, set: { if !$0 { neuesZiel = nil } }),
                            titleVisibility: .visible, presenting: neuesZiel) { t in
            Button("Reise um 1 Nacht verlängern") { zielSpeichern(t, .verlaengern) }
            if let g = nachtGeber, reise.planZiele.indices.contains(g) {
                Button("1 Nacht von „\(reise.planZiele[g].name)“ abgeben") { zielSpeichern(t, .abgeben(g)) }
            }
            Button("Ohne Nächte anlegen") { zielSpeichern(t, .keine) }
            Button("Abbrechen", role: .cancel) {}
        } message: { t in
            Text("Woher soll die Nacht für „\(t.name)“ kommen?")
        }
        .alert(entfernen.map { "„\($0.name)“ entfernen?" } ?? "", isPresented: Binding(get: { entfernen != nil }, set: { if !$0 { entfernen = nil } }),
               presenting: entfernen) { z in
            Button("Entfernen", role: .destructive) {
                reiseAendern(.zielEntfernen(index: z.index), modell, frage: $frage, meldung: $meldung)
            }
            Button("Abbrechen", role: .cancel) {}
        } message: { _ in
            Text("Die Nächte werden wieder frei. Tagespläne dieses Ziels kommen zurück zu Gemerkt.")
        }
        .sensoryFeedback(.selection, trigger: reise.naechteJeZiel)
        .sheet(item: $unterkunftZiel) { w in
            UnterkunftZielBlatt(reise: modell?.reise ?? reise, zielIndex: w.index, modell: modell, beobachter: beobachter, vorwahl: (w.von, w.bis))
        }
        .sheet(isPresented: $zeitraumOffen) {
            ZeitraumBlatt(start: reise.start, ende: reise.ende,
                          terminOffen: reise.istOption ? nil : { reiseAendern(.terminOffen, modell, frage: $frage, meldung: $meldung) }) { s, e in
                reiseAendern(.zeitraum(start: s, ende: e), modell, frage: $frage, meldung: $meldung)
            }
        }
        .ohneLeiste()
        .navigationTitle(reise.name.isEmpty ? "Planer" : reise.name)
        .navigationBarTitleDisplayMode(.inline)
        // Web-Kopf: Reisename, darunter „Planer“; Zahnrad öffnet die Reise-Einstellungen
        .toolbar {
            ToolbarItem(placement: .principal) {
                VStack(spacing: 0) {
                    Text(reise.name.isEmpty ? "Reise" : reise.name)
                        .font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text).lineLimit(1)
                    Text("Planer").font(.system(size: 12)).foregroundStyle(Farbe.leise)
                }
                .accessibilityElement(children: .combine)
            }
            ToolbarItem(placement: .topBarTrailing) {
                NavigationLink(value: ReiseWeg.einstellungen) { Image(systemName: "gearshape") }
                    .tint(Farbe.text) // Web: Zahnrad dunkel wie ×
                    .accessibilityLabel("Reise-Einstellungen")
            }
        }
    }

    // MARK: Route

    private var routeKopf: some View {
        let n = reise.naechteGesamt, v = reise.naechteVerteilt
        var teile: [String] = []
        if reise.istOption { teile.append("Termin noch offen") }
        else {
            if let z = Zeitraum.text(start: reise.start, ende: reise.ende) { teile.append(z) }
            teile.append(Datum.naechteText(n) + (reise.istKette ? (v < n ? ", \(v) von \(n) verteilt" : ", alle verteilt") : ""))
        }
        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text("Reiseablauf").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
                Spacer()
                Text(teile.joined(separator: " · ")).font(.system(size: 13)).foregroundStyle(Farbe.leise)
                    .multilineTextAlignment(.trailing)
            }
            if reise.istKette && n > 0 && v < n {
                ProgressView(value: Double(v), total: Double(n))
                    .tint(Farbe.akzent)
                    .accessibilityLabel("\(v) von \(n) Nächten verteilt")
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 8)
    }

    /// Farbe der Linie und der Ränder kleiner Knoten (Web `--plrf`)
    private var fadenFarbe: Color { Color(uiColor: .systemGray4) }
    private let knotenBreite: CGFloat = 26

    private var faden: some View {
        let ziele = reise.planZiele
        let fl = reise.flugEinordnung
        return Group {
            if ziele.isEmpty {
                ohneZiele(fl.oben)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    endZeile(abreise: false, fluege: fl.oben)
                    ForEach(ziele) { z in
                        if z.index > 0 {
                            if let fs = fl.etappe[z.index] {
                                flugFahrt(fs, index: z.index)
                            } else if let e = reise.etappe(zu: z.index) {
                                etappeZeile(e, a: ziele[z.index - 1], b: z)
                            }
                        }
                        zielKarte(z, fluege: fl.imZiel[z.index] ?? [])
                    }
                    endZeile(abreise: true, fluege: fl.unten)
                }
                // die Linie des Fadens: hinter den Knoten, von oben bis unten
                .background(alignment: .leading) {
                    Rectangle().fill(fadenFarbe)
                        .frame(width: 2)
                        .padding(.leading, knotenBreite / 2 - 1)
                        .padding(.vertical, 14)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    /// Noch kein Ziel: eine Insel mit schon eingetragenen Flügen und „Erstes Reiseziel eintragen“
    private func ohneZiele(_ fluege: [Flug]) -> some View {
        Insel {
            ForEach(fluege) { f in
                flugZeile(f)
                InselLinie()
            }
            if kannAendern {
                Button { zielIndex = 0; zielSuche = true } label: {
                    InselZeile(titel: "Erstes Reiseziel eintragen", unter: "Stadt suchen, Nächte verteilen", pfeil: false) {
                        SymbolKreis(symbol: "mappin")
                    }
                }
                .buttonStyle(.plain)
            } else {
                Text("Noch keine Reiseziele.")
                    .font(.system(size: 14.5)).foregroundStyle(Farbe.leise)
                    .padding(16)
            }
        }
    }

    /// Kleiner Knoten auf der Linie (Fahrt, Hinreise, Abreise); ohne Symbol = leerer Ring in Akzent („wählen“)
    private func kleinerKnoten(_ symbol: String?) -> some View {
        ZStack {
            Circle().fill(Farbe.grund)
            Circle().strokeBorder(symbol == nil ? Farbe.akzent : fadenFarbe, lineWidth: 1.5)
            if let symbol {
                Image(systemName: symbol).font(.system(size: 10.5)).foregroundStyle(Farbe.leise)
            }
        }
        .frame(width: 24, height: 24)
        .frame(width: knotenBreite)
        .accessibilityHidden(true)
    }

    /// Ziel als Karte am Faden: Knoten mit Nummer, Kopf (Name, Zeitraum, Nächte), Angaben-Zeile, aufgeklappt Unterkunft und Tage
    private func zielKarte(_ z: PlanZiel, fluege: [Flug]) -> some View {
        let tage = reise.istOption ? [] : reise.tage(von: z)
        let alleNaechte = reise.zielNachtAbschnitte(z)
        let nachts = beobachter ? alleNaechte.filter { $0.abschnitt.unterkunft != nil } : alleNaechte
        let gemerkt = beobachter ? [] : reise.gemerkt(bei: z)
        let inhalt = !tage.isEmpty || !nachts.isEmpty || !gemerkt.isEmpty || !fluege.isEmpty
        let auf = inhalt && (zielOffen[z.id] ?? standardOffen(z))
        return HStack(alignment: .top, spacing: 10) {
            Text("\(z.index + 1)")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Color(uiColor: .systemBackground))
                .frame(width: knotenBreite, height: knotenBreite)
                .background(Farbe.text, in: Circle())
                .padding(.top, 14)
                .accessibilityHidden(true)
            Insel {
                zielZeile(z)
                if inhalt {
                    angabenZeile(z, tage: tage, nachts: alleNaechte, auf: auf)
                }
                if auf {
                    if !nachts.isEmpty {
                        InselLinie()
                        abschnittTitel("Unterkunft")
                        ForEach(nachts) { s in
                            nachtZeile(s, z)
                            if s.id != nachts.last?.id { InselLinie() }
                        }
                    }
                    if !tage.isEmpty || !gemerkt.isEmpty || !fluege.isEmpty {
                        InselLinie()
                        abschnittTitel("Tage")
                        ForEach(fluege) { f in
                            flugZeile(f)
                            InselLinie()
                        }
                        if !gemerkt.isEmpty {
                            gemerktZeile(gemerkt, schluessel: z.id)
                            if !tage.isEmpty { InselLinie() }
                        }
                        ForEach(tage) { t in
                            tagZeile(t)
                            if t.id != tage.last?.id { InselLinie() }
                        }
                    }
                }
            }
        }
    }

    /// Standard wie Web `plZDef`: offen, wenn es nur ein Ziel gibt oder heute in diesem Ziel liegt
    private func standardOffen(_ z: PlanZiel) -> Bool {
        if reise.planZiele.count < 2 { return true }
        guard !reise.istOption, let von = z.von, let bis = z.bis else { return false }
        let heute = heuteSchluessel()
        return von <= heute && heute <= bis
    }

    /// Kleine Überschrift in der aufgeklappten Karte („Unterkunft“, „Tage“; Web `.pl-gl`)
    private func abschnittTitel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12.5, weight: .semibold))
            .foregroundStyle(Farbe.leise)
            .padding(.horizontal, 16)
            .padding(.top, 12)
            .padding(.bottom, 2)
            .accessibilityAddTraits(.isHeader)
    }

    /// Angaben-Zeile des Ziels (Web `.pl-zsum`): „Unterkunft offen“ bzw. Name der Unterkunft · Tage · Stopps; Tipp klappt auf/zu
    private func angabenZeile(_ z: PlanZiel, tage: [Tag], nachts: [ZielNachtAbschnitt], auf: Bool) -> some View {
        // „Unterwegs“ (Nachtflug oder von Hand) zählt nicht als offen
        let fehlt = !beobachter && nachts.contains { $0.offen }
        var namen: [String] = []
        for s in nachts { if let h = s.abschnitt.unterkunft, !namen.contains(h.name) { namen.append(h.name) } }
        let stopps = tage.reduce(0) { n, t in n + reise.stopps(t.schluessel).filter { $0.art != "hotel" && $0.kategorie != "hotel" }.count }
        var rest: [String] = []
        if !fehlt && !namen.isEmpty { rest.append(namen.joined(separator: ", ")) }
        if !tage.isEmpty {
            rest.append("\(tage.count) \(tage.count == 1 ? "Tag" : "Tage")")
            rest.append(stopps == 0 ? "noch leer" : "\(stopps) \(stopps == 1 ? "Stopp" : "Stopps")")
        }
        let restText = rest.joined(separator: " · ")
        return Button {
            withAnimation(.smooth(duration: 0.3)) { zielOffen[z.id] = !auf }
        } label: {
            HStack(spacing: 0) {
                if fehlt {
                    Text("Unterkunft offen").font(.system(size: 14, weight: .semibold)).foregroundStyle(Farbe.text)
                    if !restText.isEmpty { Text(" · ").font(.system(size: 14)).foregroundStyle(Farbe.leise) }
                }
                Text(restText).font(.system(size: 14)).foregroundStyle(Farbe.text.opacity(0.8)).lineLimit(1)
                Spacer(minLength: 8)
                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Farbe.leise)
                    .rotationEffect(.degrees(auf ? 180 : 0))
            }
            .padding(.horizontal, 16)
            .padding(.top, 2)
            .padding(.bottom, 12)
            .frame(minHeight: 32)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(z.name): " + (fehlt ? "Unterkunft offen" + (restText.isEmpty ? "" : ", ") : "") + restText)
        .accessibilityHint(auf ? "Unterkunft und Tage zuklappen" : "Unterkunft und Tage zeigen")
        .accessibilityIdentifier("planer-angaben-\(z.index)")
    }

    private func zielZeile(_ z: PlanZiel) -> some View {
        let nn = reise.naechte(z)
        let von = z.von ?? reise.start, bis = z.bis ?? reise.ende
        let unter = reise.istOption ? "Termin offen" : (reise.istKette ? "" : "ganze Reise · ") + "\(Datum.kurz(von)) – \(Datum.kurz(bis))"
        return HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(z.name.isEmpty ? "Ziel" : z.name).font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
                Text(unter).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                    .lineLimit(1).minimumScaleFactor(0.85) // Web: Zeitraum in einer Zeile neben „− 3 Nächte +“
            }
            .layoutPriority(1)
            Spacer(minLength: 8)
            if !reise.istOption {
                if kannAendern && reise.istKette {
                    // Web `.nn-st`: graue Kapsel „− 3 Nächte +“
                    HStack(spacing: 2) {
                        nachtKnopf(z, -1, aus: nn == 0)
                        HStack(alignment: .firstTextBaseline, spacing: 3) {
                            Text("\(nn)").font(.system(size: 16, weight: .semibold)).foregroundStyle(Farbe.text)
                                .contentTransition(.numericText())
                            Text(nn == 1 ? "Nacht" : "Nächte").font(.system(size: 13)).foregroundStyle(Farbe.leise)
                        }
                        .frame(minWidth: 56)
                        .accessibilityElement(children: .combine)
                        nachtKnopf(z, 1, aus: reise.naechteVerteilt >= reise.naechteGesamt)
                    }
                    .padding(.horizontal, 2)
                    .frame(height: 36)
                    .background(Farbe.feld, in: Capsule())
                    .animation(.smooth(duration: 0.25), value: nn)
                } else {
                    Text(Datum.naechteText(nn)).font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
        .contextMenu {
            // Web PLH-Menü „Auf der Karte zeigen“: Karte an der Reise, am ersten Tag dieses Ziels
            if let aufKarte {
                Button { aufKarte(reise.id, z.von ?? reise.tage.first?.schluessel) } label: { Label("Auf der Karte zeigen", systemImage: "map") }
                Divider()
            }
            if kannAendern && reise.planZiele.count > 1 {
                Button { zielVerschieben(z.index, -1) } label: { Label("Nach oben", systemImage: "arrow.up") }
                    .disabled(z.index == 0)
                Button { zielVerschieben(z.index, 1) } label: { Label("Nach unten", systemImage: "arrow.down") }
                    .disabled(z.index == reise.planZiele.count - 1)
            }
            if kannAendern {
                Divider()
                Button(role: .destructive) { entfernen = z } label: { Label("Ziel entfernen", systemImage: "trash") }
            }
        }
    }

    /// − / + an den Nächten eines Ziels (`ortStep`); + nur, solange Nächte frei sind
    private func nachtKnopf(_ z: PlanZiel, _ d: Int, aus: Bool) -> some View {
        Button {
            reiseAendern(.naechte(index: z.index, delta: d), modell, frage: $frage, meldung: $meldung)
        } label: {
            Image(systemName: d < 0 ? "minus" : "plus")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(Farbe.text)
                .frame(width: 32, height: 32)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(aus)
        .opacity(aus ? 0.35 : 1)
        .accessibilityLabel(d < 0 ? "Eine Nacht weniger in \(z.name)" : "Eine Nacht mehr in \(z.name)")
    }

    private func zielVerschieben(_ i: Int, _ d: Int) {
        reiseAendern(.zielVerschieben(von: i, nach: i + d), modell, frage: $frage, meldung: $meldung)
    }

    /// Fahrt zwischen zwei Zielen: kleiner Knoten auf der Linie, daneben Verkehrsmittel und Dauer; Antippen zeigt die Verkehrsmittel
    private func etappeZeile(_ e: ZielEtappe, a: PlanZiel, b: PlanZiel) -> some View {
        let key = "e\(b.index)"
        return VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                kleinerKnoten(WegSymbol.ziel(e.verkehr))
                Button {
                    withAnimation(.smooth(duration: 0.3)) { wahlOffen = wahlOffen == key ? nil : key }
                } label: {
                    HStack(spacing: 6) {
                        Text(e.verkehr.name).font(.system(size: 14.5, weight: .medium)).foregroundStyle(Farbe.text)
                        if !e.dauer.isEmpty { Text("· ca. \(e.dauer)").font(.system(size: 14.5)).foregroundStyle(Farbe.leise) }
                        if kannAendern { wahlPfeil(wahlOffen == key) }
                    }
                    .frame(minHeight: 32)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!kannAendern)
                .accessibilityLabel("\(a.name) → \(b.name): \(e.verkehr.name)" + (e.dauer.isEmpty ? "" : ", ca. \(e.dauer)"))
                Spacer()
                if kannAendern { zwischenPlus(b.index) }
            }
            if wahlOffen == key {
                verkehrWahl(aktuell: e.verkehr, gewaehlt: e.gewaehlt) { v in
                    guard let modell else { return }
                    let i = b.index
                    if v != .flug { withAnimation(.smooth(duration: 0.3)) { wahlOffen = nil } }
                    Task { meldung = await modell.aendern(.zielVerkehr(index: i, verkehr: v)) }
                }
            }
        }
    }

    /// Flug statt Fahrt am Wechseltag: Knoten mit Flugzeug, daneben die Flüge als Insel
    private func flugFahrt(_ fluege: [Flug], index: Int) -> some View {
        HStack(alignment: .top, spacing: 10) {
            kleinerKnoten("airplane").padding(.top, 14)
            Insel {
                ForEach(fluege) { f in
                    flugZeile(f)
                    if f.id != fluege.last?.id { InselLinie() }
                }
            }
            if kannAendern { zwischenPlus(index).padding(.top, 8) }
        }
    }

    /// Hinreise vor dem ersten und Abreise nach dem letzten Ziel (Ferdinand 20.12.2026; Web `.pl-end`): eigene Karte am Anfang
    /// bzw. Ende des Fadens mit zartem Akzentton, abgesetzt vom Weiß der Ziele (Vorschlag 1 · Hintergrund C). Eingetragene Flüge
    /// stehen hier, sonst wählbares Verkehrsmittel (`hinv`/`abv`); ohne Wahl gestrichelter Rahmen mit „wählen“.
    /// Wer nicht ändern darf, sieht nur Eingetragenes.
    @ViewBuilder private func endZeile(abreise: Bool, fluege: [Flug]) -> some View {
        let name = abreise ? "Abreise" : "Hinreise"
        let key = abreise ? "ab" : "hin"
        let v = abreise ? reise.abVerkehr : reise.hinVerkehr
        if !fluege.isEmpty {
            HStack(alignment: .top, spacing: 10) {
                endKnoten("airplane").padding(.top, 13)
                VStack(alignment: .leading, spacing: 0) {
                    endName(name).padding(.horizontal, 16).padding(.top, 12)
                    ForEach(fluege) { f in
                        flugZeile(f)
                        if f.id != fluege.last?.id { InselLinie() }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(endTon, in: endForm)
            }
        } else if kannAendern || v != nil {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    endKnoten(v.map(WegSymbol.ziel) ?? "plus")
                    Button {
                        withAnimation(.smooth(duration: 0.3)) { wahlOffen = wahlOffen == key ? nil : key }
                    } label: {
                        HStack(spacing: 8) {
                            endName(name).frame(width: 62, alignment: .leading)
                            Text(v?.name ?? "wählen").font(.system(size: 15.5, weight: .medium))
                                .foregroundStyle(v == nil ? Farbe.akzent : Farbe.text)
                            Spacer(minLength: 8)
                            if kannAendern { wahlPfeil(wahlOffen == key) }
                        }
                        .padding(.horizontal, 16)
                        .frame(minHeight: 52)
                        .background {
                            if v == nil {
                                endForm.strokeBorder(Farbe.akzent.opacity(0.6), style: StrokeStyle(lineWidth: 1.25, dash: [4, 3]))
                            } else {
                                endForm.fill(endTon)
                            }
                        }
                        .contentShape(endForm)
                    }
                    .buttonStyle(.plain)
                    .disabled(!kannAendern)
                    .accessibilityLabel(name + ": " + (v?.name ?? "wählen"))
                    .accessibilityIdentifier("planer-\(key)")
                }
                if wahlOffen == key {
                    verkehrWahl(aktuell: v, gewaehlt: v != nil) { neu in
                        guard let modell else { return }
                        if neu != .flug { withAnimation(.smooth(duration: 0.3)) { wahlOffen = nil } }
                        Task { meldung = await modell.aendern(.anAbreiseVerkehr(abreise: abreise, verkehr: neu)) }
                    }
                }
            }
        }
    }

    /// Zarter Akzentton der Karten Hinreise/Abreise (Web: 11 % Akzent)
    private var endTon: Color { Farbe.akzent.opacity(0.11) }
    private var endForm: RoundedRectangle { RoundedRectangle(cornerRadius: 22, style: .continuous) }

    private func endName(_ name: String) -> some View {
        Text(name).font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.akzent)
    }

    /// Knoten von Hinreise/Abreise: so groß wie der Knoten eines Ziels, Ring und Symbol in Akzent
    private func endKnoten(_ symbol: String) -> some View {
        ZStack {
            Circle().fill(Farbe.grund)
            Circle().strokeBorder(Farbe.akzent, lineWidth: 1.5)
            Image(systemName: symbol).font(.system(size: 11)).foregroundStyle(Farbe.akzent)
        }
        .frame(width: knotenBreite, height: knotenBreite)
        .accessibilityHidden(true)
    }

    private func wahlPfeil(_ auf: Bool) -> some View {
        Image(systemName: "chevron.down")
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(Farbe.leise)
            .rotationEffect(.degrees(auf ? 180 : 0))
    }

    /// Verkehrsmittel zur Wahl (Web `.pl-modes`): Auto · Zug · Bus · Flug · Fähre; bei Flug zusätzlich „Flugdaten eintragen“
    private func verkehrWahl(aktuell: ZielVerkehr?, gewaehlt: Bool, wahl: @escaping (ZielVerkehr) -> Void) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                ForEach(ZielVerkehr.allCases, id: \.self) { v in
                    Button {
                        guard kannAendern, v != aktuell || !gewaehlt else { return }
                        wahl(v)
                    } label: {
                        VStack(spacing: 4) {
                            Image(systemName: WegSymbol.ziel(v))
                                .font(.system(size: 15))
                                .foregroundStyle(v == aktuell ? Farbe.aufAkzent : Farbe.text)
                                .frame(width: 40, height: 40)
                                .akzentWahl(v == aktuell, sonst: Farbe.feld, in: Circle())
                            Text(v.name).font(.system(size: 11.5)).foregroundStyle(Farbe.leise)
                        }
                        .frame(maxWidth: .infinity)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(v.name)
                    .accessibilityAddTraits(v == aktuell ? .isSelected : [])
                }
            }
            if aktuell == .flug && gewaehlt {
                Button { flugOffen = FlugWahl(flug: nil) } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "airplane").font(.system(size: 13))
                        Text("Flugdaten eintragen").font(.system(size: 14.5, weight: .medium))
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
                    }
                    .foregroundStyle(Farbe.akzent)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.leading, knotenBreite + 10)
        .transition(.opacity)
    }

    /// „+“ zwischen zwei Zielen (Web `.pl-plus`): Reiseziel an dieser Stelle einfügen
    private func zwischenPlus(_ i: Int) -> some View {
        Button { zielIndex = i; zielSuche = true } label: {
            Image(systemName: "plus")
                .font(.system(size: 16, weight: .regular))
                .foregroundStyle(Farbe.akzent)
                .frame(width: 36, height: 36)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Ziel dazwischen einfügen")
    }

    @ViewBuilder private func flugZeile(_ f: Flug) -> some View {
        let bk = beobachter ? nil : reise.flugBuchung(f.id)
        let privat = [bk?["seat"]?.text.map { "Sitz \($0)" }, bk?["bc"]?.text.map { "Buchung \($0)" }].compactMap { $0 }.joined(separator: " · ")
        let hinweis = beobachter ? nil : reise.flugHinweis(f)
        let unter = f.zeiten + (privat.isEmpty ? "" : "\n" + privat) + (hinweis.map { "\n⚠︎ " + $0 } ?? "")
        if kannAendern {
            Button { flugOffen = FlugWahl(flug: f) } label: {
                InselZeile(titel: f.titel, unter: unter, pfeil: true) { SymbolKreis(symbol: "airplane") }
            }
            .buttonStyle(.plain)
        } else {
            InselZeile(titel: f.titel, unter: unter, pfeil: false) { SymbolKreis(symbol: "airplane") }
        }
    }

    // MARK: Runde Knöpfe

    /// Runde Knöpfe wie Web `.pl-adds`: Reiseziel (wenn schon eins da ist) · Unterkünfte (Zahl = Kandidaten) · Zeitraum.
    /// „Flug“ nur noch, solange es kein Ziel gibt – sonst über Hinreise/Abreise/Fahrt › Flug › „Flugdaten eintragen“ (20.12.2026)
    @ViewBuilder private var knoepfe: some View {
        let unterkuenfte = !beobachter && !reise.istOption && reise.naechteGesamt > 0
        if kannAendern || unterkuenfte {
            HStack(alignment: .top, spacing: 0) {
                if kannAendern && !reise.planZiele.isEmpty {
                    Button { zielIndex = reise.planZiele.count; zielSuche = true } label: { BeschrifteterKnopf(symbol: "plus", text: "Reiseziel") }
                        .frame(maxWidth: .infinity)
                }
                if kannAendern && reise.planZiele.isEmpty {
                    Button { flugOffen = FlugWahl(flug: nil) } label: { BeschrifteterKnopf(symbol: "airplane", text: "Flug") }
                        .frame(maxWidth: .infinity)
                }
                if unterkuenfte {
                    NavigationLink(value: ReiseWeg.unterkuenfte) {
                        BeschrifteterKnopf(symbol: "bed.double", text: "Unterkünfte", zahl: reise.unterkunftKandidaten.count)
                    }
                    .frame(maxWidth: .infinity)
                }
                if kannAendern {
                    Button { zeitraumOffen = true } label: { BeschrifteterKnopf(symbol: "calendar", text: "Zeitraum") }
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel(reise.istOption ? "Zeitraum wählen" : "Zeitraum ändern")
                }
            }
            .buttonStyle(.plain)
        }
    }

    /// Neues Reiseziel ans Ende (`plAddOrt`): freie Nächte bekommt es, sonst Rückfrage, woher die Nacht kommt
    private func zielHinzu(_ t: OrtTreffer) {
        let f = ReiseBearbeiten.zielNachtFrage(reise.roh, index: min(zielIndex, reise.planZiele.count))
        if f.frage { nachtGeber = f.geber; neuesZiel = t } else { zielSpeichern(t, .frei) }
    }

    private func zielSpeichern(_ t: OrtTreffer, _ q: NachtQuelle) {
        reiseAendern(.zielHinzu(index: min(zielIndex, reise.planZiele.count), id: ReiseBearbeiten.neueId("o"), name: t.name,
                                breite: t.breite, laenge: t.laenge, naechte: q), modell, frage: $frage, meldung: $meldung)
    }

    // MARK: Ziele

    /// Unterkunft-Zeile eines Ziels: gebucht, unterwegs oder noch offen. Tipp öffnet den Bereich „Unterkunft in <Ziel>“
    /// (Nacht für Nacht, Web `plstay` → `stayZOpen`); Beobachter sehen nur Gebuchtes und kommen zur Unterkünfte-Seite.
    private func nachtZeile(_ a: ZielNachtAbschnitt, _ z: PlanZiel) -> some View {
        let s = a.abschnitt
        return Group {
            if beobachter {
                if let h = s.unterkunft {
                    NavigationLink(value: ReiseWeg.unterkuenfte) {
                        InselZeile(titel: h.name, unter: Datum.naechteText(s.naechte) + " gebucht") { SymbolKreis(symbol: "bed.double") }
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Button {
                    unterkunftZiel = UnterkunftZielWahl(index: z.index, von: s.von, bis: s.bis)
                } label: {
                    if let h = s.unterkunft {
                        InselZeile(titel: h.name, unter: Datum.naechteText(s.naechte) + " gebucht") { SymbolKreis(symbol: "bed.double") }
                    } else if a.unterwegs {
                        InselZeile(titel: "Unterwegs", unter: "\(s.nachtText) · keine Unterkunft nötig") {
                            SymbolKreis(symbol: "point.topleft.down.to.point.bottomright.curvepath")
                        }
                    } else {
                        InselZeile(titel: s.nachtText, unter: "noch keine Unterkunft", wert: "Suchen", wertFarbe: Farbe.akzent, pfeil: false) {
                            Image(systemName: "bed.double")
                                .font(.system(size: 13))
                                .foregroundStyle(Farbe.leise)
                                .frame(width: 32, height: 32)
                                .overlay(Circle().strokeBorder(Farbe.leise.opacity(0.5), lineWidth: 1))
                        }
                    }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("planer-unterkunft-\(z.index)-\(s.von)")
            }
        }
    }

    private func gemerktZeile(_ g: [Ort], schluessel: String) -> some View {
        let auf = gemerktOffen.contains(schluessel)
        return VStack(alignment: .leading, spacing: 0) {
            Button {
                withAnimation(.smooth(duration: 0.3)) { if auf { gemerktOffen.remove(schluessel) } else { gemerktOffen.insert(schluessel) } }
            } label: {
                InselZeile(titel: "Gemerkt · \(g.count)",
                           unter: auf ? nil : g.prefix(3).map(\.name).joined(separator: ", "), pfeil: true, pfeilDrehung: auf ? 90 : 0) {
                    SymbolKreis(symbol: "bookmark")
                }
            }
            .buttonStyle(.plain)
            if auf {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(g) { o in
                        HStack(spacing: 10) {
                            Image(systemName: Kategorie.symbol(o)).font(.system(size: 12)).foregroundStyle(Farbe.leise).frame(width: 20)
                            Text(o.name).font(.system(size: 14.5)).foregroundStyle(Farbe.text)
                        }
                    }
                }
                .padding(.leading, 66)
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
    }

    private func tagZeile(_ t: Tag) -> some View {
        let stopps = reise.stopps(t.schluessel).filter { $0.art != "hotel" && $0.kategorie != "hotel" }
        let auf = offen.contains(t.id)
        let unter = stopps.isEmpty ? "noch leer"
            : "\(stopps.count) \(stopps.count == 1 ? "Stopp" : "Stopps")" + (auf ? "" : " · " + stopps.prefix(3).map(\.name).joined(separator: ", "))
        return VStack(alignment: .leading, spacing: 0) {
            // Web `.pl-day`: ganze Zeile klappt die Stopps auf, Pfeil dreht sich
            Button {
                withAnimation(.smooth(duration: 0.3)) { if auf { offen.remove(t.id) } else { offen.insert(t.id) } }
            } label: {
                InselZeile(titel: Datum.kurz(t.schluessel), unter: unter, pfeil: true, pfeilDrehung: auf ? 90 : 0) {
                    TagKreis(nummer: t.nummer, groesse: 32)
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint(auf ? "Stopps zuklappen" : "Stopps zeigen")
            if auf {
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(stopps) { o in
                        HStack(spacing: 10) {
                            Image(systemName: Kategorie.symbol(o)).font(.system(size: 12)).foregroundStyle(Farbe.leise).frame(width: 20)
                            Text(o.name).font(.system(size: 14.5)).foregroundStyle(Farbe.text)
                                .opacity(reise.erledigt(o.id) ? 0.55 : 1)
                            if let u = reise.uhrzeit(o.id) { Text(u).font(.system(size: 13)).foregroundStyle(Farbe.leise) }
                        }
                    }
                    if stopps.isEmpty {
                        Text("Noch keine Stopps").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
                    }
                    tagAufKarte(t)
                        .padding(.top, 2)
                }
                .padding(.leading, 64)
                .padding(.bottom, 12)
                .transition(.opacity)
            }
        }
    }

    /// „Tag auf der Karte planen ›“ (Web `.pl-dmap`)
    @ViewBuilder private func tagAufKarte(_ t: Tag) -> some View {
        let inhalt = HStack(spacing: 8) {
            Image(systemName: "mappin").font(.system(size: 13))
            Text("Tag auf der Karte planen").font(.system(size: 14, weight: .medium))
            Image(systemName: "chevron.right").font(.system(size: 11, weight: .semibold))
        }
        .foregroundStyle(Farbe.akzent)
        .frame(minHeight: 32)
        .contentShape(Rectangle())
        if let aufKarte {
            Button { aufKarte(reise.id, t.schluessel) } label: { inhalt }.buttonStyle(.plain)
        } else {
            NavigationLink(value: ReiseWeg.tag(t.schluessel)) { inhalt }.buttonStyle(.plain)
        }
    }

    @ViewBuilder private var ohneZiel: some View {
        let rest = reise.tageOhneZiel
        if !rest.isEmpty {
            VStack(spacing: 6) {
                InselTitel(text: reise.planZiele.count > 1 ? "Noch ohne Ziel · Nächte mit + bei einem Ziel verteilen" : "Noch ohne Ziel")
                Insel {
                    ForEach(rest) { t in
                        tagZeile(t)
                        if t.id != rest.last?.id { InselLinie() }
                    }
                }
            }
        }
    }
}

/// Flug zum Bearbeiten (nil = neuer Flug)
struct FlugWahl: Identifiable {
    let id = UUID()
    let flug: Flug?
}

/// Welches Ziel der Bereich „Unterkunft in <Ziel>“ zeigt; `von`/`bis` = Nächte der angetippten Zeile
struct UnterkunftZielWahl: Identifiable {
    let id = UUID()
    let index: Int
    let von: String
    let bis: String
}
