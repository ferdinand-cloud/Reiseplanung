import SwiftUI
import MapKit
import YovamoKern

/// „Gemerkt“ einer Reise als Bereich von unten (Vorbild: Reiter Gemerkt der Web-App, Entwurf C2 vom 08.12.2026,
/// 17-wunschliste-reise.js `renderWish`/`gmHead`/`gmStMenu`/`gmSortMenu`). Nie „Wunschliste“ anzeigen (Regel 08.12.).
/// Oben Kategorien als runde Knöpfe (Mehrfachauswahl), darunter Umschalter Offen/Eingeplant/Zurückgestellt (Ferdinand 20.12.2026:
/// statt des unscheinbaren Menüs) und Ordnen (auch nach Tag). Tipp auf einen Ort = auf der Karte zeigen (`gewaehlt`).
/// Mitreisende: Einplanen, Zurückstellen, Löschen, Ort suchen und merken, aus gemerkten Zielen übernehmen
/// („Auf Tage verteilen“ entfernt, Ferdinand 20.12.2026). Beobachter sehen Gemerkt nicht (Regel).
/// Schreiben nur über `ReiseModell.aendern` (ReiseSpeicher des Planer-Threads).
struct GemerktListe: View {
    let reise: Reise
    /// Tag für „nah am Tag“ (Karte: gewählter Tag), sonst heute bzw. erstes Ziel
    var tag: String? = nil
    let gewaehlt: (Ort) -> Void
    /// Tag-Kapsel an eingeplanten Orten (Web `gotoday`): springt zu dem Tag; nil = Kapsel ohne Sprung
    var tagOeffnen: ((String) -> Void)? = nil
    /// nur für den Bildvergleich: Planen-Knöpfe ohne ReiseModell zeigen
    var vorschauKann = false
    /// Karte › Bezirk › „Gemerkte hier zeigen“ (Web nbshow): mit diesem Bezirk als Filter und „Offen“ starten
    var startBezirk: String? = nil

    @Environment(ReiseModell.self) private var modell: ReiseModell?
    @Environment(\.dismiss) private var schliessen
    @Environment(\.xImKopf) private var xImKopf
    @AppStorage("gemerkt.ordnung") private var ordnungRoh = GemerktOrdnung.bezirk.rawValue
    @State private var stand = GemerktStand.offen
    @State private var kategorien: Set<String> = []
    @State private var suche = ""
    /// geteilte Liste, deren Link in die Suche eingefügt wurde
    @State private var geteilteListe: ListeEmpfangenWahl?
    @State private var einplanen: Ort?
    /// Web `plan`: „… ist jetzt Stopp n am …“ mit Rückgängig
    @State private var eingeplant: UntenMeldung?
    @State private var loeschen: Ort?
    @State private var alsHotel: UnterkunftWahl?
    @State private var weitererBesuch: Ort?
    /// Filter „Gruppe“ (Web `wfilt` g:…), leer = alle
    @State private var gruppeFilter = ""
    /// Roadtrip: nur Orte am gewählten Ziel (Web `wZiel`/`zfOk`, nächstes Ziel bis 100 km)
    @State private var zielFilter = ""
    @State private var gruppenOffen = false
    /// Filter „Liste“ (Web `activeList`, `inList`): leer = alle, "none" = ohne Liste
    @State private var listeFilter = ""
    /// Filter „Bezirke“ (Web `nbSel`, Mehrfachauswahl), leer = alle
    @State private var bezirkFilter: Set<String> = []
    /// Listen der Reise (`lists`), Name wie `lstNm` („Wunschliste“ heißt „Gemerkt“)
    private var listen: [(id: String, name: String)] {
        (aktuell.roh["lists"]?.liste ?? []).compactMap { l in
            guard let id = l["id"]?.text, !id.isEmpty else { return nil }
            let n = l["name"]?.text ?? ""
            return (id, id == "l_main" && n == "Wunschliste" ? "Gemerkt" : (n.isEmpty ? "Liste" : n))
        }
    }
    @State private var sucheOffen = false
    @State private var formularOffen = false
    /// Erfolgsmeldung (Web `toast`)
    @State private var hinweis: String?
    @State private var zieleOffen = false
    @State private var zieleSeite = false
    @State private var meldung: String?
    @State private var frage: Rueckfrage?

    private var aktuell: Reise { modell?.reise ?? reise }
    private var kannAendern: Bool { modell?.kannAendern ?? vorschauKann }
    /// Bezirk eines Orts aus den Bezirksgrenzen der Karte (Web `nbOf`)
    private func bezirk(_ o: Ort) -> String? {
        guard let s = BezirkeModell.shared.stand, let l = Lage.aus(o.roh) else { return nil }
        return s.bezirke.first { Bezirke.enthaelt($0, la: l.breite, lo: l.laenge) }?.name
    }
    /// Web `gmView0`: Bezirk nur, wenn mindestens ein Ort in einem Bezirk liegt
    private var bezirkMoeglich: Bool { basis(stand).contains { bezirk($0) != nil } }
    private var ordnung: GemerktOrdnung {
        let o = GemerktOrdnung(rawValue: ordnungRoh) ?? .bezirk
        if o == .bezirk && !bezirkMoeglich { return .kategorie }
        if o == .gruppe && aktuell.gruppen.isEmpty { return .kategorie }
        if o == .tag && aktuell.tage.isEmpty { return .kategorie }
        return o == .ziel && aktuell.planZiele.count < 2 ? .kategorie : o
    }
    private var bezugTag: String? {
        if let tag { return tag }
        let h = heuteSchluessel()
        return aktuell.tage.first { $0.schluessel == h }?.schluessel
    }

