import SwiftUI
import YovamoKern

/// Planer „Route und Tage“ (Ferdinand 11.12.2026, Entwurf B; Vorbild `plHTML`): Vollbildseite ohne Karte.
/// Oben eine Insel „Route“ mit allen Zielen (Nächte), Etappen und Flügen dazwischen, darunter runde Knöpfe,
/// dann je Ziel ein Abschnitt mit Unterkunft je Nacht, Gemerkt und Tagen (aufklappbar, Tipp = Tagesplan).
/// Mitreisende ändern Nächte (− / +), Reihenfolge und Entfernen (Ziel gedrückt halten), Verkehrsmittel; „Reiseziel“ fügt hinzu.
/// Fallen dabei Tagespläne weg oder ziehen Unterkünfte mit, kommt vorher die Rückfrage wie in der Web-App.
struct PlanerSeite: View {
    let reise: Reise
    let beobachter: Bool
    @State private var zu: Set<String> = []        // eingeklappte Ziele
    @State private var offen: Set<String> = []     // aufgeklappte Tage
    @State private var gemerktOffen: Set<String> = []
    @State private var etappeOffen: Int?
    @State private var meldung: String?
    @State private var frage: Rueckfrage?
    @State private var zielSuche = false
    @State private var neuesZiel: OrtTreffer?          // wartet auf die Wahl, woher die Nacht kommt
    @State private var nachtGeber: Int?
    @State private var entfernen: PlanZiel?
    @State private var flugOffen: FlugWahl?
    @State private var zeitraumOffen = false
    /// wohin das gesuchte Reiseziel kommt (Web `pladd` mit data-i: Ende oder zwischen zwei Zielen)
    @State private var zielIndex = 0
    @Environment(\.reiseAufKarte) private var aufKarte
    @Environment(ReiseModell.self) private var modell: ReiseModell?

    private var kannAendern: Bool { !beobachter && (modell?.kannAendern ?? false) }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                routeKopf
                route
                knoepfe
                ForEach(reise.planZiele) { z in zielAbschnitt(z) }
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
                Text("Route").font(.system(size: 13, weight: .semibold)).foregroundStyle(Farbe.leise)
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