    /// Stand + Suche (ohne Kategorie): Grundlage der Zähler an den Kategorie-Knöpfen
    private func basis(_ s: GemerktStand) -> [Ort] { aktuell.gemerkt(s).filter { Gemerkt.passt($0, suche: suche) } }
    private func gefiltert(_ s: GemerktStand) -> [Ort] {
        basis(s).filter { (kategorien.isEmpty || kategorien.contains($0.kategorie))
            && (gruppeFilter.isEmpty || (gruppeFilter == "none" ? aktuell.gruppenIds($0).isEmpty : aktuell.gruppenIds($0).contains(gruppeFilter)))
            && (listeFilter.isEmpty || ($0.roh["list"]?.text.flatMap { $0.isEmpty ? nil : $0 } ?? "none") == listeFilter)
            && (bezirkFilter.isEmpty || bezirk($0).map(bezirkFilter.contains) == true)
            && (zielFilterAktiv.isEmpty || aktuell.gemerktZiel($0)?.id == zielFilterAktiv) }
    }
    /// Ziele mit Datum und Lage in Reisefolge (Web `zDated`)
    private var datierteZiele: [PlanZiel] {
        aktuell.planZiele.filter { $0.von != nil && $0.lage != nil }.sorted { ($0.von ?? "") < ($1.von ?? "") }
    }
    /// Web `zMulti`: mehr als ein Ziel mit Datum
    private var zieleMehrere: Bool { aktuell.planZiele.filter { $0.von != nil }.count > 1 }
    /// Web `zfOn`: Filter verfällt, wenn das Ziel nicht mehr da ist
    private var zielFilterAktiv: String {
        guard !zielFilter.isEmpty, zieleMehrere, datierteZiele.contains(where: { $0.id == zielFilter }) else { return "" }
        return zielFilter
    }

    var body: some View {
        #if DEBUG
        let _ = ZiehLog.aenderungen { Self._printChanges() }
        #endif
        NavigationStack {
            VStack(spacing: 0) {
                kopfZeile
                    .onAppear { if let b = startBezirk { bezirkFilter = [b]; stand = .offen } }
                List {
                    Section {
                        kategorieLeiste
                            .listRowInsets(EdgeInsets())
                            .listRowBackground(Color.clear)
                        standZeile
                            .listRowInsets(EdgeInsets(top: 0, leading: 16, bottom: 0, trailing: 16))
                            .listRowBackground(Color.clear)
                        if stand == .offen { passtZu }
                    }
                    .listSectionSeparator(.hidden)
                    let liste = gefiltert(stand)
                    ForEach(aktuell.gemerktAbschnitte(liste, ordnung: ordnung, tag: bezugTag, bezirk: bezirk)) { a in
                        Section {
                            ForEach(a.orte) { o in zeile(o) }
                        } header: {
                            abschnittKopf(a)
                        }
                    }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
                .overlay { leer }
            }
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $zieleSeite) { ZieleSeite() }
            .sheet(item: $einplanen) { o in
                // Web `planAsk`: Tag wählen, Ans Ende / Dazwischen / Als Alternative für einen Platzhalter
                EinplanenBlatt(reise: aktuell, ort: o, start: tag,
                               ende: { k in einplanenMitHinweis(o, k) },
                               dazwischen: { k, i in dazwischen(o, k, i) },
                               alternative: { p in reiseAendern(.platzhalterAlternative(platzhalter: p, ort: o.id), modell, frage: $frage, meldung: $meldung) })
            }
            .sheet(isPresented: $gruppenOffen) {
                GruppenBlatt(reise: aktuell) { a in reiseAendern(a, modell, frage: $frage, meldung: $meldung) }
                    .environment(modell)
            }
            .sheet(item: $weitererBesuch) { o in
                TagWahlBlatt(reise: aktuell, ort: o) { k in
                    reiseAendern(.nochmalBesuchen(ort: o.id, tag: k, neueId: ReiseBearbeiten.neueId("v")), modell, frage: $frage, meldung: $meldung)
                }
            }
            .sheet(item: $alsHotel) { w in
                UnterkunftBlatt(reise: aktuell, entwurf: w.entwurf, entfernen: nil) { e in
                    reiseAendern(.unterkunftSpeichern(e), modell, frage: $frage, meldung: $meldung)
                }
            }
            .sheet(isPresented: $formularOffen) {
                OrtMerkenFormular(listen: listen, umgebung: umgebung) { e in
                    guard let modell else { return "In der Vorschau wird nichts gespeichert." }
                    let id = ReiseBearbeiten.neueId("w")
                    if let f = await modell.aendern(.ortAnlegen(id: id, eintrag: e, tag: nil)) { return f }
                    hinweis = "\(e["n"]?.text ?? "Ort") ist gemerkt"
                    return nil
                }
            }
            .sheet(isPresented: $sucheOffen) { Group {
                OrtSucheAnsicht(titel: "Ort merken", umgebung: umgebung) { t in merken(t) }
            }.blattGrund() }
            .sheet(isPresented: $zieleOffen) { Group {
                ZieleUebernehmenBlatt(reise: aktuell).environment(modell)
            }.blattGrund() }
            .confirmationDialog("Ort löschen?", isPresented: Binding(get: { loeschen != nil }, set: { if !$0 { loeschen = nil } }),
                                titleVisibility: .visible, presenting: loeschen) { o in
                Button("Löschen", role: .destructive) { reiseAendern(.gemerkt(.loeschen(ort: o.id)), modell, frage: $frage, meldung: $meldung) }
            } message: { o in
                Text("„\(o.name)“ wird aus der Reise entfernt.")
            }
            .sheet(item: $geteilteListe) { w in
                ListeEmpfangenBlatt(geteilt: w.geteilt, modell: modell) { hinweis = $0 }
            }
            .onChange(of: suche) {
                // Link einer geteilten Liste in die Suche eingefügt (Web `lkCheck`)
                switch ListeEmpfangen.pruefen(suche) {
                case .liste(let g): suche = ""; geteilteListe = ListeEmpfangenWahl(geteilt: g)
                case .kaputt: suche = ""; meldung = ListeEmpfangen.kaputtText
                case .keinLink: break
                }
            }
            .gemerktHinweis($hinweis)
            .untenMeldung($eingeplant)
            .speicherMeldung($meldung)
            .rueckfrage($frage, meldung: $meldung, modell: modell)
        }
    }

    // MARK: Kopf

    /// Erste Zeile wie im Web (Entwurf A 08.12.): Suchfeld „In Gemerkt suchen …“, rechts + und ×
    private var kopfZeile: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").fein(16).foregroundStyle(Farbe.leise)
                TextField("In Gemerkt suchen …", text: $suche)
                    .submitLabel(.search)
                if !suche.isEmpty {
                    Button { suche = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Farbe.leise) }
                        .buttonStyle(.plain).accessibilityLabel("Suche leeren")
                }
            }
            .suchfeldKapsel()
            if kannAendern {
                // Web „+“ = Formular „Ort merken“ (`newwish`); iPhone zusätzlich Apples Ortssuche
                Menu {
                    Button { sucheOffen = true } label: { Label("Ort suchen", systemImage: "magnifyingglass") }
                    Button { formularOffen = true } label: { Label("Eigenen Ort eintragen", systemImage: "square.and.pencil") }
                } label: {
                    Image(systemName: "plus").fein(18).frame(width: 44, height: 44).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .glassEffect(.regular.interactive(), in: Circle())
                .accessibilityLabel("Ort merken")
            }
            if !xImKopf {
                Button(role: .close) { schliessen() } label: { Image(systemName: "xmark") }.tint(Farbe.text)
                    .buttonStyle(.glass).buttonBorderShape(.circle)
                    .accessibilityLabel("Schließen")
            }
        }
        .foregroundStyle(Farbe.text)
        .padding(.horizontal, 16).padding(.top, 14).padding(.bottom, 4)
    }

    /// Web k2DayLbl: „So, 13. Dez“ (Wochentag, Komma, Monat dreibuchstabig ohne Punkt)
    static func passtDatum(_ k: String) -> String {
        let teile = Datum.kurz(k).split(separator: " ")
        let tm = Datum.tagMonat(k).replacingOccurrences(of: ".", with: "")
        let monat = tm.split(separator: " ").last.map { String($0.prefix(3)) } ?? ""
        let tag = tm.split(separator: " ").first.map(String.init) ?? ""
        return "\(teile.first ?? ""), \(tag). \(monat)"
    }

    /// „Passt zu So, 13. Dez“: nahe offene Orte als Kärtchen mit „+ Tag n“ (`gmCards`)
    @ViewBuilder private var passtZu: some View {
        if let k = bezugTag, let t = aktuell.tage.first(where: { $0.schluessel == k }) {
            let bezug = aktuell.gemerktBezug(tag: k)
            let vorschlaege = gefiltert(.offen)
                .compactMap { o in Reise.gemerktEntfernung(o, bezug).map { (o, $0) } }
                .filter { $0.1 < 5_000 }
                .sorted { aktuell.vorschlagWert($0.0, abstand: $0.1, tag: k) < aktuell.vorschlagWert($1.0, abstand: $1.1, tag: k) }   // Web `suggest`
                .prefix(5)
            if !vorschlaege.isEmpty {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Passt zu \(Self.passtDatum(k))").font(.footnote.weight(.medium)).foregroundStyle(Farbe.leise)
                        .padding(.horizontal, 20)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 10) {
                            ForEach(Array(vorschlaege), id: \.0.id) { o, d in
                                VStack(alignment: .leading, spacing: 4) {
                                    Image(systemName: Kategorie.symbol(o)).fein(15).foregroundStyle(Farbe.leise)
                                        .frame(width: 28, height: 28).background(Farbe.feld, in: Circle())
                                    Button { gewaehlt(o); schliessen() } label: {
                                        Text(o.name).font(.system(size: 15, weight: .medium)).foregroundStyle(Farbe.text).lineLimit(1)
                                    }
                                    .buttonStyle(.plain)
                                    // Web gmCards: „610 m · +10 Min.“ (Umweg an der besten Stelle des Tages)
                                    Text(Geo.text(d) + (aktuell.umwegMinuten(o, tag: k).map { " · +\($0) Min." } ?? ""))
                                        .font(.footnote).foregroundStyle(Farbe.leise).lineLimit(1)
                                    if kannAendern {
                                        Button { einplanenMitHinweis(o, k) } label: {
                                            Text("+ Tag \(t.nummer)").font(.footnote.weight(.semibold)).foregroundStyle(Farbe.akzent)
                                                .padding(.horizontal, 10).padding(.vertical, 5)
                                                .background(Farbe.akzent.opacity(0.12), in: Capsule())
                                        }
                                        .buttonStyle(.plain)
                                        .padding(.top, 2)
                                    }
                                }
                                .padding(12)
                                .frame(width: 148, alignment: .leading)
                                .background(Farbe.feld.opacity(0.6), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                            }
                        }
                        .padding(.horizontal, 16)
                    }
                    .scrollGrundAus()
                }
                .padding(.vertical, 6)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)
            }
        }
    }

    /// Abschnitt „West Village · 1“ mit Entfernung des nächsten Orts rechts (`gm-sec h4`)
    private func abschnittKopf(_ a: GemerktAbschnitt) -> some View {
        let titel = ordnung == .kategorie ? (a.titel.isEmpty ? "Ohne Kategorie" : Kategorie.name(a.titel)) : (a.titel.isEmpty ? "Alle" : a.titel)
        let bezug = aktuell.gemerktBezug(tag: bezugTag)
        let d = a.orte.compactMap { Reise.gemerktEntfernung($0, bezug) }.min()
        return HStack(spacing: 8) {
            // Web `gm-sec h4`: Kategorie-Symbol vor dem Titel (`s.ic`)
            if ordnung == .kategorie && !a.titel.isEmpty {
                Image(systemName: Kategorie.symbol(a.titel)).font(.system(size: 14, weight: .light)).foregroundStyle(Farbe.text)
            }
            Text("\(titel) · \(a.orte.count)").font(.system(size: 17, weight: .semibold)).foregroundStyle(Farbe.text)
            Spacer()
            // Ordnen nach Tag (20.12.2026): rechts das Datum des Tages statt der Entfernung
            if ordnung == .tag {
                let k = String(a.id.dropFirst(2))
                if !k.isEmpty { Text(Self.passtDatum(k)).font(.footnote).foregroundStyle(Farbe.leise) }
            } else if let d, ordnung != .entfernung { Text(Geo.text(d)).font(.footnote).foregroundStyle(Farbe.leise) }
        }
        .textCase(nil)
    }

    /// Kategorien als runde Knöpfe mit Zahl, „Alle“ vorn (`gmHead`)
    private var kategorieLeiste: some View {
        let b = basis(stand)
        var zahl: [String: Int] = [:]
        for o in b { zahl[o.kategorie, default: 0] += 1 }
        let sichtbar = Gemerkt.kategorien.filter { (zahl[$0] ?? 0) > 0 || kategorien.contains($0) }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 14) {
                KategorieKnopf(symbol: "list.bullet", titel: "Alle", zahl: b.count, an: kategorien.isEmpty) {
                    kategorien = []
                }
                ForEach(sichtbar, id: \.self) { k in
                    KategorieKnopf(symbol: Kategorie.symbol(k), titel: Self.kurzName(k), zahl: zahl[k] ?? 0, an: kategorien.contains(k)) {
                        if kategorien.contains(k) { kategorien.remove(k) } else { kategorien.insert(k) }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
        }
        .scrollGrundAus()
        .sensoryFeedback(.selection, trigger: kategorien)
    }

    static func kurzName(_ k: String) -> String {
        String(Kategorie.name(k).components(separatedBy: " & ").first ?? Kategorie.name(k))
    }

    /// Umschalter Offen · Eingeplant · Zurückgestellt als weiße Kapsel, gewähltes Feld Akzent-Glas, Zahlen leise
    /// (Entwurf C „Weißer Umschalter“, Ferdinand 21.12.2026; Web `.gm-seg`). Vorher Apple-Segmente (20.12.) mit
    /// der Ordnen-Kapsel allein rechts darunter. Direkt darunter die leise Zeile „Sortiert … nach Kategorie ⌄“ (`gm-line`).
    private var standZeile: some View {
        VStack(spacing: 6) {
            HStack(spacing: 0) {
                ForEach(GemerktStand.allCases) { s in
                    let an = stand == s
                    let zahl = gefiltert(s).count
                    Button { stand = s } label: {
                        HStack(spacing: 4) {
                            Text(s.kurz).font(.system(size: 13.5, weight: an ? .semibold : .medium))
                            Text("\(zahl)").font(.system(size: 12, weight: .medium))
                                .foregroundStyle(an ? Farbe.aufAkzent.opacity(0.78) : Farbe.leise)
                        }
                        .foregroundStyle(an ? Farbe.aufAkzent : Farbe.text)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .padding(.horizontal, 4)
                        .frame(maxWidth: .infinity)
                        .frame(height: 38)
                        .akzentWahl(an, sonst: .clear, in: Capsule(), schatten: true)
                        .contentShape(Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("\(s.kurz) \(zahl)")
                    .accessibilityAddTraits(an ? .isSelected : [])
                    .accessibilityIdentifier("gemerktStand-\(s.rawValue)")
                }
            }
            .padding(3)
            .background(Color(.secondarySystemGroupedBackground), in: Capsule())
            .overlay { Capsule().strokeBorder(Color(.separator).opacity(0.35), lineWidth: 0.5) }
            .sensoryFeedback(.selection, trigger: stand)
            ordnenMenue
        }
        .padding(.top, 4)
    }

    /// „Nach Kategorie ⌄“: Ordnen, Filter, Aktionen (`gmSortMenu`)
    private var ordnenMenue: some View {
        HStack {
            Text("Sortiert").font(.system(size: 13.5)).foregroundStyle(Farbe.leise)
            Spacer(minLength: 8)
            Menu {
                Picker("Ordnen nach", selection: $ordnungRoh) {
                    ForEach(GemerktOrdnung.allCases.filter { ($0 != .ziel || aktuell.planZiele.count > 1) && ($0 != .gruppe || !aktuell.gruppen.isEmpty) && ($0 != .bezirk || bezirkMoeglich) && ($0 != .tag || !aktuell.tage.isEmpty) }) { o in
                        Text(o.titel).tag(o.rawValue)
                    }
                }
                if bezirkMoeglich {
                    // Web `openNbPop`: Bezirke mit Anzahl, mehrere wählbar
                    Menu {
                        Button("Alle Bezirke") { bezirkFilter = [] }
                        let zahl = Dictionary(grouping: basis(stand).compactMap(bezirk), by: { $0 }).mapValues(\.count)
                        ForEach(zahl.keys.sorted(), id: \.self) { b in
                            Button { if bezirkFilter.contains(b) { bezirkFilter.remove(b) } else { bezirkFilter.insert(b) } } label: {
                                if bezirkFilter.contains(b) { Label("\(b) · \(zahl[b] ?? 0)", systemImage: "checkmark") } else { Text("\(b) · \(zahl[b] ?? 0)") }
                            }
                        }
                    } label: {
                        Text("Filter: Bezirke")
                        Text(bezirkFilter.isEmpty ? "Alle" : bezirkFilter.sorted().joined(separator: ", "))
                    }
                    .menuActionDismissBehavior(.disabled)
                }
                if !aktuell.gruppen.isEmpty {
                    Picker("Filter: Gruppe", selection: $gruppeFilter) {
                        Text("Alle Gruppen").tag("")
                        ForEach(aktuell.gruppen) { g in Text(g.name).tag(g.id) }
                        Text("Ohne Gruppe").tag("none")
                    }
                    .pickerStyle(.menu)
                }
                if !listen.isEmpty {
                    Picker("Filter: Liste", selection: $listeFilter) {
                        Text("Alle Listen").tag("")
                        ForEach(listen, id: \.id) { l in Text(l.name).tag(l.id) }
                        Text("Ohne Liste").tag("none")
                    }
                    .pickerStyle(.menu)
                }
                if zieleMehrere {
                    Picker("Filter: Ziel", selection: $zielFilter) {
                        Text("Alle Ziele").tag("")
                        let zahl = Dictionary(grouping: basis(stand).compactMap { aktuell.gemerktZiel($0)?.id }, by: { $0 }).mapValues(\.count)
                        ForEach(datierteZiele) { z in Text("\(z.name) · \(zahl[z.id] ?? 0)").tag(z.id) }
                    }
                    .pickerStyle(.menu)
                }
                Section("Aktionen") { aktionen }
            } label: {
                HStack(spacing: 4) {
                    Text("nach \(ordnung.titel)").foregroundStyle(Farbe.text)
                    Image(systemName: "chevron.down").font(.system(size: 11, weight: .semibold)).foregroundStyle(Farbe.leise)
                }
                .font(.system(size: 13.5, weight: .medium))
                .padding(.vertical, 6)
                .contentShape(Rectangle())
            }
            .accessibilityLabel("Sortiert nach \(ordnung.titel)")
            .accessibilityIdentifier("gemerktOrdnen")
        }
        .padding(.horizontal, 4)
    }

    /// Aktionen (`gmSortMenu` › Aktionen)
    @ViewBuilder private var aktionen: some View {
        if kannAendern {
            Button { zieleOffen = true } label: { Label("Aus deinen Zielen übernehmen", systemImage: "square.and.arrow.down") }
        }
        let zeigt = Sichtbarkeit.fuerLink(gefiltert(stand), aktuell.roh)
        if let url = GemerktTeilen.link(name: aktuell.name, von: ProfilLader.shared.profil(modell?.ich ?? "")?.name ?? "", orte: zeigt) {
            ShareLink(item: url, subject: Text(aktuell.name), message: Text(GemerktTeilen.text(name: aktuell.name, anzahl: min(zeigt.count, 80)))) {
                Label("Angezeigte teilen", systemImage: "paperplane")
            }
        }
        Button { zieleSeite = true } label: { Label("Gemerkte Ziele", systemImage: "bookmark") }
        if kannAendern { Button { gruppenOffen = true } label: { Label("Gruppen bearbeiten", systemImage: "square.stack") } }
    }

    // MARK: Zeilen

    private func zeile(_ o: Ort) -> some View {
        let k = aktuell.gemerktTag(o.id)
        let t = k.flatMap { s in aktuell.tage.first { $0.schluessel == s } }
        let bezug = aktuell.gemerktBezug(tag: bezugTag)
        // Zeile wie Web `wishRow`: Entfernung fett · Bezirk (wenn nicht danach geordnet) · Adresse
        var unter: [String] = []
        if let t { unter.append("Tag \(t.nummer) · \(Datum.kurz(t.schluessel))") }
        if o.roh["park"]?.istWahr == true, k == nil { unter.append("zurückgestellt") }
        let dist = Reise.gemerktEntfernung(o, bezug).map { Geo.text($0) } // Web `wdist`: immer, auch weit weg (274 km)
        if ordnung != .bezirk, let b = bezirk(o) { unter.append(b) }
        if let a = o.adresse, !a.isEmpty { unter.append(a) }
        // Web `grpNames(p)`: Gruppen des Orts (außer beim Ordnen nach Gruppe, da stehen sie im Abschnittskopf)
        let gIds = aktuell.gruppenIds(o)
        if ordnung != .gruppe, !gIds.isEmpty {
            let namen = aktuell.gruppen.filter { gIds.contains($0.id) }.map(\.name).joined(separator: ", ")
            if !namen.isEmpty { unter.append(namen) }
        }
        if Lage.aus(o.roh) == nil { unter.append("ohne Ort") }
        return Button {
            gewaehlt(o)
            schliessen()
        } label: {
            HStack(spacing: 12) {
                if let t { TagKreis(nummer: t.nummer, groesse: 32) } else {
                    // Web `.wi .ico`: 30 px, abgerundetes Quadrat (Radius 11) statt Kreis
                    Image(systemName: Kategorie.symbol(o))
                        .font(.system(size: 13.5, weight: .regular)).foregroundStyle(Farbe.leise)
                        .frame(width: 30, height: 30)
                        .background(Farbe.feld, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .frame(width: 32)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text(o.name.isEmpty ? "Ohne Namen" : o.name)
                        .font(.system(size: 15.5, weight: .medium))
                        .foregroundStyle(Farbe.text)
                    if dist != nil || !unter.isEmpty {
                        (Text(dist ?? "").foregroundStyle(Farbe.text).fontWeight(.semibold)
                         + Text((dist != nil && !unter.isEmpty ? " · " : "") + unter.joined(separator: " · ")).foregroundStyle(Farbe.leise))
                            .font(.system(size: 13.5)).lineLimit(1)
                    }
                    if let n = o.roh["note"]?.text, !n.isEmpty {
                        Text(n).font(.system(size: 13.5)).foregroundStyle(Farbe.leise).lineLimit(2)
                    }
                }
                Spacer(minLength: 0)
                if k != nil { tagKapseln(o) }
                if kannAendern, k == nil, let e = UnterkunftEntwurf.alsHotel(o, in: aktuell) {
                    Button { alsHotel = UnterkunftWahl(entwurf: e, neuerOrt: nil) } label: {
                        Image(systemName: "bed.double").fein(15).foregroundStyle(Farbe.akzent).frame(width: 36, height: 36)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Als Hotel der Reise übernehmen")
                }
                if kannAendern, k == nil {
                    // „+“ an der Zeile = Einplanen (Web `planpick`)
                    Button { einplanen = o } label: {
                        Image(systemName: "plus").fein(15).foregroundStyle(Farbe.text).frame(width: 36, height: 36)
                            .background(Farbe.feld, in: Circle())
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel("Einplanen")
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .swipeActions(edge: .leading, allowsFullSwipe: true) {
            if kannAendern {
                if k == nil {
                    Button { einplanen = o } label: { Label("Einplanen", systemImage: "calendar.badge.plus") }
                        .tint(Farbe.akzent)
                } else {
                    Button { reiseAendern(.stoppEntfernen(ort: o.id), modell, frage: $frage, meldung: $meldung) } label: {
                        Label("Zurück zu Gemerkt", systemImage: "arrow.uturn.backward")
                    }
                    .tint(Farbe.akzent)
                }
            }
        }
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            if kannAendern {
                Button { loeschen = o } label: { Label("Löschen", systemImage: "trash") }
                    .tint(Farbe.loeschen)
                if k == nil {
                    let park = o.roh["park"]?.istWahr ?? false
                    Button { zurueckstellen(o, !park) } label: {
                        Label(park ? "Wieder merken" : "Zurückstellen", systemImage: park ? "bookmark" : "moon.zzz")
                    }
                    .tint(.gray)
                }
            }
        }
        .contextMenu {
            Button { gewaehlt(o); schliessen() } label: { Label("Auf der Karte zeigen", systemImage: "map") }
            if kannAendern {
                if k == nil {
                    Button { einplanen = o } label: { Label("Einplanen", systemImage: "calendar.badge.plus") }
                    dazwischenMenue(o)
                    if let e = UnterkunftEntwurf.alsHotel(o, in: aktuell) {
                        Button { alsHotel = UnterkunftWahl(entwurf: e, neuerOrt: nil) } label: { Label("Als Hotel übernehmen", systemImage: "bed.double") }
                    }
                    let park = o.roh["park"]?.istWahr ?? false
                    Button { zurueckstellen(o, !park) } label: {
                        Label(park ? "Wieder merken" : "Zurückstellen", systemImage: park ? "bookmark" : "moon.zzz")
                    }
                } else {
                    Button { reiseAendern(.stoppEntfernen(ort: o.id), modell, frage: $frage, meldung: $meldung) } label: {
                        Label("Zurück zu Gemerkt", systemImage: "arrow.uturn.backward")
                    }
                }
                Button(role: .destructive) { loeschen = o } label: { Label("Löschen", systemImage: "trash") }
            }
        }
    }

    /// Web „Dazwischen“ (`planins`): Tag wählen, dann Einfügestelle „Am Anfang“ / „Nach …“ (nur Tage mit Stopps)
    @ViewBuilder private func dazwischenMenue(_ o: Ort) -> some View {
        let tage = aktuell.tage.filter { (aktuell.roh["order"]?[$0.schluessel]?.textListe ?? []).count > 1 }
        if !tage.isEmpty {
            Menu {
                ForEach(tage) { t in
                    let l = aktuell.roh["order"]?[t.schluessel]?.textListe ?? []
                    Menu("Tag \(t.nummer)") {
                        Button("Am Anfang") { dazwischen(o, t.schluessel, 0) }
                        ForEach(Array(l.enumerated().dropLast()), id: \.offset) { i, id in
                            Button("Nach „\(aktuell.orte[id]?.name ?? "Stopp")“") { dazwischen(o, t.schluessel, i + 1) }
                        }
                    }
                }
            } label: { Label("Dazwischen", systemImage: "arrow.right.to.line") }
        }
    }

    /// Einplanen wie Web `plan`: ans Ende des Tages, Meldung „… ist jetzt Stopp n am …“ mit Rückgängig (zurück zu Gemerkt)
    private func einplanenMitHinweis(_ o: Ort, _ k: String) {
        guard let m = modell else { return }
        if let f = ReiseBearbeiten.fehler(.einplanen(ort: o.id, tag: k), in: aktuell.roh) { meldung = f; return }
        Task {
            if let f = await m.aendern(.einplanen(ort: o.id, tag: k)) { meldung = f; return }
            let n = (m.reise?.echteStopps(k).firstIndex { $0.id == o.id } ?? 0) + 1
            eingeplant = UntenMeldung("„\(o.name)“ ist jetzt Stopp \(n) am \(Datum.kurz(k))", symbol: "calendar.badge.plus") {
                Task { meldung = await m.aendern(.stoppEntfernen(ort: o.id)) }
            }
        }
    }

    /// einplanen (Kern wählt die Stelle), dann an Stelle `i` der Tagesreihenfolge setzen
    private func dazwischen(_ o: Ort, _ k: String, _ i: Int) {
        guard let m = modell else { return }
        Task {
            if let f = await m.aendern(.einplanen(ort: o.id, tag: k)) { meldung = f; return }
            var l = m.reise?.roh["order"]?[k]?.textListe ?? []
            guard let alt = l.firstIndex(of: o.id) else { return }
            l.remove(at: alt)
            l.insert(o.id, at: min(i, l.count))
            if let f = await m.aendern(.reihenfolge(tag: k, ids: l)) { meldung = f }
        }
    }

    /// „Tag 2“ je Besuchstag (Tipp = zu dem Tag) und „+ Tag“ = weiterer Besuch (Web `gotoday`, Nochmal besuchen)
    private func tagKapseln(_ o: Ort) -> some View {
        let tage = aktuell.tage.filter { t in aktuell.stopps(t.schluessel).contains { ($0.unterortVon ?? $0.id) == o.id } }
        return HStack(spacing: 6) {
            ForEach(tage.prefix(3)) { t in
                Button {
                    tagOeffnen?(t.schluessel)
                    if tagOeffnen != nil { schliessen() }
                } label: {
                    Text("Tag \(t.nummer)").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.text)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.borderless)
                .disabled(tagOeffnen == nil)
                .accessibilityLabel("Zu Tag \(t.nummer)")
            }
            if kannAendern, tage.count < aktuell.tage.count {
                Button { weitererBesuch = o } label: {
                    Text("+ Tag").font(.system(size: 12.5, weight: .semibold)).foregroundStyle(Farbe.akzent)
                        .padding(.horizontal, 9).padding(.vertical, 5)
                        .background(Farbe.feld, in: Capsule())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel("Weiterer Besuch an einem anderen Tag")
            }
        }
    }

    @ViewBuilder private var leer: some View {
        if gefiltert(stand).isEmpty {
            if !suche.isEmpty || !kategorien.isEmpty || !gruppeFilter.isEmpty || !listeFilter.isEmpty || !bezirkFilter.isEmpty || !zielFilterAktiv.isEmpty {
                ContentUnavailableView {
                    Label("Nichts gefunden", systemImage: "magnifyingglass")
                } actions: {
                    Button("Filter zurücksetzen") { suche = ""; kategorien = []; gruppeFilter = ""; listeFilter = ""; bezirkFilter = []; zielFilter = "" }
                }
            } else {
                switch stand {
                case .offen:
                    ContentUnavailableView("Noch nichts gemerkt", systemImage: "bookmark",
                                           description: Text(kannAendern ? "Mit + einen Ort suchen und merken." : "Gemerkte Orte erscheinen hier."))
                case .eingeplant:
                    ContentUnavailableView("Nichts eingeplant", systemImage: "calendar")
                case .zurueckgestellt:
                    ContentUnavailableView("Nichts zurückgestellt", systemImage: "moon.zzz")
                }
            }
        }
    }

    // MARK: Aktionen

    private func zurueckstellen(_ o: Ort, _ an: Bool) {
        reiseAendern(.gemerkt(.zurueckstellen(ort: o.id, an: an)), modell, frage: $frage, meldung: $meldung)
    }

    /// Suchgebiet: um den Bezug (Tag/Unterkunft/Ziel)
    private var umgebung: MKCoordinateRegion? {
        guard let l = aktuell.gemerktBezug(tag: bezugTag).first else { return nil }
        return MKCoordinateRegion(center: CLLocationCoordinate2D(latitude: l.breite, longitude: l.laenge),
                                  latitudinalMeters: 30_000, longitudinalMeters: 30_000)
    }

    /// Gesuchten Ort merken; gibt es ihn schon (gleicher Name, unter 120 m, wie `samePl`), nur Hinweis bzw. wieder merken
    private func merken(_ t: OrtTreffer) {
        let neu = Lage(breite: t.breite, laenge: t.laenge)
        if let da = aktuell.orte.values.first(where: { o in
            guard !o.istPlatzhalter, let l = Lage.von(o.roh) else { return false }
            return l.entfernung(neu) < 120 && GemerktZiele.schluessel(o.name) == GemerktZiele.schluessel(t.name)
        }) {
            let wurzel = da.unterortVon ?? da.id
            if let k = aktuell.tag(von: wurzel) {
                meldung = "„\(da.name)“ ist schon am \(Datum.kurz(k)) eingeplant."
            } else if da.roh["park"]?.istWahr ?? false {
                zurueckstellen(da, false)
            } else {
                meldung = "„\(da.name)“ ist schon gemerkt."
            }
            return
        }
        let a = ReiseAenderung.ortAnlegen(id: ReiseBearbeiten.neueId(), eintrag: JSONWert(beliebig: t.placesEintrag), tag: nil)
        reiseAendern(a, modell, frage: $frage, meldung: $meldung)
    }
}

/// Runder Kategorie-Knopf mit Name und Zahl (`gmc`)
private struct KategorieKnopf: View {
    let symbol: String
    let titel: String
    let zahl: Int
    let an: Bool
    let tipp: () -> Void
    var body: some View {
        Button(action: tipp) {
            VStack(spacing: 4) {
                Image(systemName: symbol)
                    .symbolVariant(an ? .fill : .none)
                    .font(.system(size: 17, weight: .regular))
                    .foregroundStyle(an ? Farbe.aufAkzent : Farbe.leise)
                    .frame(width: 46, height: 46)
                    .akzentWahl(an, sonst: Farbe.feld, in: Circle(), schatten: true)
                Text(titel).font(.system(size: 11.5, weight: an ? .semibold : .regular)).foregroundStyle(Farbe.text).lineLimit(1)
                Text("\(zahl)").font(.system(size: 11)).foregroundStyle(Farbe.leise)
            }
            .frame(minWidth: 54)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(an ? .isSelected : [])
        .accessibilityLabel("\(titel), \(zahl)")
    }
}