    private var route: some View {
        let ziele = reise.planZiele
        let fl = reise.flugEinordnung
        return Insel {
            ForEach(fl.oben) { f in
                flugZeile(f)
                InselLinie()
            }
            if ziele.isEmpty {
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
            ForEach(ziele) { z in
                if z.index > 0 {
                    if let fs = fl.etappe[z.index] {
                        ForEach(fs) { f in flugZeile(f) }
                        if kannAendern { HStack { Spacer(); zwischenPlus(z.index) }.padding(.trailing, 16) }
                    } else if let e = reise.etappe(zu: z.index) {
                        etappeZeile(e, a: ziele[z.index - 1], b: z)
                    }
                }
                zielZeile(z)
            }
            ForEach(fl.unten) { f in
                InselLinie()
                flugZeile(f)
            }
        }
    }

    private func zielZeile(_ z: PlanZiel) -> some View {
        let nn = reise.naechte(z)
        let von = z.von ?? reise.start, bis = z.bis ?? reise.ende
        let unter = reise.istOption ? "Termin offen" : (reise.istKette ? "" : "ganze Reise · ") + "\(Datum.kurz(von)) – \(Datum.kurz(bis))"
        return HStack(spacing: 12) {
            if reise.istKette {
                Image(systemName: "mappin")
                    .font(.system(size: 17, weight: .light))
                    .foregroundStyle(Farbe.leise)
                    .frame(width: 32, height: 32)
            } else {
                SymbolKreis(symbol: "mappin")
            }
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

    /// Etappe zwischen zwei Zielen: Verkehrsmittel und Dauer als weiße Kapsel; Antippen zeigt die Verkehrsmittel
    private func etappeZeile(_ e: ZielEtappe, a: PlanZiel, b: PlanZiel) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 12) {
                Image(systemName: WegSymbol.ziel(e.verkehr))
                    .font(.system(size: 13))
                    .foregroundStyle(Farbe.leise)
                    .frame(width: 32)
                Button {
                    withAnimation(.smooth(duration: 0.3)) { etappeOffen = etappeOffen == b.index ? nil : b.index }
                } label: {
                    HStack(spacing: 6) {
                        Text(e.verkehr.name).font(.system(size: 14))
                        if !e.dauer.isEmpty { Text("· ca. \(e.dauer)").font(.system(size: 14)) }
                        if kannAendern {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 10, weight: .semibold))
                                .rotationEffect(.degrees(etappeOffen == b.index ? 180 : 0))
                        }
                    }
                    .foregroundStyle(Farbe.leise)
                    .frame(height: 30)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!kannAendern)
                .accessibilityLabel("\(a.name) → \(b.name): \(e.verkehr.name)" + (e.dauer.isEmpty ? "" : ", ca. \(e.dauer)"))
                Spacer()
                if kannAendern { zwischenPlus(b.index) }
            }
            if etappeOffen == b.index {
                HStack(spacing: 8) {
                    ForEach(ZielVerkehr.allCases, id: \.self) { v in
                        Button {
                            guard kannAendern, v != e.verkehr || !e.gewaehlt, let modell else { return }
                            let i = b.index
                            withAnimation(.smooth(duration: 0.3)) { etappeOffen = nil }
                            Task { meldung = await modell.aendern(.zielVerkehr(index: i, verkehr: v)) }
                        } label: {
                        VStack(spacing: 4) {
                            Image(systemName: WegSymbol.ziel(v))
                                .font(.system(size: 15))
                                .foregroundStyle(v == e.verkehr ? .white : Farbe.text)
                                .frame(width: 40, height: 40)
                                .background(v == e.verkehr ? AnyShapeStyle(Farbe.akzent) : AnyShapeStyle(Farbe.feld), in: Circle())
                            Text(v.name).font(.system(size: 11.5)).foregroundStyle(Farbe.leise)
                        }
                        .frame(maxWidth: .infinity)
                        .opacity(v == e.verkehr ? 1 : 0.6)
                        .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!kannAendern)
                        .accessibilityLabel(v.name)
                        .accessibilityAddTraits(v == e.verkehr ? .isSelected : [])
                    }
                }
                .transition(.opacity)
            }
        }
        .padding(.leading, 16)
        .padding(.trailing, 16)
        .padding(.vertical, 2)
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

    /// Runde Knöpfe wie Web `.pl-adds`: Reiseziel (wenn schon eins da ist) · Flug · Unterkünfte (Zahl = Kandidaten) · Zeitraum
    @ViewBuilder private var knoepfe: some View {
        let unterkuenfte = !beobachter && !reise.istOption && reise.naechteGesamt > 0
        if kannAendern || unterkuenfte {
            HStack(alignment: .top, spacing: 0) {
                if kannAendern && !reise.planZiele.isEmpty {
                    Button { zielIndex = reise.planZiele.count; zielSuche = true } label: { BeschrifteterKnopf(symbol: "plus", text: "Reiseziel") }
                        .frame(maxWidth: .infinity)
                }
                if kannAendern {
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

    @ViewBuilder private func zielAbschnitt(_ z: PlanZiel) -> some View {
        let tage = reise.istOption ? [] : reise.tage(von: z)
        let nachts = reise.nachtAbschnitte(z)
        let gemerkt = beobachter ? [] : reise.gemerkt(bei: z)
        let fl = reise.flugEinordnung.imZiel[z.index] ?? []
        if !tage.isEmpty || !nachts.isEmpty || !gemerkt.isEmpty || !fl.isEmpty {
            let eingeklappt = zu.contains(z.id)
            let fehlt = nachts.contains { $0.unterkunft == nil }
            VStack(spacing: 6) {
                Button {
                    withAnimation(.smooth(duration: 0.3)) { if eingeklappt { zu.remove(z.id) } else { zu.insert(z.id) } }
                } label: {
                    HStack(spacing: 6) {
                        Text(z.name + (tage.isEmpty ? "" : " · \(tage.count) \(tage.count == 1 ? "Tag" : "Tage")")
                             + (eingeklappt && fehlt && !beobachter ? " · Unterkunft fehlt" : ""))
                            .font(.system(size: 15, weight: .semibold))
                            .foregroundStyle(Farbe.text)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Farbe.leise)
                            .rotationEffect(.degrees(eingeklappt ? -90 : 0))
                        Spacer()
                    }
                    .padding(.horizontal, 6)
                    .padding(.top, 8)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(eingeklappt ? "Ausklappen" : "Einklappen")
                if !eingeklappt {
                    Insel {
                        ForEach(nachts) { s in
                            nachtZeile(s)
                            InselLinie()
                        }
                        ForEach(fl) { f in
                            flugZeile(f)
                            InselLinie()
                        }
                        if !gemerkt.isEmpty {
                            gemerktZeile(gemerkt, schluessel: z.id)
                            InselLinie()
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

    private func nachtZeile(_ s: NachtAbschnitt) -> some View {
        Group {
            if let h = s.unterkunft {
                NavigationLink(value: ReiseWeg.unterkuenfte) {
                    InselZeile(titel: h.name, unter: Datum.naechteText(s.naechte) + " gebucht") { SymbolKreis(symbol: "bed.double") }
                }
                .buttonStyle(.plain)
            } else if beobachter {
                EmptyView()
            } else {
                NavigationLink(value: ReiseWeg.unterkuenfte) {
                    InselZeile(titel: s.nachtText, unter: "noch keine Unterkunft", wert: "Suchen", wertFarbe: Farbe.akzent, pfeil: false) {
                        Image(systemName: "bed.double")
                            .font(.system(size: 13))
                            .foregroundStyle(Farbe.leise)
                            .frame(width: 32, height: 32)
                            .overlay(Circle().strokeBorder(Farbe.leise.opacity(0.5), lineWidth: 1))
                    }
                }
                .buttonStyle(.plain)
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
